import 'package:flutter_test/flutter_test.dart';
import 'package:routa/core/compiler/singbox_config_compiler.dart';
import 'package:routa/core/models/app_settings.dart';
import 'package:routa/core/models/routing.dart';

void main() {
  group('TUN advanced settings', () {
    test('defaults enable strict route for leak protection', () {
      const settings = AppSettings();
      expect(settings.tunMtu, 1500);
      expect(settings.tunStrictRoute, isTrue);

      final result = SingboxConfigCompiler.compile(
        settings: settings,
        nodes: const [],
        scenes: const [],
        customRules: const [],
        finalTarget: RouteTarget.proxy,
        forceTun: true,
      );
      final inbounds = (result.config['inbounds'] as List)
          .cast<Map<String, dynamic>>();
      final tun = inbounds.firstWhere((i) => i['type'] == 'tun');
      expect(tun['mtu'], 1500);
      expect(tun['strict_route'], isTrue);
      expect(tun['auto_route'], isTrue);
    });

    test('custom MTU and strict_route are emitted into the tun inbound', () {
      const settings = AppSettings(tunMtu: 1400, tunStrictRoute: true);
      final result = SingboxConfigCompiler.compile(
        settings: settings,
        nodes: const [],
        scenes: const [],
        customRules: const [],
        finalTarget: RouteTarget.proxy,
        forceTun: true,
      );
      final inbounds = (result.config['inbounds'] as List)
          .cast<Map<String, dynamic>>();
      final tun = inbounds.firstWhere((i) => i['type'] == 'tun');
      expect(tun['mtu'], 1400);
      expect(tun['strict_route'], isTrue);
    });

    test('JSON round-trip persists values and clamps invalid MTU', () {
      const settings = AppSettings(tunMtu: 1280, tunStrictRoute: true);
      final decoded = AppSettings.fromJson(settings.toJson());
      expect(decoded.tunMtu, 1280);
      expect(decoded.tunStrictRoute, isTrue);

      final legacy = AppSettings.fromJson(const {});
      expect(legacy.tunMtu, 1500);
      expect(legacy.tunStrictRoute, isTrue);
      expect(
        AppSettings.fromJson(const {'tunStrictRoute': false}).tunStrictRoute,
        isFalse,
      );

      expect(AppSettings.fromJson(const {'tunMtu': 100}).tunMtu, 1280);
      expect(AppSettings.fromJson(const {'tunMtu': 99999}).tunMtu, 9000);
    });
  });
}

// Fallback group coverage lives in its own test to keep this file focused.
