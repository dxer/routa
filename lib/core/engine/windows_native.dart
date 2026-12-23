import 'dart:ffi';
import 'dart:io';

/// Lightweight Win32 FFI helpers so Routa avoids spawning PowerShell or cmd.exe
/// for memory sampling, elevation checks, version reads, and URL launches.
/// All methods are safe no-ops on non-Windows platforms.
class WindowsNative {
  WindowsNative._();

  static const int _processQueryLimitedInformation = 0x1000;
  static const int _tokenQuery = 0x0008;
  static const int _tokenElevationClass = 20;
  static const int _swShowNormal = 1;
  static const int _heapZeroMemory = 0x00000008;
  static const int _vsFixedFileInfoSignature = 0xFEEF04BD;

  static DynamicLibrary? _kernel32;
  static DynamicLibrary? _advapi32;
  static DynamicLibrary? _shell32;
  static DynamicLibrary? _version;

  static DynamicLibrary get _k32 => _kernel32 ??= DynamicLibrary.open('kernel32.dll');
  static DynamicLibrary get _adv => _advapi32 ??= DynamicLibrary.open('advapi32.dll');
  static DynamicLibrary get _sh => _shell32 ??= DynamicLibrary.open('shell32.dll');
  static DynamicLibrary get _ver => _version ??= DynamicLibrary.open('version.dll');

  // Heap allocator helpers (avoids adding a direct dependency on package:ffi).
  static int Function()? _getProcessHeap;
  static Pointer<Void> Function(int, int, int)? _heapAlloc;
  static int Function(int, int, Pointer<Void>)? _heapFree;

  static void _ensureHeap() {
    _getProcessHeap ??= _k32.lookupFunction<IntPtr Function(), int Function()>('GetProcessHeap');
    _heapAlloc ??= _k32.lookupFunction<
        Pointer<Void> Function(IntPtr, Uint32, IntPtr),
        Pointer<Void> Function(int, int, int)>('HeapAlloc');
    _heapFree ??= _k32.lookupFunction<
        Int32 Function(IntPtr, Uint32, Pointer<Void>),
        int Function(int, int, Pointer<Void>)>('HeapFree');
  }

  static Pointer<Void> _alloc(int byteSize) {
    _ensureHeap();
    return _heapAlloc!(_getProcessHeap!(), _heapZeroMemory, byteSize);
  }

  static void _free(Pointer<Void> ptr) {
    if (ptr == nullptr) return;
    _ensureHeap();
    _heapFree!(_getProcessHeap!(), 0, ptr);
  }

  static Pointer<Uint16> _toUtf16(String value) {
    final units = value.codeUnits;
    final ptr = _alloc((units.length + 1) * 2).cast<Uint16>();
    if (ptr == nullptr) return nullptr;
    final list = ptr.asTypedList(units.length + 1);
    for (var i = 0; i < units.length; i++) {
      list[i] = units[i];
    }
    list[units.length] = 0;
    return ptr;
  }

  /// Whether the current process holds an elevated (Administrator) token.
  static bool isElevated() {
    if (!Platform.isWindows) return false;
    try {
      final getCurrentProcess =
          _k32.lookupFunction<IntPtr Function(), int Function()>('GetCurrentProcess');
      final closeHandle =
          _k32.lookupFunction<Int32 Function(IntPtr), int Function(int)>('CloseHandle');
      final openProcessToken = _adv.lookupFunction<
          Int32 Function(IntPtr, Uint32, Pointer<IntPtr>),
          int Function(int, int, Pointer<IntPtr>)>('OpenProcessToken');
      final getTokenInformation = _adv.lookupFunction<
          Int32 Function(IntPtr, Int32, Pointer<Void>, Uint32, Pointer<Uint32>),
          int Function(int, int, Pointer<Void>, int, Pointer<Uint32>)>('GetTokenInformation');

      final tokenOut = _alloc(sizeOf<IntPtr>()).cast<IntPtr>();
      final elevation = _alloc(4).cast<Uint32>();
      final returnLen = _alloc(4).cast<Uint32>();
      try {
        if (openProcessToken(getCurrentProcess(), _tokenQuery, tokenOut) == 0) {
          return false;
        }
        final token = tokenOut.value;
        try {
          if (getTokenInformation(token, _tokenElevationClass, elevation.cast(), 4, returnLen) == 0) {
            return false;
          }
          return elevation.value != 0;
        } finally {
          closeHandle(token);
        }
      } finally {
        _free(tokenOut.cast());
        _free(elevation.cast());
        _free(returnLen.cast());
      }
    } catch (_) {
      return false;
    }
  }

