import 'package:flutter_test/flutter_test.dart';
import 'package:routa/core/models/app_settings.dart';

void main() {
  group('Android notification display settings', () {
    test('default to showing both live speed and node name', () {
      const settings = AppSettings();
      expect(settings.notifyShowSpeed, isTrue);
      expect(settings.notifyShowNode, isTrue);
    });

    test('round-trip through store JSON', () {
      const settings = AppSettings(
        notifyShowSpeed: false,
        notifyShowNode: false,
        clashApiPort: 19090,
        language: 'en',
        proxyMode: ProxyMode.global,
      );
      final decoded = AppSettings.fromJson(settings.toJson());
      expect(decoded.notifyShowSpeed, isFalse);
      expect(decoded.notifyShowNode, isFalse);
      expect(decoded.clashApiPort, 19090);
      expect(decoded.language, 'en');
      expect(decoded.proxyMode, ProxyMode.global);
    });

    test('older stores without notification keys keep defaults', () {
      final decoded = AppSettings.fromJson(const {'language': 'zh'});
      expect(decoded.notifyShowSpeed, isTrue);
      expect(decoded.notifyShowNode, isTrue);
    });

    test('copyWith can toggle individual notification options', () {
      const base = AppSettings();
      final next = base.copyWith(notifyShowSpeed: false);
      expect(next.notifyShowSpeed, isFalse);
      expect(next.notifyShowNode, isTrue);
    });
  });
}
