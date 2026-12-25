/// Persisted shell/navigation state restored after Android process recreation
/// or an intentional UI-process release by the power saver.
class AppUiState {
  const AppUiState({
    this.tab = 0,
    this.settingsCategory = 0,
    this.routes = const [],
  });

  final int tab;
  final int settingsCategory;
  final List<String> routes;

  AppUiState copyWith({
    int? tab,
    int? settingsCategory,
    List<String>? routes,
  }) {
    return AppUiState(
      tab: tab ?? this.tab,
      settingsCategory: settingsCategory ?? this.settingsCategory,
      routes: routes ?? this.routes,
    );
  }

  Map<String, dynamic> toJson() => {
        'tab': tab,
        'settingsCategory': settingsCategory,
        'routes': routes,
      };

  factory AppUiState.fromJson(Map<String, dynamic> json) {
    final tab = (json['tab'] as num?)?.toInt() ?? 0;
    final category = (json['settingsCategory'] as num?)?.toInt() ?? 0;
    final rawRoutes = json['routes'];
    final routes = <String>[];
    if (rawRoutes is List) {
      for (final raw in rawRoutes) {
        final name = raw?.toString().trim() ?? '';
        if (name.isNotEmpty && !routes.contains(name)) routes.add(name);
      }
    }
    return AppUiState(
      tab: tab.clamp(0, 2),
      settingsCategory: category.clamp(0, 3),
      routes: routes,
    );
  }
}
