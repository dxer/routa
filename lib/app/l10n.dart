import 'package:flutter/widgets.dart';

class AppText {
  const AppText(this.isZh);
  final bool isZh;

  String t(String zh, String en) => isZh ? zh : en;

  String get languageName => isZh ? '简体中文' : 'English';
}

class L10nScope extends InheritedWidget {
  const L10nScope({super.key, required this.text, required super.child});

  final AppText text;

  static AppText of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<L10nScope>();
    return scope?.text ?? const AppText(true);
  }

  @override
  bool updateShouldNotify(L10nScope oldWidget) => oldWidget.text.isZh != text.isZh;
}

extension L10nContext on BuildContext {
  AppText get t => L10nScope.of(this);
  bool get isZh => L10nScope.of(this).isZh;
}
