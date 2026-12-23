import 'package:flutter_test/flutter_test.dart';
import 'package:routa/core/engine/android_vpn_channel.dart';
import 'package:routa/core/models/app_settings.dart';
import 'package:routa/core/models/builtin_app_rules.dart';

void main() {
  group('Built-in per-app proxy rules', () {
    test('single merged preset has unique package ids and core apps', () {
      expect(builtInAppRules, hasLength(1));
      final rule = builtInAppRules.single;
      expect(rule.id, 'common_google_apps');
      expect(rule.packages.toSet().length, rule.packages.length);
      expect(rule.packages, contains('org.telegram.messenger'));
      expect(rule.packages, contains('com.openai.chatgpt'));
      expect(rule.packages, contains('com.google.android.youtube'));
      expect(rule.packages, contains('com.android.chrome'));
      expect(rule.packages, contains('com.google.android.gms'));
      expect(rule.packages, contains('com.google.android.gsf'));
      expect(rule.packages, contains('com.android.vending'));
    });

    test('built-in rule switch defaults on and persists', () {
      expect(const AppSettings().perAppBuiltInRules, isTrue);
      const off = AppSettings(perAppBuiltInRules: false);
      expect(off.toJson()['perAppBuiltInRules'], isFalse);
      expect(AppSettings.fromJson(off.toJson()).perAppBuiltInRules, isFalse);
      expect(
        AppSettings.fromJson(const AppSettings().toJson()).perAppBuiltInRules,
        isTrue,
      );
    });

    test(
      'merge only imports installed packages without dropping selections',
      () {
        final rule = builtInAppRules.first;
        final installed = {
          'org.telegram.messenger',
          'com.openai.chatgpt',
          'com.example.not.in.preset',
        };
        const current = ['com.example.user.choice'];
        final next = mergeBuiltInAppSelection(
          selected: current,
          installedPackages: installed,
          rule: rule,
        );
        expect(next.first, 'com.example.user.choice');
        expect(
          next,
          containsAll(<String>['com.openai.chatgpt', 'org.telegram.messenger']),
        );
        expect(next, isNot(contains('com.example.not.in.preset')));
        expect(next.toSet().length, next.length);
        expect(current, ['com.example.user.choice']);

        final again = mergeBuiltInAppSelection(
          selected: next,
          installedPackages: installed,
          rule: rule,
        );
        expect(again, next);
        expect(
          countPendingBuiltInApps(
            selected: next,
            installedPackages: installed,
            rule: rule,
          ),
          0,
        );
        expect(
          countInstalledBuiltInApps(installedPackages: installed, rule: rule),
          2,
        );
      },
    );
    test('selected apps are sorted before unselected apps', () {
      const apps = [
        AndroidAppInfo(packageName: 'a', label: 'Alpha', isSystem: false),
        AndroidAppInfo(packageName: 's', label: 'System', isSystem: true),
        AndroidAppInfo(packageName: 'b', label: 'Beta', isSystem: false),
        AndroidAppInfo(packageName: 'z', label: 'Zeta', isSystem: true),
      ];
      final sorted = sortAppsSelectedFirst(apps, {'s', 'z'});
      expect(sorted.map((app) => app.packageName).toList(), [
        's',
        'z',
        'a',
        'b',
      ]);
    });
  });
}
