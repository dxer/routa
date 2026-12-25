import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../features/activity/activity_page.dart';
import '../../features/settings/pages/advanced_connection_page.dart';
import '../../features/settings/pages/appearance_page.dart';
import '../../features/settings/pages/automation_page.dart';
import '../../features/backup/backup_sync_page.dart';
import '../../features/settings/pages/diagnostics_page.dart';
import '../../features/settings/pages/dns_page.dart';
import '../../features/settings/pages/notifications_page.dart';
import '../../features/settings/pages/per_app_proxy_page.dart';
import '../../features/settings/pages/privacy_page.dart';
import '../../features/routing/routing_page.dart';
import '../../features/settings/pages/tailscale_page.dart';
import '../../features/settings/pages/updates_about_page.dart';
import '../state/app_ui_state.dart';

/// Stable full-screen pages that can be safely recreated after process death.
/// Editors/dialogs with unsaved input are intentionally excluded.
Widget? buildRestorablePage(String name) {
  return switch (name) {
    'activity' => const ActivityPage(),
    'settings/per-app' => Platform.isAndroid ? const PerAppProxyPage() : null,
    'settings/dns' => const DnsPage(),
    'settings/advanced-connection' => const AdvancedConnectionPage(),
    'settings/tailscale' => const TailscalePage(),
    'settings/appearance' => const AppearancePage(),
    'settings/notifications' =>
      Platform.isAndroid ? const NotificationsPage() : null,
    'settings/automation' => const AutomationPage(),
    'settings/backup-sync' => const BackupSyncPage(),
    'settings/updates-about' => const UpdatesAboutPage(),
    'settings/routing' => const RoutingPage(),
    'settings/diagnostics' => const DiagnosticsPage(),
    'settings/delay-test-urls' => const DelayTestUrlsPage(),
    'settings/privacy' => const PrivacyPage(),
    _ => null,
  };
}

bool isRestorablePageName(String? name) =>
    name != null && buildRestorablePage(name) != null;

String? restorableRouteNameForPage(Widget page) {
  if (page is PerAppProxyPage) return 'settings/per-app';
  if (page is DnsPage) return 'settings/dns';
  if (page is AdvancedConnectionPage) return 'settings/advanced-connection';
  if (page is TailscalePage) return 'settings/tailscale';
  if (page is AppearancePage) return 'settings/appearance';
  if (page is NotificationsPage) return 'settings/notifications';
  if (page is AutomationPage) return 'settings/automation';
  if (page is BackupSyncPage) return 'settings/backup-sync';
  if (page is UpdatesAboutPage) return 'settings/updates-about';
  if (page is RoutingPage) return 'settings/routing';
  if (page is DiagnosticsPage) return 'settings/diagnostics';
  if (page is DelayTestUrlsPage) return 'settings/delay-test-urls';
  if (page is PrivacyPage) return 'settings/privacy';
  if (page is ActivityPage) return 'activity';
  return null;
}

/// Tracks the route stack and persists only stable, restorable page names.
class AppNavigationObserver extends NavigatorObserver {
  AppNavigationObserver(this._store);

  final AppUiStateStore _store;
  final List<Route<dynamic>> _routes = [];
  bool _ready = false;

  List<String> get _restorableRoutes => [
        for (final route in _routes)
          if (isRestorablePageName(route.settings.name))
            route.settings.name!,
      ];

  void markReady() {
    _ready = true;
    _store.setRoutes(_restorableRoutes);
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.add(route);
    _persist();
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.remove(route);
    _persist();
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    _routes.remove(route);
    _persist();
  }

  @override
  void didReplace({Route<dynamic>? newRoute, Route<dynamic>? oldRoute}) {
    final index = oldRoute == null ? -1 : _routes.indexOf(oldRoute);
    if (index >= 0) {
      if (newRoute != null) {
        _routes[index] = newRoute;
      } else {
        _routes.removeAt(index);
      }
    } else if (newRoute != null) {
      _routes.add(newRoute);
    }
    _persist();
  }

  void _persist() {
    if (!_ready) return;
    _store.setRoutes(_restorableRoutes);
  }
}

final appNavigationObserverProvider = Provider<AppNavigationObserver>(
  (ref) => AppNavigationObserver(ref.watch(appUiStateProvider)),
);
