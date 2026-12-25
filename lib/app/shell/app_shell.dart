import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/engine/android_vpn_channel.dart';
import '../../core/engine/engine_service.dart';
import '../../core/import/deep_link.dart';
import '../../core/models/app_settings.dart';
import '../../core/update/update_controller.dart';
import '../../features/dashboard/dashboard_page.dart';
import '../../features/proxies/proxies_page.dart';
import '../../features/settings/settings_page.dart';
import '../l10n.dart';
import '../state/app_controller.dart';
import '../state/app_ui_state.dart';
import '../theme/routa_theme.dart';
import '../widgets/import_helpers.dart';
import '../widgets/routa_widgets.dart';
import '../widgets/update_dialog.dart';
import 'app_route_restoration.dart';

class _NavItem {
  const _NavItem(this.icon, this.activeIcon, this.id);
  final IconData icon;
  final IconData activeIcon;
  final String id;

  String label(bool isZh) {
    final l = L10n.resolve(isZh);
    return switch (id) {
      'connect' => l.nav_connect,
      'proxies' => l.nav_proxies,
      _ => l.nav_settings,
    };
  }
}

const _navItems = <_NavItem>[
  _NavItem(
    Icons.shield_outlined,
    Icons.shield_rounded,
    'connect',
  ),
  _NavItem(Icons.hub_outlined, Icons.hub_rounded, 'proxies'),
  _NavItem(Icons.settings_outlined, Icons.settings_rounded, 'settings'),
];

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  int _index = 0;
  final Set<int> _visited = {0};
  List<String> _restoreRoutes = const [];
  StreamSubscription<String>? _deepLinkSub;
  StreamSubscription<String>? _actionSub;
  Timer? _updateTimer;

  @override
  void initState() {
    super.initState();
    final store = ref.read(appUiStateProvider);
    _index = store.state.tab.clamp(0, 2);
    _visited.add(_index);
    _restoreRoutes = List<String>.of(store.state.routes);
    _deepLinkSub = AndroidVpnChannel.deepLinkEvents().listen(_onDeepLink);
    _actionSub = AndroidVpnChannel.actionEvents().listen(_onAction);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(appControllerProvider.notifier).setActiveTab(_index);
      _restoreNavigation();
      unawaited(ref.read(updateControllerProvider.notifier).initialize());
      _syncUpdateTimer(ref.read(appControllerProvider).appInForeground);
    });
  }

  void _restoreNavigation() {
    final routes = _restoreRoutes;
    _restoreRoutes = const [];
    for (final name in routes) {
      final page = buildRestorablePage(name);
      if (page == null) continue;
      unawaited(
        Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => page,
            settings: RouteSettings(name: name),
          ),
        ),
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      ref.read(appNavigationObserverProvider).markReady();
    });
  }

  void _syncUpdateTimer(bool foreground) {
    if (!mounted) return;
    _updateTimer?.cancel();
    _updateTimer = null;
    if (!foreground) return;
    _updateTimer = Timer.periodic(const Duration(hours: 6), (_) {
      if (!mounted || !ref.read(appControllerProvider).appInForeground) return;
      unawaited(ref.read(updateControllerProvider.notifier).maybeAutoCheck());
    });
  }

  @override
  void dispose() {
    _updateTimer?.cancel();
    _deepLinkSub?.cancel();
    _actionSub?.cancel();
    super.dispose();
  }

  void _onAction(String action) {
    final controller = ref.read(appControllerProvider.notifier);
    if (action == 'cycleMode') {
      hapticSelect();
      controller.cycleProxyMode();
      return;
    }
    if (action.startsWith('setModeReload:') || action.startsWith('setMode:')) {
      final needsReload = action.startsWith('setModeReload:');
      final raw = action.substring(
        needsReload ? 'setModeReload:'.length : 'setMode:'.length,
      );
      final mode = switch (raw) {
        'global' => ProxyMode.global,
        'direct' => ProxyMode.direct,
        'rule' => ProxyMode.rule,
        _ => null,
      };
      if (mode != null) {
        hapticSelect();
        controller.applyModeFromNotification(mode, reload: needsReload);
      }
    }
  }

  void _onDeepLink(String raw) {
    final parsed = parseDeepLink(raw);
    if (parsed == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      await confirmAndImportText(
        context,
        ref,
        parsed.importText,
        name: parsed.name,
        sourceLabel: 'Deep link',
      );
    });
  }

  void _goTo(int index) {
    if (index == _index) return;
    hapticSelect();
    ref.read(appUiStateProvider).setTab(index);
    final controller = ref.read(appControllerProvider.notifier);
    controller.setActiveTab(index);
    if (index == 1) {
      unawaited(controller.refreshProxies());
    }
    setState(() {
      _visited.add(index);
      _index = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(
      appControllerProvider.select((s) => s.appInForeground),
      (previous, next) => _syncUpdateTimer(next),
    );
    ref.listen<String?>(
      updateControllerProvider.select((s) => s.promptVersion),
      (previous, next) {
        if (next == null) return;
        WidgetsBinding.instance.addPostFrameCallback((_) async {
          if (!mounted) return;
          ref.read(updateControllerProvider.notifier).consumePrompt();
          await showUpdateDialog(context);
        });
      },
    );
    ref.listen<int>(appControllerProvider.select((s) => s.noticeSeq), (
      previous,
      next,
    ) {
      final s = ref.read(appControllerProvider);
      final message = s.notice;
      if (message == null) return;
      final p = context.palette;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final messenger = ScaffoldMessenger.of(context);
        messenger.hideCurrentSnackBar();
        messenger.showSnackBar(
          SnackBar(
            backgroundColor: s.noticeError ? p.danger : null,
            duration: Duration(seconds: s.noticeError ? 4 : 3),
            content: Row(
              children: [
                Icon(
                  s.noticeError
                      ? Icons.error_outline_rounded
                      : Icons.check_circle_outline_rounded,
                  size: 18,
                  color: s.noticeError
                      ? RoutaPalette.onColor(p.danger)
                      : (p.isDark ? p.accent : p.surface),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    message,
                    style: TextStyle(
                      fontSize: 13,
                      color: s.noticeError
                          ? RoutaPalette.onColor(p.danger)
                          : (p.isDark ? p.text : p.surface),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      });
    });

    final engineStatus = ref.watch(
      appControllerProvider.select((s) => s.engineStatus),
    );
    final foreground = ref.watch(
      appControllerProvider.select((s) => s.appInForeground),
    );

    // Keep tab state alive after first visit, but avoid building the heavy
    // node list and settings pages on cold start when they aren't visible.
    final pages = <Widget>[
      _visited.contains(0)
          ? DashboardPage(active: _index == 0, onOpenProxies: () => _goTo(1))
          : const SizedBox.shrink(),
      _visited.contains(1) ? const ProxiesPage() : const SizedBox.shrink(),
      _visited.contains(2) ? const SettingsPage() : const SizedBox.shrink(),
    ];

    final p = context.palette;
    final overlayStyle = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: p.isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: p.isDark ? Brightness.dark : Brightness.light,
      systemStatusBarContrastEnforced: false,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarDividerColor: Colors.transparent,
      systemNavigationBarIconBrightness: p.isDark
          ? Brightness.light
          : Brightness.dark,
      systemNavigationBarContrastEnforced: false,
    );

    final appVersion = ref.watch(
      updateControllerProvider.select((s) => s.currentVersion?.name),
    );
    final wide = MediaQuery.sizeOf(context).width >= 960;
    final content = SafeArea(
      top: true,
      bottom: wide && _index != 0,
      child: IndexedStack(
        index: _index,
        children: [
          for (var i = 0; i < pages.length; i++)
            TickerMode(
              enabled: i == _index && foreground,
              child: AnimatedOpacity(
                opacity: i == _index ? 1 : 0,
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                child: pages[i],
              ),
            ),
        ],
      ),
    );

    // The VPN switch floats above the bottom navigation bar instead of being
    // merged into it; keep content outside the floating pill.
    final stackedContent = Stack(
      fit: StackFit.expand,
      children: [
        content,
        if (_index == 0)
          Positioned(
            left: 0,
            right: 0,
            bottom: wide ? 12 : 10,
            child: SafeArea(
              top: false,
              bottom: wide,
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: wide ? 480 : 420),
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 20),
                    child: HomeVpnSwitch(),
                  ),
                ),
              ),
            ),
          ),
      ],
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: overlayStyle,
      child: Scaffold(
        backgroundColor: p.bg,
        body: wide
            ? Row(
                children: [
                  _SideRail(
                    index: _index,
                    onSelect: _goTo,
                    status: engineStatus,
                    foreground: foreground,
                    version: appVersion,
                  ),
                  Expanded(child: stackedContent),
                ],
              )
            : stackedContent,
        bottomNavigationBar: wide
            ? null
            : _BottomBar(index: _index, onSelect: _goTo),
      ),
    );
  }
}

