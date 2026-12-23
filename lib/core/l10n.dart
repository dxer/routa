import 'package:flutter/widgets.dart';

/// Supported UI languages.
///
/// To add a language later:
/// 1. Add an enum value with its language code and display name.
/// 2. Register a catalog in `L10n.registerCatalog` keyed by the Chinese source
///    string (falling back to the English source string) for any pair produced
///    by `tr(zh, en)`.
/// Code that already uses `tr(...)` / `context.tr(...)` needs no changes.
enum AppLanguage {
  zhHans('zh', '简体中文'),
  en('en', 'English');

  const AppLanguage(this.code, this.nativeName);

  final String code;
  final String nativeName;

  static AppLanguage fromCode(String? code) {
    for (final language in values) {
      if (language.code == code) return language;
    }
    return zhHans;
  }
}

/// Central translation registry + resolver.
class L10n {
  L10n._();

  static AppLanguage _current = AppLanguage.zhHans;
  static final Map<AppLanguage, Map<String, String>> _catalogs = {};

  static AppLanguage get current => _current;

  static void setLanguage(AppLanguage language) {
    _current = language;
  }

  static void setLanguageCode(String code) {
    _current = AppLanguage.fromCode(code);
  }

  /// Registers translations for a language. Keys may be the Chinese source
  /// string (preferred) or the English source string.
  static void registerCatalog(AppLanguage language, Map<String, String> catalog) {
    _catalogs[language] = Map<String, String>.unmodifiable(catalog);
  }

  /// Resolves a `(Chinese, English)` source pair for [language].
  ///
  /// zh/en need no catalog; any additional language looks up the Chinese source
  /// first, then the English source, then falls back to English.
  static String trIn(AppLanguage language, String zh, String en) {
    if (language == AppLanguage.zhHans) return zh;
    if (language == AppLanguage.en) return en;
    final catalog = _catalogs[language];
    if (catalog != null) {
      final byZh = catalog[zh];
      if (byZh != null) return byZh;
      final byEn = catalog[en];
      if (byEn != null) return byEn;
    }
    return en;
  }

  static String tr(String zh, String en) => trIn(_current, zh, en);

  /// Like [trIn], but substitutes `{0}`, `{1}`, … placeholders with [args]
  /// after resolving the template. Catalog entries should keep the same
  /// placeholders so translated templates work for any language.
  static String trArgsIn(AppLanguage language, String zh, String en, List<Object?> args) {
    var out = trIn(language, zh, en);
    for (var i = 0; i < args.length; i++) {
      out = out.replaceAll('{$i}', '${args[i] ?? ''}');
    }
    return out;
  }

  static String trArgs(String zh, String en, List<Object?> args) => trArgsIn(_current, zh, en, args);
}

/// Global shorthand: resolves against the active UI language.
String tr(String zh, String en) => L10n.tr(zh, en);

/// Parameterized variant: templates use `{0}`, `{1}`, … placeholders.
String trArgs(String zh, String en, List<Object?> args) => L10n.trArgs(zh, en, args);

/// Compatibility helper for pure functions that still take `bool isZh`.
/// For zh/en it honours the explicit flag (keeps those helpers unit-testable
/// without a widget tree); when an extended language is active it translates
/// through its catalog instead.
String trForBool(bool isZh, String zh, String en) {
  final current = L10n.current;
  if (current != AppLanguage.zhHans && current != AppLanguage.en) {
    return L10n.trIn(current, zh, en);
  }
  return isZh ? zh : en;
}

/// Parameterized variant of [trForBool] using `{0}`, `{1}`, … placeholders.
String trForBoolArgs(bool isZh, String zh, String en, List<Object?> args) {
  var out = trForBool(isZh, zh, en);
  for (var i = 0; i < args.length; i++) {
    out = out.replaceAll('{$i}', '${args[i] ?? ''}');
  }
  return out;
}

class AppText {
  const AppText(this.language);

  final AppLanguage language;

  bool get isZh => language == AppLanguage.zhHans;

  String tr(String zh, String en) => L10n.trIn(language, zh, en);

  String trArgs(String zh, String en, List<Object?> args) => L10n.trArgsIn(language, zh, en, args);

  /// Legacy alias kept for existing call sites.
  String t(String zh, String en) => tr(zh, en);

  String get languageName => language.nativeName;
}

class L10nScope extends InheritedWidget {
  const L10nScope({super.key, required this.text, required super.child});

  final AppText text;

  static AppText of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<L10nScope>();
    return scope?.text ?? const AppText(AppLanguage.zhHans);
  }

  @override
  bool updateShouldNotify(L10nScope oldWidget) => oldWidget.text.language != text.language;
}

extension L10nContext on BuildContext {
  AppText get t => L10nScope.of(this);
  bool get isZh => L10nScope.of(this).language == AppLanguage.zhHans;
  AppLanguage get language => L10nScope.of(this).language;
  String tr(String zh, String en) => L10nScope.of(this).tr(zh, en);
  String trArgs(String zh, String en, List<Object?> args) => L10nScope.of(this).trArgs(zh, en, args);
}
