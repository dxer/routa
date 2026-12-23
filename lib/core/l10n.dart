import 'package:flutter/widgets.dart';

import '../l10n/generated/app_localizations.dart';

export '../l10n/generated/app_localizations.dart';

/// Supported UI languages.
///
/// To add a language:
/// 1. Add its ARB file (`lib/l10n/app_<code>.arb`) and run `flutter gen-l10n`.
/// 2. Add the enum value below with its language code and native display name.
enum AppLanguage {
  zhHans('zh', '简体中文'),
  en('en', 'English');

  const AppLanguage(this.code, this.nativeName);

  final String code;
  final String nativeName;

  Locale get locale => Locale(code);

  static AppLanguage fromCode(String? code) {
    for (final language in values) {
      if (language.code == code) return language;
    }
    return zhHans;
  }
}

/// Synchronous access to generated [AppLocalizations] for non-widget code
/// (controllers, core models and engine errors).
///
/// Widgets should prefer `context.l10n` so locale changes rebuild them.
class L10n {
  L10n._();

  static AppLanguage _language = AppLanguage.zhHans;
  static AppLocalizations _current = lookupAppLocalizations(
    const Locale('zh'),
  );

  static AppLanguage get language => _language;

  static AppLocalizations get current => _current;

  static void setLanguage(AppLanguage language) {
    _language = language;
    _current = lookupAppLocalizations(language.locale);
  }

  static void setLanguageCode(String code) {
    setLanguage(AppLanguage.fromCode(code));
  }

  static AppLocalizations forCode(String? code) {
    return lookupAppLocalizations(AppLanguage.fromCode(code).locale);
  }

  /// Compatibility helper for pure functions that take an explicit `isZh`.
  /// When an extended language is active, the active generated localization is
  /// used instead of the boolean.
  static AppLocalizations resolve(bool isZh) {
    if (_language != AppLanguage.zhHans && _language != AppLanguage.en) {
      return _current;
    }
    return lookupAppLocalizations(Locale(isZh ? 'zh' : 'en'));
  }
}

/// Stringifies a watermark/argument value for generated message placeholders.
String l10nArg(Object? value) => value?.toString() ?? '';

extension L10nContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);

  bool get isZh => Localizations.localeOf(this).languageCode == 'zh';

  AppLanguage get language =>
      AppLanguage.fromCode(Localizations.localeOf(this).languageCode);
}
