import 'package:flutter_test/flutter_test.dart';
import 'package:routa/core/engine/engine_service.dart';
import 'package:routa/core/engine/system_proxy.dart';
import 'package:routa/core/engine/windows_startup.dart';
import 'package:routa/core/utils/local_dialog.dart';

void main() {
  group('SystemProxy Windows helpers', () {
    test('defaultBypass covers localhost, RFC1918, link-local and .local', () {
      final entries = SystemProxy.defaultBypass.split(';').toSet();
      expect(entries, contains('localhost'));
      expect(entries, contains('127.*'));
      expect(entries, contains('10.*'));
      for (var i = 16; i <= 31; i++) {
        expect(entries, contains('172.$i.*'));
      }
      expect(entries, contains('169.254.*'));
      expect(entries, contains('192.168.*'));
      expect(entries, contains('*.local'));
      expect(entries, contains('<local>'));
      // Do not remove default loopback bypass.
      expect(entries, isNot(contains('<-loopback>')));
    });

    test('encodePlainBackup formats clean key=value lines for WM_ENDSESSION', () {
      final encoded = SystemProxy.encodePlainBackup({
        'ProxyEnable': '0x0',
        'ProxyServer': '127.0.0.1:3067\r\n',
        'ProxyOverride': null,
      });
      expect(
        encoded,
        'ProxyEnable=0x0\nProxyServer=127.0.0.1:3067\nProxyOverride=',
      );
    });
  });

  group('WindowsStartup', () {
    test('buildCommandLine quotes path and appends --minimized', () {
      expect(
        WindowsStartup.buildCommandLine(r'C:\Program Files\Routa\routa.exe'),
        r'"C:\Program Files\Routa\routa.exe" --minimized',
      );
      expect(
        WindowsStartup.buildCommandLine(
          r'D:\Routa\routa.exe',
          minimized: false,
        ),
        r'"D:\Routa\routa.exe"',
      );
    });
  });

  group('LocalDialog Windows filters', () {
    test('matches suggested file extension', () {
      expect(
        LocalDialog.windowsSaveFilter('routa-diagnostics.txt'),
        contains('*.txt'),
      );
      expect(
        LocalDialog.windowsSaveFilter('config.yaml'),
        contains('*.yaml'),
      );
      expect(
        LocalDialog.windowsSaveFilter('backup.json'),
        contains('*.json'),
      );
    });
  });

  group('EngineService Windows error humanization', () {
    test('explains administrator requirement for TUN mode', () {
      final zh = EngineService.humanizeError(
        'TUN mode on Windows requires administrator privileges.',
        isZh: true,
      );
      final en = EngineService.humanizeError(
        'wintun: Access is denied.',
        isZh: false,
      );
      expect(zh, contains('管理员'));
      expect(en.toLowerCase(), contains('administrator'));
    });
  });
}
