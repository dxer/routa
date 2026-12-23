import 'package:flutter_test/flutter_test.dart';
import 'package:routa/core/l10n.dart';

void main() {
  tearDown(() {
    L10n.setLanguage(AppLanguage.zhHans);
  });

  group('L10n abstraction', () {
    test('resolves zh/en from the active language', () {
      L10n.setLanguage(AppLanguage.zhHans);
      expect(tr('设置', 'Settings'), '设置');
      L10n.setLanguage(AppLanguage.en);
      expect(tr('设置', 'Settings'), 'Settings');
      expect(AppLanguage.fromCode('en'), AppLanguage.en);
      expect(AppLanguage.fromCode('zh'), AppLanguage.zhHans);
      expect(AppLanguage.fromCode('unknown'), AppLanguage.zhHans);
    });

    test('trIn resolves a specific language without touching global state', () {
      L10n.setLanguage(AppLanguage.en);
      expect(L10n.trIn(AppLanguage.zhHans, '中文', 'English'), '中文');
      expect(L10n.trIn(AppLanguage.en, '中文', 'English'), 'English');
      expect(L10n.current, AppLanguage.en);
    });

    test('AppText exposes language-aware translation and legacy flags', () {
      const text = AppText(AppLanguage.en);
      expect(text.isZh, isFalse);
      expect(text.tr('中文', 'English'), 'English');
      expect(text.t('中文', 'English'), 'English');
      expect(text.languageName, 'English');
    });

    test('trForBool keeps explicit zh/en and prefers extended languages', () {
      L10n.setLanguage(AppLanguage.zhHans);
      expect(trForBool(true, '中文', 'English'), '中文');
      expect(trForBool(false, '中文', 'English'), 'English');
    });

    test('trArgs substitutes placeholders after resolving language', () {
      L10n.setLanguage(AppLanguage.zhHans);
      expect(trArgs('已选 {0} 个，共 {1} 个', '{0} selected of {1}', [3, 9]), '已选 3 个，共 9 个');
      L10n.setLanguage(AppLanguage.en);
      expect(trArgs('已选 {0} 个，共 {1} 个', '{0} selected of {1}', [3, 9]), '3 selected of 9');
      expect(const AppText(AppLanguage.en).trArgs('共 {0} 项', '{0} items', [2]), '2 items');
      expect(AppText(AppLanguage.zhHans).trArgs('共 {0} 项', '{0} items', [2]), '共 2 项');
    });

    test('language codes drive settings and pickers', () {
      expect(AppLanguage.values.map((l) => l.code).toList(), ['zh', 'en']);
      expect(AppLanguage.values.map((l) => l.nativeName).toList(), ['简体中文', 'English']);
    });
  });
}
