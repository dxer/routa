import 'package:flutter_test/flutter_test.dart';
import 'package:routa/core/engine/android_vpn_channel.dart';
import 'package:routa/core/models/builtin_app_rules.dart';

void main() {
  group('Built-in per-app proxy rules', () {
    test('common preset has unique package ids and core apps', () {
      expect(builtInAppRules, isNotEmpty);
      final rule = builtInAppRules.first;
      expect(rule.packages.toSet().length, rule.packages.length);
      expect(rule.packages, contains('org.telegram.messenger'));
      expect(rule.packages, contains('com.openai.chatgpt'));
      expect(rule.packages, contains('com.google.android.youtube'));
      expect(rule.packages, contains('com.android.chrome'));
      final services = builtInAppRules.firstWhere(
        (item) => item.id == 'google_services',
      );
      expect(services.packages, contains('com.google.android.gms'));
      expect(services.packages, contains('com.android.vending'));
      expect(rule.packages, isNot(contains('com.google.android.gms')));
    });

    test('merge only imports installed packages without dropping selections', () {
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
      expect(next, containsAll(<String>['com.openai.chatgpt', 'org.telegram.messenger']));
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
      expect(countInstalledBuiltInApps(installedPackages: installed, rule: rule), 2);
    });
    test('selected apps are sorted before unselected apps', () {
      const apps = [
        AndroidAppInfo(packageName: 'a', label: 'Alpha', isSystem: false),
        AndroidAppInfo(packageName: 's', label: 'System', isSystem: true),
        AndroidAppInfo(packageName: 'b', label: 'Beta', isSystem: false),
        AndroidAppInfo(packageName: 'z', label: 'Zeta', isSystem: true),
      ];
      final sorted = sortAppsSelectedFirst(apps, {'s', 'z'});
      expect(
        sorted.map((app) => app.packageName).toList(),
        ['s', 'z', 'a', 'b'],
      );
    });
  });
}
