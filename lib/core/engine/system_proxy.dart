import 'dart:convert';
import 'dart:ffi';
import 'dart:io';

/// Manages the Windows per-user system proxy via the registry, with a backup of
/// the user's previous values so stop/crash recovery never leaves the machine
/// without network access.
class SystemProxy {
  SystemProxy(this._backupFile);

  final File _backupFile;

  static const _regPath = r'HKCU\Software\Microsoft\Windows\CurrentVersion\Internet Settings';
  static const defaultBypass =
      'localhost;127.*;10.*;'
      '172.16.*;172.17.*;172.18.*;172.19.*;172.20.*;172.21.*;'
      '172.22.*;172.23.*;172.24.*;172.25.*;172.26.*;172.27.*;'
      '172.28.*;172.29.*;172.30.*;172.31.*;'
      '169.254.*;192.168.*;*.local;<local>';

  /// Plain key=value backup consumed synchronously by the Windows runner's
  /// `WM_ENDSESSION` handler on shutdown/logoff without needing a JSON parser.
  File get _plainBackupFile => File(
        '${_backupFile.parent.path}${Platform.pathSeparator}system_proxy_restore.txt',
      );

  /// Formats backup values for the companion plain-text shutdown restore file.
  static String encodePlainBackup(Map<String, String?> backup) {
    String clean(String? v) => (v ?? '').replaceAll(RegExp(r'[\r\n]'), '');
    return [
      'ProxyEnable=${clean(backup['ProxyEnable'])}',
      'ProxyServer=${clean(backup['ProxyServer'])}',
      'ProxyOverride=${clean(backup['ProxyOverride'])}',
    ].join('\n');
  }

  bool get supported => Platform.isWindows;

  /// Applies the proxy, preserving the previous configuration on first call.
  Future<bool> apply({String host = '127.0.0.1', required int port}) async {
    if (!supported) return false;
    try {
      if (!_backupFile.existsSync()) {
        final backup = <String, String?>{
          'ProxyEnable': await _queryValue('ProxyEnable'),
          'ProxyServer': await _queryValue('ProxyServer'),
          'ProxyOverride': await _queryValue('ProxyOverride'),
        };
        await _backupFile.writeAsString(jsonEncode(backup), flush: true);
        await _plainBackupFile.writeAsString(encodePlainBackup(backup), flush: true);
      }
      await _regAdd('ProxyEnable', 'REG_DWORD', '1');
      await _regAdd('ProxyServer', 'REG_SZ', '$host:$port');
      await _regAdd('ProxyOverride', 'REG_SZ', defaultBypass);
      _notifyWinInet();
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Restores the configuration saved before [apply] was called.
  Future<void> restore() async {
    if (!supported) return;
    try {
      if (!_backupFile.existsSync()) {
        await _deleteIfExists(_plainBackupFile);
        return;
      }
      final raw = jsonDecode(await _backupFile.readAsString());
      if (raw is Map) {
        await _restoreValue('ProxyEnable', 'REG_DWORD', raw['ProxyEnable']?.toString());
        await _restoreValue('ProxyServer', 'REG_SZ', raw['ProxyServer']?.toString());
        await _restoreValue('ProxyOverride', 'REG_SZ', raw['ProxyOverride']?.toString());
        _notifyWinInet();
      }
      await _deleteIfExists(_backupFile);
      await _deleteIfExists(_plainBackupFile);
    } catch (_) {
      // Never throw during teardown paths.
    }
  }

  Future<void> _deleteIfExists(File file) async {
    try {
      if (file.existsSync()) await file.delete();
    } catch (_) {}
  }

  /// Called on startup: if a backup exists from a previous crashed session,
  /// restore the user's original network settings immediately.
  Future<bool> recoverStale() async {
    if (!supported || !_backupFile.existsSync()) return false;
    await restore();
    return true;
  }

  Future<void> _restoreValue(String name, String type, String? value) async {
    if (value == null || value.isEmpty) {
      await Process.run('reg', ['delete', _regPath, '/v', name, '/f']).timeout(const Duration(seconds: 4));
    } else {
      await _regAdd(name, type, value);
    }
  }

  Future<void> _regAdd(String name, String type, String value) async {
    final res = await Process.run('reg', ['add', _regPath, '/v', name, '/t', type, '/d', value, '/f'])
        .timeout(const Duration(seconds: 4));
    if (res.exitCode != 0) {
      throw ProcessException('reg', ['add', name], res.stderr.toString(), res.exitCode);
    }
  }

  Future<String?> _queryValue(String name) async {
    final res = await Process.run('reg', ['query', _regPath, '/v', name]).timeout(const Duration(seconds: 4));
    if (res.exitCode != 0) return null;
    final out = res.stdout.toString();
    final pattern = RegExp('^\\s*${RegExp.escape(name)}\\s+REG_\\w+\\s+(.*?)\\s*\$', multiLine: true, caseSensitive: false);
    final match = pattern.firstMatch(out);
    if (match == null) return null;
    return match.group(1)?.trim();
  }

  static bool _ffiReady = false;
  static late final int Function(int, int, Pointer<Void>, int) _internetSetOption;

  static void _ensureFfi() {
    if (_ffiReady) return;
    final wininet = DynamicLibrary.open('wininet.dll');
    _internetSetOption = wininet.lookupFunction<
        Int32 Function(Int32, Uint32, Pointer<Void>, Uint32),
        int Function(int, int, Pointer<Void>, int)>('InternetSetOptionW');
    _ffiReady = true;
  }

  static void _notifyWinInet() {
    try {
      _ensureFfi();
      // INTERNET_OPTION_SETTINGS_CHANGED = 39, INTERNET_OPTION_REFRESH = 37
      _internetSetOption(0, 39, nullptr, 0);
      _internetSetOption(0, 37, nullptr, 0);
    } catch (_) {
      // Non-fatal: registry changes still apply to new processes.
    }
  }
}
