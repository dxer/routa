import 'dart:io';

/// Registers / unregisters Routa in the current user's Windows Run key.
class WindowsStartup {
  static const _runKey = r'HKCU\Software\Microsoft\Windows\CurrentVersion\Run';
  static const _valueName = 'Routa';

  static bool get supported => Platform.isWindows;

  static Future<void> apply(bool enabled) async {
    if (!supported) return;
    try {
      if (enabled) {
        final exe = Platform.resolvedExecutable;
        await Process.run(
          'reg',
          ['add', _runKey, '/v', _valueName, '/t', 'REG_SZ', '/d', '"$exe"', '/f'],
        ).timeout(const Duration(seconds: 4));
      } else {
        await Process.run(
          'reg',
          ['delete', _runKey, '/v', _valueName, '/f'],
        ).timeout(const Duration(seconds: 4));
      }
    } catch (_) {
      // Registry updates are best-effort and must never block the UI.
    }
  }
}
