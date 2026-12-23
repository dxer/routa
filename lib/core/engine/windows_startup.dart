import 'dart:io';

/// Registers / unregisters Routa in the current user's Windows Run key.
class WindowsStartup {
  static const _runKey = r'HKCU\Software\Microsoft\Windows\CurrentVersion\Run';
  static const _valueName = 'Routa';
  static const minimizedArg = '--minimized';

  static bool get supported => Platform.isWindows;

  /// Command line written to the Run key so boot starts silently in the tray.
  static String buildCommandLine(String executablePath, {bool minimized = true}) {
    final trimmed = executablePath.trim();
    return minimized ? '"$trimmed" $minimizedArg' : '"$trimmed"';
  }

  static Future<bool> isEnabled() async {
    if (!supported) return false;
    try {
      final res = await Process.run(
        'reg',
        ['query', _runKey, '/v', _valueName],
      ).timeout(const Duration(seconds: 4));
      return res.exitCode == 0;
    } catch (_) {
      return false;
    }
  }

  static Future<void> apply(bool enabled) async {
    if (!supported) return;
    try {
      if (enabled) {
        final command = buildCommandLine(Platform.resolvedExecutable);
        await Process.run(
          'reg',
          ['add', _runKey, '/v', _valueName, '/t', 'REG_SZ', '/d', command, '/f'],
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
