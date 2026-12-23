import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/engine/android_vpn_channel.dart';
import '../../core/engine/engine_service.dart';
import '../../core/import/deep_link.dart';
import '../../core/update/update_controller.dart';
import '../../features/activity/activity_page.dart';
import '../../features/dashboard/dashboard_page.dart';
import '../../features/proxies/proxies_page.dart';
import '../../features/routing/routing_page.dart';
import '../../features/settings/settings_page.dart';
import '../l10n.dart';
import '../state/app_controller.dart';
import '../theme/routa_theme.dart';
import '../widgets/import_helpers.dart';
import '../widgets/routa_widgets.dart';
import '../widgets/update_dialog.dart';

class _NavItem {
  const _NavItem(this.icon, this.activeIcon, this.zh, this.en);
  final IconData icon;
  final IconData activeIcon;
  final String zh;
  final String en;
  String label(bool isZh) => trForBool(isZh, zh, en);
}

const _navItems = <_NavItem>[
  _NavItem(
    Icons.space_dashboard_outlined,
    Icons.space_dashboard_rounded,
    '首页',
    'Home',
  ),
  _NavItem(Icons.hub_outlined, Icons.hub_rounded, '节点', 'Proxies'),
  _NavItem(Icons.alt_route_outlined, Icons.alt_route_rounded, '分流', 'Routing'),
  _NavItem(
    Icons.monitor_heart_outlined,
    Icons.monitor_heart_rounded,
    '监控',
    'Activity',
  ),
  _NavItem(Icons.settings_outlined, Icons.settings_rounded, '设置', 'Settings'),
];

class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key});

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  int _index = 0;
  StreamSubscription<String>? _deepLinkSub;
  StreamSubscription<String>? _actionSub;
  Timer? _updateTimer;

  @override
  void initState() {
    super.initState();
    _deepLinkSub = AndroidVpnChannel.deepLinkEvents().listen(_onDeepLink);
    _actionSub = AndroidVpnChannel.actionEvents().listen(_onAction);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(updateControllerProvider.notifier).initialize());
    });
    _updateTimer = Timer.periodic(const Duration(hours: 6), (_) {
      if (!mounted) return;
      if (!ref.read(appControllerProvider).appInForeground) return;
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
    if (action != 'cycleMode') return;
    hapticSelect();
    ref.read(appControllerProvider.notifier).cycleProxyMode();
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
    setState(() => _index = index);
  }

  @override
  Widget build(BuildContext context) {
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
                      ? Colors.white
                      : (p.isDark ? p.accent : Colors.white),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    message,
                    style: TextStyle(
                      fontSize: 13,
                      color: s.noticeError
                          ? Colors.white
                          : (p.isDark ? p.text : Colors.white),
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

    final pages = <Widget>[
      DashboardPage(active: _index == 0, onOpenProxies: () => _goTo(1)),
      const ProxiesPage(),
      const RoutingPage(),
      ActivityPage(active: _index == 3),
      const SettingsPage(),
    ];

    final p = context.palette;
    final overlayStyle = SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: p.isDark ? Brightness.light : Brightness.dark,
      statusBarBrightness: p.isDark ? Brightness.dark : Brightness.light,
      systemStatusBarContrastEnforced: false,
      systemNavigationBarColor: p.surface,
      systemNavigationBarIconBrightness: p.isDark
          ? Brightness.light
          : Brightness.dark,
      systemNavigationBarContrastEnforced: false,
    );

    final wide = MediaQuery.sizeOf(context).width >= 960;
    final content = SafeArea(
      top: true,
      bottom: wide,
      child: IndexedStack(
        index: _index,
        children: [
          for (var i = 0; i < pages.length; i++)
            TickerMode(enabled: i == _index && foreground, child: pages[i]),
        ],
      ),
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
                  ),
                  Expanded(child: content),
                ],
              )
            : content,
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
  });
  final int index;
  final ValueChanged<int> onSelect;
  final EngineStatus status;
  final bool foreground;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isZh = context.isZh;
    return Container(
      width: 84,
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(right: BorderSide(color: p.border)),
      ),
      child: SafeArea(
        right: false,
        child: Column(
          children: [
            const SizedBox(height: 18),
            const RoutaLogo(size: 36),
            const SizedBox(height: 22),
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
            _RailStatus(status: status, foreground: foreground),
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
                  duration: const Duration(milliseconds: 160),
                  curve: Curves.easeOut,
                  width: 48,
                  height: 32,
                  decoration: BoxDecoration(
                    color: selected ? p.accentSoft : Colors.transparent,
                    borderRadius: BorderRadius.circular(RoutaTheme.radiusSm),
                  ),
                  child: Icon(
                    selected ? item.activeIcon : item.icon,
                    size: 20,
                    color: selected ? p.accent : p.muted,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: selected ? p.text : p.muted,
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
  const _RailStatus({required this.status, required this.foreground});
  final EngineStatus status;
  final bool foreground;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final active = status == EngineStatus.connected && foreground;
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
            boxShadow: active
                ? [
                    BoxShadow(
                      color: color.withValues(alpha: 0.5),
                      blurRadius: 7,
                      spreadRadius: 1,
                    ),
                  ]
                : null,
          ),
        ),
        const SizedBox(height: 5),
        Text(
          '1.0',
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
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(top: BorderSide(color: p.border)),
      ),
      child: SafeArea(
        top: false,
        child: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: onSelect,
          destinations: [
            for (final item in _navItems)
              NavigationDestination(
                icon: Icon(item.icon, color: p.muted),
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
