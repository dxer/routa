import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:routa/core/l10n.dart';

void main() {
  tearDown(() {
    L10n.setLanguage(AppLanguage.zhHans);
  });

  group('Generated localization', () {
    test('resolves zh/en messages and placeholders', () {
      final zh = lookupAppLocalizations(const Locale('zh'));
      final en = lookupAppLocalizations(const Locale('en'));
      expect(zh.nav_connect, '连接');
      expect(en.nav_connect, 'Connect');
      expect(zh.region_hk, '香港');
      expect(en.region_hk, 'Hong Kong');
      expect(zh.group_summary_nodes_arg0_arg1_arg2('自动优选', '2', ''), '自动优选 · 2 节点');
      expect(
        en.group_summary_nodes_arg0_arg1_arg2('Auto select', '2', ''),
        'Auto select · 2 nodes',
      );
    });

    test('language codes drive settings and pickers', () {
      expect(AppLanguage.values.map((l) => l.code).toList(), ['zh', 'en']);
      expect(
        AppLanguage.values.map((l) => l.nativeName).toList(),
        ['简体中文', 'English'],
      );
      expect(AppLanguage.fromCode('en'), AppLanguage.en);
      expect(AppLanguage.fromCode('zh'), AppLanguage.zhHans);
      expect(AppLanguage.fromCode('unknown'), AppLanguage.zhHans);
    });

    test('L10n exposes generated localizations for non-widget code', () {
      expect(L10n.current.nav_connect, '连接');
      L10n.setLanguage(AppLanguage.en);
      expect(L10n.current.nav_connect, 'Connect');
      expect(L10n.forCode('zh').nav_connect, '连接');
      expect(L10n.resolve(true).nav_connect, '连接');
      expect(L10n.resolve(false).nav_connect, 'Connect');
      expect(l10nArg(null), '');
      expect(l10nArg(3), '3');
    });
  });
}