  /// Returns WorkingSetSize (bytes) for [pid], or null if unavailable.
  static int? processWorkingSetBytes(int pid) {
    if (!Platform.isWindows || pid <= 0) return null;
    try {
      final openProcess = _k32.lookupFunction<
          IntPtr Function(Uint32, Int32, Uint32),
          int Function(int, int, int)>('OpenProcess');
      final closeHandle =
          _k32.lookupFunction<Int32 Function(IntPtr), int Function(int)>('CloseHandle');
      final getMemoryInfo = _k32.lookupFunction<
          Int32 Function(IntPtr, Pointer<Void>, Uint32),
          int Function(int, Pointer<Void>, int)>('K32GetProcessMemoryInfo');

      final handle = openProcess(_processQueryLimitedInformation, 0, pid);
      if (handle == 0) return null;
      final is64 = sizeOf<IntPtr>() == 8;
      final structSize = is64 ? 72 : 40;
      final counters = _alloc(structSize);
      try {
        counters.cast<Uint32>().value = structSize;
        if (getMemoryInfo(handle, counters, structSize) == 0) return null;
        // WorkingSetSize sits at offset 16 (x64) / 12 (x86).
        return is64
            ? (counters.cast<Uint64>() + 2).value
            : (counters.cast<Uint32>() + 3).value;
      } finally {
        _free(counters);
        closeHandle(handle);
      }
    } catch (_) {
      return null;
    }
  }

  /// Returns WorkingSetSize (bytes) for the current UI process.
  static int? currentProcessWorkingSetBytes() => processWorkingSetBytes(pid);

  /// Opens an HTTP/HTTPS URL with the user's default browser via ShellExecuteW.
  static bool openUrl(String url) {
    if (!Platform.isWindows) return false;
    return _shellExecute(operation: 'open', file: url);
  }

  /// Relaunches the current executable with UAC elevation (`runas`).
  static bool relaunchElevated({String? arguments}) {
    if (!Platform.isWindows) return false;
    final exe = Platform.resolvedExecutable;
    final workDir = File(exe).parent.path;
    return _shellExecute(
      operation: 'runas',
      file: exe,
      parameters: arguments,
      directory: workDir,
    );
  }

  static bool _shellExecute({
    required String operation,
    required String file,
    String? parameters,
    String? directory,
  }) {
    try {
      final shellExecute = _sh.lookupFunction<
          IntPtr Function(
            IntPtr,
            Pointer<Uint16>,
            Pointer<Uint16>,
            Pointer<Uint16>,
            Pointer<Uint16>,
            Int32,
          ),
          int Function(
            int,
            Pointer<Uint16>,
            Pointer<Uint16>,
            Pointer<Uint16>,
            Pointer<Uint16>,
            int,
          )>('ShellExecuteW');

      final opPtr = _toUtf16(operation);
      final filePtr = _toUtf16(file);
      final paramsPtr = parameters == null ? nullptr.cast<Uint16>() : _toUtf16(parameters);
      final dirPtr = directory == null ? nullptr.cast<Uint16>() : _toUtf16(directory);
      try {
        final result = shellExecute(0, opPtr, filePtr, paramsPtr, dirPtr, _swShowNormal);
        return result > 32;
      } finally {
        _free(opPtr.cast());
        _free(filePtr.cast());
        _free(paramsPtr.cast());
        _free(dirPtr.cast());
      }
    } catch (_) {
      return false;
    }
  }

  /// Reads the file version embedded in the running executable's VS_VERSION_INFO.
  static ({String name, int code})? readExeVersion() {
    if (!Platform.isWindows) return null;
    try {
      final getSize = _ver.lookupFunction<
          Uint32 Function(Pointer<Uint16>, Pointer<Uint32>),
          int Function(Pointer<Uint16>, Pointer<Uint32>)>('GetFileVersionInfoSizeW');
      final getInfo = _ver.lookupFunction<
          Int32 Function(Pointer<Uint16>, Uint32, Uint32, Pointer<Void>),
          int Function(Pointer<Uint16>, int, int, Pointer<Void>)>('GetFileVersionInfoW');
      final verQuery = _ver.lookupFunction<
          Int32 Function(Pointer<Void>, Pointer<Uint16>, Pointer<Pointer<Void>>, Pointer<Uint32>),
          int Function(Pointer<Void>, Pointer<Uint16>, Pointer<Pointer<Void>>, Pointer<Uint32>)>('VerQueryValueW');

      final exePtr = _toUtf16(Platform.resolvedExecutable);
      final handleOut = _alloc(4).cast<Uint32>();
      try {
        final size = getSize(exePtr, handleOut);
        if (size == 0) return null;
        final data = _alloc(size);
        final rootPtr = _toUtf16(r'\');
        final lpBuffer = _alloc(sizeOf<IntPtr>()).cast<Pointer<Void>>();
        final lenOut = _alloc(4).cast<Uint32>();
        try {
          if (getInfo(exePtr, 0, size, data) == 0) return null;
          if (verQuery(data, rootPtr, lpBuffer, lenOut) == 0) return null;
          if (lenOut.value < 16 || lpBuffer.value == nullptr) return null;
          final info = lpBuffer.value.cast<Uint32>();
          if (info.value != _vsFixedFileInfoSignature) return null;
          final ms = (info + 2).value;
          final ls = (info + 3).value;
          final major = (ms >> 16) & 0xFFFF;
          final minor = ms & 0xFFFF;
          final patch = (ls >> 16) & 0xFFFF;
          final build = ls & 0xFFFF;
          return (
            name: '$major.$minor.$patch',
            code: build > 0 ? build : 1,
          );
        } finally {
          _free(data);
          _free(rootPtr.cast());
          _free(lpBuffer.cast());
          _free(lenOut.cast());
        }
      } finally {
        _free(exePtr.cast());
        _free(handleOut.cast());
      }
    } catch (_) {
      return null;
    }
  }
}