class _SideRail extends StatelessWidget {
  const _SideRail({
    required this.index,
    required this.onSelect,
    required this.status,
    required this.foreground,
    this.version,
  });
  final int index;
  final ValueChanged<int> onSelect;
  final EngineStatus status;
  final bool foreground;
  final String? version;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isZh = context.isZh;
    return Container(
      width: 96,
      color: p.surface,
      child: SafeArea(
        right: false,
        child: Column(
          children: [
            const SizedBox(height: 20),
            const RoutaLogo(size: 40),
            const SizedBox(height: 24),
            for (var i = 0; i < _navItems.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: _RailItem(
                  item: _navItems[i],
                  selected: i == index,
                  label: _navItems[i].label(isZh),
                  onTap: () => onSelect(i),
                ),
              ),
            const Spacer(),
            _RailStatus(
              status: status,
              foreground: foreground,
              version: version,
            ),
            const SizedBox(height: 14),
          ],
        ),
      ),
    );
  }
}

class _RailItem extends StatelessWidget {
  const _RailItem({
    required this.item,
    required this.selected,
    required this.label,
    required this.onTap,
  });
  final _NavItem item;
  final bool selected;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      selected: selected,
      button: true,
      label: label,
      child: InkWell(
        borderRadius: BorderRadius.circular(RoutaTheme.radiusMd),
        onTap: onTap,
        child: SizedBox(
          width: 68,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  curve: Curves.easeOutCubic,
                  width: 56,
                  height: 32,
                  decoration: BoxDecoration(
                    color: selected ? p.accentSoft : Colors.transparent,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Icon(
                    selected ? item.activeIcon : item.icon,
                    size: 22,
                    color: selected ? p.accent : p.textSecondary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    color: selected ? p.accent : p.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RailStatus extends StatelessWidget {
  const _RailStatus({
    required this.status,
    required this.foreground,
    this.version,
  });
  final EngineStatus status;
  final bool foreground;
  final String? version;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = switch (status) {
      EngineStatus.connected => p.success,
      EngineStatus.connecting || EngineStatus.disconnecting => p.warning,
      EngineStatus.error => p.danger,
      EngineStatus.disconnected => p.muted,
    };
    return Column(
      children: [
        AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          version ?? '1.0.0',
          style: TextStyle(
            fontSize: 10,
            color: p.muted,
            fontFamily: RoutaTheme.monoFont,
          ),
        ),
      ],
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.index, required this.onSelect});
  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isZh = context.isZh;
    return ColoredBox(
      color: p.surface,
      child: SafeArea(
        top: false,
        child: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: onSelect,
          destinations: [
            for (final item in _navItems)
              NavigationDestination(
                icon: Icon(item.icon, color: p.textSecondary),
                selectedIcon: Icon(item.activeIcon, color: p.accent),
                label: item.label(isZh),
                tooltip: item.label(isZh),
              ),
          ],
        ),
      ),
    );
  }
}
