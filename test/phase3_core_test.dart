import 'package:flutter_test/flutter_test.dart';
import 'package:routa/core/compiler/singbox_config_compiler.dart';
import 'package:routa/core/models/app_settings.dart';
import 'package:routa/core/models/routing.dart';

void main() {
  group('Tailscale endpoint compilation', () {
    const settings = AppSettings(
      tailscaleEnabled: true,
      tailscaleAuthKey: 'tskey-auth-abc123',
      tailscaleControlUrl: 'https://control.example.com',
      tailscaleHostname: 'routa-test',
      tailscaleExitNode: 'exit-1',
      tailscaleAcceptRoutes: true,
    );

    test('emits tailscale endpoint with state directory and options', () {
      final result = SingboxConfigCompiler.compile(
        settings: settings,
        nodes: const [],
        scenes: const [],
        customRules: const [],
        finalTarget: RouteTarget.proxy,
        cacheFilePath: r'C:\routa\runtime\cache.db',
      );
      final endpoints = (result.config['endpoints'] as List).cast<Map<String, dynamic>>();
      expect(endpoints, hasLength(1));
      final ep = endpoints.single;
      expect(ep['type'], 'tailscale');
      expect(ep['tag'], 'tailscale');
      expect(ep['state_directory'], 'C:/routa/runtime/tailscale');
      expect(ep['auth_key'], 'tskey-auth-abc123');
      expect(ep['control_url'], 'https://control.example.com');
      expect(ep['hostname'], 'routa-test');
      expect(ep['exit_node'], 'exit-1');
      expect(ep['accept_routes'], isTrue);
    });

    test('routes tailnet CGNAT range through tailscale endpoint in rule mode', () {
      final result = SingboxConfigCompiler.compile(
        settings: settings,
        nodes: const [],
        scenes: const [],
        customRules: const [],
        finalTarget: RouteTarget.proxy,
      );
      final rules = (result.config['route']['rules'] as List).cast<Map<String, dynamic>>();
      expect(
        rules.any((r) => r['outbound'] == 'tailscale' && (r['ip_cidr'] as List?)?.join(',') == '100.64.0.0/10'),
        isTrue,
      );
    });

    test('omits endpoints when disabled and survives settings JSON round-trip', () {
      const off = AppSettings();
      final result = SingboxConfigCompiler.compile(
        settings: off,
        nodes: const [],
        scenes: const [],
        customRules: const [],
        finalTarget: RouteTarget.proxy,
      );
      expect(result.config.containsKey('endpoints'), isFalse);

      final restored = AppSettings.fromJson(settings.toJson());
      expect(restored.tailscaleEnabled, isTrue);
      expect(restored.tailscaleAuthKey, 'tskey-auth-abc123');
      expect(restored.tailscaleControlUrl, 'https://control.example.com');
      expect(restored.tailscaleHostname, 'routa-test');
      expect(restored.tailscaleExitNode, 'exit-1');
      expect(restored.tailscaleAcceptRoutes, isTrue);

      const windows = AppSettings(minimizeToTray: false, launchAtStartup: true);
      final windowsBack = AppSettings.fromJson(windows.toJson());
      expect(windowsBack.minimizeToTray, isFalse);
      expect(windowsBack.launchAtStartup, isTrue);
    });
  });
}
