import 'package:flutter_test/flutter_test.dart';
import 'package:routa/core/compiler/singbox_config_compiler.dart';
import 'package:routa/core/models/app_settings.dart';
import 'package:routa/core/models/routing.dart';
import 'package:routa/core/utils/proxy_http.dart';

void main() {
  tearDown(() => ProxyHttp.setLocalProxyPort(null));

  group('ProxyHttp', () {
    test('returns DIRECT when no local proxy port is set', () {
      ProxyHttp.setLocalProxyPort(null);
      expect(
        ProxyHttp.findProxyForUri(Uri.parse('https://example.com/sub')),
        'DIRECT',
      );
    });

    test('routes public hosts through local mixed port when connected', () {
      ProxyHttp.setLocalProxyPort(7890);
      expect(
        ProxyHttp.findProxyForUri(Uri.parse('https://api.github.com/releases')),
        'PROXY 127.0.0.1:7890',
      );
      expect(
        ProxyHttp.findProxyForUri(Uri.parse('http://www.gstatic.com/generate_204')),
        'PROXY 127.0.0.1:7890',
      );
    });

    test('bypasses proxy for loopback, LAN and .local hosts', () {
      ProxyHttp.setLocalProxyPort(7890);
      for (final url in [
        'http://127.0.0.1:9090/version',
        'http://localhost:8080/dav',
        'http://192.168.1.20:5005/webdav',
        'http://10.0.0.2/backup.json',
        'http://172.16.5.4/backup.json',
        'http://nas.local:5005/backup.json',
        'http://[::1]:8080/test',
      ]) {
        expect(
          ProxyHttp.findProxyForUri(Uri.parse(url)),
          'DIRECT',
          reason: url,
        );
      }
    });

    test('rejects invalid ports', () {
      ProxyHttp.setLocalProxyPort(0);
      expect(ProxyHttp.localProxyPort, isNull);
      ProxyHttp.setLocalProxyPort(70000);
      expect(ProxyHttp.localProxyPort, isNull);
    });
  });

  group('SingboxConfigCompiler clash_api secret', () {
    test('emits secret when provided and omits when null or empty', () {
      final withSecret = SingboxConfigCompiler.compile(
        settings: const AppSettings(),
        nodes: const [],
        scenes: const [],
        customRules: const [],
        finalTarget: const RouteTarget(TargetKind.proxy),
        clashApiSecret: 'deadbeef01234567deadbeef01234567',
      );
      final apiWith = (withSecret.config['experimental'] as Map)['clash_api'] as Map;
      expect(apiWith['secret'], 'deadbeef01234567deadbeef01234567');

      final withoutSecret = SingboxConfigCompiler.compile(
        settings: const AppSettings(),
        nodes: const [],
        scenes: const [],
        customRules: const [],
        finalTarget: const RouteTarget(TargetKind.proxy),
      );
      final apiWithout =
          (withoutSecret.config['experimental'] as Map)['clash_api'] as Map;
      expect(apiWithout.containsKey('secret'), isFalse);
    });
  });
}
