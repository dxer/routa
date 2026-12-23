import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/l10n.dart';
import '../../app/state/app_controller.dart';
import '../../app/theme/routa_theme.dart';
import '../../app/widgets/add_subscription_sheet.dart';
import '../../app/widgets/import_helpers.dart';
import '../../app/widgets/quick_node_sheet.dart';
import '../../app/widgets/routa_widgets.dart';
import '../../core/engine/engine_service.dart';
import '../../core/models/app_settings.dart';
import '../activity/activity_page.dart';
import 'widgets/sparkline.dart';

class DashboardPage extends ConsumerStatefulWidget {
  const DashboardPage({
    super.key,
    required this.onOpenProxies,
    this.active = true,
  });

  final VoidCallback onOpenProxies;
  final bool active;

  @override
  ConsumerState<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends ConsumerState<DashboardPage>
    with WidgetsBindingObserver {
  Timer? _ticker;
  String? _clipCandidate;
  String? _clipDismissed;
  bool _clipImporting = false;
  int _homeTab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkClipboard();
      _syncTicker();
    });
  }

  @override
  void didUpdateWidget(covariant DashboardPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) {
      _syncTicker();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkClipboard();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _checkClipboard() async {
    if (!mounted) return;
    try {
      final data = await Clipboard.getData(Clipboard.kTextPlain);
      if (!mounted) return;
      final candidate = detectImportCandidate(data?.text);
      if (candidate == null || candidate == _clipDismissed) {
        if (_clipCandidate != null) setState(() => _clipCandidate = null);
        return;
      }
      if (candidate != _clipCandidate) {
        setState(() => _clipCandidate = candidate);
      }
    } catch (_) {
      // Clipboard access is unavailable on some platforms/background states.
    }
  }

  Future<void> _importClipboard() async {
    final candidate = _clipCandidate;
    if (candidate == null || _clipImporting) return;
    setState(() => _clipImporting = true);
    final controller = ref.read(appControllerProvider.notifier);
    if (isSubscriptionText(candidate)) {
      await controller.addSubscriptionFromUrl(candidate);
    } else {
      await controller.importPayload(candidate);
    }
    if (!mounted) return;
    setState(() {
      _clipImporting = false;
      _clipDismissed = candidate;
      _clipCandidate = null;
    });
  }

  void _dismissClipboard() {
    setState(() {
      _clipDismissed = _clipCandidate;
      _clipCandidate = null;
    });
  }

  void _syncTicker() {
    if (!mounted) return;
    final s = ref.read(appControllerProvider);
    final shouldTick =
        widget.active &&
        _homeTab == 0 &&
        s.appInForeground &&
        s.engineStatus == EngineStatus.connected;
    if (shouldTick && _ticker == null) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    } else if (!shouldTick) {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<EngineStatus>(
      appControllerProvider.select((s) => s.engineStatus),
      (previous, next) => _syncTicker(),
    );
    ref.listen<bool>(
      appControllerProvider.select((s) => s.appInForeground),
      (previous, next) => _syncTicker(),
    );

    final state = ref.watch(appControllerProvider);
    final telemetry = widget.active
        ? ref.watch(telemetryProvider)
        : ref.read(telemetryProvider);
    final controller = ref.read(appControllerProvider.notifier);
    final p = context.palette;
    final isZh = context.isZh;
    final connected = state.engineStatus == EngineStatus.connected;
    final duration = connected && state.connectedAt != null
        ? DateTime.now().difference(state.connectedAt!)
        : null;

    final wide = MediaQuery.sizeOf(context).width >= 960;
    final hPad = wide ? 32.0 : 16.0;

    final heroCard = _HeroStatusCard(
      state: state,
      controller: controller,
      duration: duration,
      compact: !wide,
    );
    final nodeBar = _NodeBarCard(
      state: state,
      controller: controller,
      onOpenProxies: widget.onOpenProxies,
    );
    final modeBar = _ModeBar(
      mode: state.settings.proxyMode,
      onChanged: controller.setProxyMode,
    );
    final trafficPanel = _TrafficPanel(state: state, telemetry: telemetry);

    final overview = SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(hPad, 4, hPad, 32),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_clipCandidate != null) ...[
                _ClipboardBanner(
                  busy: _clipImporting,
                  isZh: isZh,
                  onImport: _importClipboard,
                  onDismiss: _dismissClipboard,
                ),
                const SizedBox(height: 12),
              ],
              if (state.corePath == null) ...[
                _NoticeBanner(
                  color: p.warning,
                  icon: Icons.memory_rounded,
                  title: tr('未找到内核 routa-core.exe', 'routa-core.exe not found'),
                  actionLabel: tr('重试', 'Retry'),
                  onAction: controller.redetectCore,
                ),
                const SizedBox(height: RoutaTheme.gap),
              ],
              if (state.engineStatus == EngineStatus.error &&
                  state.engineError != null) ...[
                _NoticeBanner(
                  color: p.danger,
                  icon: Icons.error_outline_rounded,
                  title: EngineService.humanizeError(
                    state.engineError!,
                    isZh: isZh,
                  ),
                  actionLabel: tr('重试', 'Retry'),
                  onAction: controller.connect,
                ),
                const SizedBox(height: RoutaTheme.gap),
              ],
              if (wide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      flex: 5,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          heroCard,
                          const SizedBox(height: RoutaTheme.gap),
                          nodeBar,
                          const SizedBox(height: RoutaTheme.gap),
                          modeBar,
                        ],
                      ),
                    ),
                    const SizedBox(width: 20),
                    Expanded(
                      flex: 6,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [trafficPanel],
                      ),
                    ),
                  ],
                )
              else ...[
                heroCard,
                const SizedBox(height: RoutaTheme.gap),
                nodeBar,
                const SizedBox(height: RoutaTheme.gap),
                modeBar,
                const SizedBox(height: RoutaTheme.gap),
                trafficPanel,
              ],
            ],
          ),
        ),
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(hPad, wide ? 14 : 8, hPad, 0),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  RoutaPageBar(
                    leading: wide ? null : const RoutaLogo(size: 30),
                    title: wide ? tr('首页', 'Home') : 'Routa',
                  ),
                  const SizedBox(height: 8),
                  _HomeSegmentedTabs(
                    index: _homeTab,
                    onChanged: (i) {
                      if (i == _homeTab) return;
                      hapticSelect();
                      setState(() => _homeTab = i);
                      _syncTicker();
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 12),
        Expanded(
          child: IndexedStack(
            index: _homeTab,
            children: [
              TickerMode(enabled: _homeTab == 0, child: overview),
              TickerMode(
                enabled: widget.active && _homeTab == 1,
                child: ActivityPage(
                  active: widget.active && _homeTab == 1,
                  embedded: true,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HomeSegmentedTabs extends StatelessWidget {
  const _HomeSegmentedTabs({required this.index, required this.onChanged});

  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<int>(
      segments: [
        ButtonSegment<int>(
          value: 0,
          icon: const Icon(Icons.dashboard_outlined, size: 18),
          label: Text(
            tr('概览', 'Overview'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        ButtonSegment<int>(
          value: 1,
          icon: const Icon(Icons.monitor_heart_outlined, size: 18),
          label: Text(
            tr('监控', 'Monitor'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
      selected: {index},
      showSelectedIcon: false,
      expandedInsets: EdgeInsets.zero,
      onSelectionChanged: (selection) {
        if (selection.isNotEmpty) onChanged(selection.first);
      },
    );
  }
}

class _ClipboardBanner extends StatelessWidget {
  const _ClipboardBanner({
    required this.busy,
    required this.isZh,
    required this.onImport,
    required this.onDismiss,
  });

  final bool busy;
  final bool isZh;
  final VoidCallback onImport;
  final VoidCallback onDismiss;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return RoutaCard(
      padding: const EdgeInsets.fromLTRB(12, 7, 4, 7),
      borderRadius: BorderRadius.circular(RoutaTheme.radiusMd),
      color: p.accentSoft,
      border: Border.all(color: p.accent.withValues(alpha: 0.28)),
      child: Row(
        children: [
          Icon(Icons.content_paste_go_rounded, size: 17, color: p.accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              tr('检测到剪贴板订阅 / 节点', 'Clipboard subscription detected'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: p.text,
              ),
            ),
          ),
          const SizedBox(width: 6),
          RoutaButton(
            label: tr('导入', 'Import'),
            compact: true,
            busy: busy,
            onPressed: busy ? null : onImport,
          ),
          IconButton(
            tooltip: tr('忽略', 'Dismiss'),
            visualDensity: VisualDensity.compact,
            onPressed: busy ? null : onDismiss,
            icon: Icon(Icons.close_rounded, size: 17, color: p.muted),
          ),
        ],
      ),
    );
  }
}

class _NoticeBanner extends StatelessWidget {
  const _NoticeBanner({
    required this.color,
    required this.icon,
    required this.title,
    required this.actionLabel,
    required this.onAction,
  });

  final Color color;
  final IconData icon;
  final String title;
  final String actionLabel;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return RoutaCard(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
      color: Color.alphaBlend(
        color.withValues(alpha: p.isDark ? 0.12 : 0.06),
        p.surface,
      ),
      border: Border.all(color: color.withValues(alpha: 0.28)),
      borderRadius: BorderRadius.circular(RoutaTheme.radiusMd),
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: p.text,
              ),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: onAction,
            style: TextButton.styleFrom(
              foregroundColor: color,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              actionLabel,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Section 1: Restrained precision status hub (single status source of truth)
// -----------------------------------------------------------------------------

class _HeroStatusCard extends StatelessWidget {
  const _HeroStatusCard({
    required this.state,
    required this.controller,
    required this.duration,
    required this.compact,
  });

  final AppState state;
  final AppController controller;
  final Duration? duration;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final status = state.engineStatus;
    final active = status == EngineStatus.connected;
    final busy =
        status == EngineStatus.connecting ||
        status == EngineStatus.disconnecting;

    final statusText = switch (status) {
      EngineStatus.connected => tr('已连接', 'Connected'),
      EngineStatus.connecting => tr('连接中', 'Connecting'),
      EngineStatus.disconnecting => tr('断开中', 'Stopping'),
      EngineStatus.error => tr('连接异常', 'Error'),
      EngineStatus.disconnected => tr('未连接', 'Disconnected'),
    };
    final statusColor = switch (status) {
      EngineStatus.connected => p.success,
      EngineStatus.connecting || EngineStatus.disconnecting => p.warning,
      EngineStatus.error => p.danger,
      EngineStatus.disconnected => p.muted,
    };

    final exit = state.exitIp;
    final exitLine = exit == null ? null : _formatExitLine(exit);

    return RoutaCard(
      padding: const EdgeInsets.all(24),
      color: active
          ? Color.alphaBlend(
              p.accent.withValues(alpha: p.isDark ? 0.16 : 0.07),
              p.surface,
            )
          : p.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: statusColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  statusText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: statusColor,
                  ),
                ),
              ),
              if (active && state.enabledNodes.length > 1)
                TextButton.icon(
                  onPressed: state.switching ? null : controller.smartSwitch,
                  icon: state.switching
                      ? SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: p.accent,
                          ),
                        )
                      : Icon(Icons.swap_horiz_rounded, size: 18),
                  label: Text(tr('换更稳线路', 'Switch')),
                  style: TextButton.styleFrom(
                    foregroundColor: p.accent,
                    minimumSize: const Size(0, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                  ),
                ),
            ],
          ),
          SizedBox(height: compact ? 16 : 20),
          Semantics(
            button: true,
            label: active ? tr('断开连接', 'Disconnect') : tr('连接', 'Connect'),
            child: SizedBox(
              height: 64,
              child: FilledButton.icon(
                onPressed: busy
                    ? null
                    : () {
                        hapticImpact();
                        controller.toggleConnection();
                      },
                icon: busy
                    ? SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: p.accentContrast,
                        ),
                      )
                    : Icon(Icons.power_settings_new_rounded, size: 26),
                label: Text(
                  active
                      ? tr('断开连接', 'Disconnect')
                      : (busy
                            ? (status == EngineStatus.connecting
                                  ? tr('连接中…', 'Connecting…')
                                  : tr('断开中…', 'Stopping…'))
                            : tr('连接', 'Connect')),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                style: FilledButton.styleFrom(
                  backgroundColor: p.accent,
                  foregroundColor: p.accentContrast,
                  minimumSize: const Size.fromHeight(64),
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(
                    fontSize: 16.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
          SizedBox(height: compact ? 14 : 18),
          if (active) ...[
            Text(
              duration == null ? '--:--' : formatDuration(duration!),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: compact ? 26 : 30,
                fontWeight: FontWeight.w700,
                fontFamily: RoutaTheme.monoFont,
                fontFeatures: RoutaTheme.tabular,
                color: p.text,
                letterSpacing: 0.6,
              ),
            ),
            const SizedBox(height: 8),
            Center(
              child: InkWell(
                borderRadius: BorderRadius.circular(999),
                onTap: state.checkingExitIp
                    ? null
                    : () => controller.detectExitIp(),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (state.checkingExitIp)
                        SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 1.8,
                            color: p.muted,
                          ),
                        )
                      else
                        Flexible(
                          child: Text(
                            exitLine ?? tr('获取出口信息', 'Detect exit IP'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              color: p.textSecondary,
                              fontFeatures: RoutaTheme.tabular,
                            ),
                          ),
                        ),
                      if (!state.checkingExitIp) ...[
                        const SizedBox(width: 4),
                        Icon(
                          Icons.refresh_rounded,
                          size: 15,
                          color: p.textSecondary,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ] else ...[
            if (busy)
              Text(
                status == EngineStatus.connecting
                    ? tr('正在建立连接…', 'Starting connection…')
                    : tr('正在停止连接…', 'Stopping connection…'),
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 13, color: p.textSecondary),
              )
            else if (state.enabledNodes.isEmpty)
              Wrap(
                spacing: 10,
                runSpacing: 10,
                alignment: WrapAlignment.center,
                children: [
                  RoutaButton(
                    label: tr('导入订阅', 'Import subscription'),
                    icon: Icons.add_link_rounded,
                    onPressed: () => showAddSubscriptionSheet(context),
                  ),
                  RoutaButton(
                    label: tr('示例数据', 'Demo data'),
                    variant: RoutaButtonVariant.ghost,
                    onPressed: controller.loadDemoData,
                  ),
                ],
              )
            else
              Text(
                tr(
                  '连接后将自动应用当前节点与分流规则',
                  'Your node and routing rules are applied on connect',
                ),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13,
                  color: p.textSecondary,
                  height: 1.4,
                ),
              ),
          ],
          if (state.engineWarning != null) ...[
            const SizedBox(height: 10),
            Text(
              state.engineWarning!,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: p.warning),
            ),
          ],
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Section 2: Standalone active node strip (tap to browse, icon to ping)
// -----------------------------------------------------------------------------

class _NodeBarCard extends StatelessWidget {
  const _NodeBarCard({
    required this.state,
    required this.controller,
    required this.onOpenProxies,
  });

  final AppState state;
  final AppController controller;
  final VoidCallback onOpenProxies;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final connected = state.engineStatus == EngineStatus.connected;
    final node = state.activeNode;
    final latency = node == null ? null : state.latencies[node.tag];
    final tested = node != null && state.latencies.containsKey(node.tag);
    final lColor = latencyColor(context, latency);

    return RoutaCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 14),
      onTap: () => showQuickNodeSheet(context, onManageAll: onOpenProxies),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: p.accentSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.hub_rounded, size: 22, color: p.accent),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  tr('当前节点', 'Current node'),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: p.textSecondary,
                  ),
                ),
                const SizedBox(height: 2),
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        node?.name ??
                            (state.enabledNodes.isEmpty
                                ? (tr('未添加订阅', 'No subscription'))
                                : (tr('自动优选', 'Auto select'))),
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                          color: p.text,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (node != null) ...[
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          node.displayBadge(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: p.textSecondary,
                            fontFamily: RoutaTheme.monoFont,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),
          if (tested)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: lColor.withValues(alpha: p.isDark ? 0.18 : 0.11),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                latency == null ? (tr('超时', 'TO')) : '${latency}ms',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  fontFamily: RoutaTheme.monoFont,
                  fontFeatures: RoutaTheme.tabular,
                  color: lColor,
                ),
              ),
            ),
          if (connected && node != null)
            IconButton(
              tooltip: tr('测速', 'Ping'),
              onPressed: () => controller.testNodeDelay(node.tag),
              icon: Icon(
                Icons.refresh_rounded,
                size: 20,
                color: p.textSecondary,
              ),
            ),
          Icon(Icons.chevron_right_rounded, size: 22, color: p.textSecondary),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Section 3: Standalone 3-way proxy mode bar
// -----------------------------------------------------------------------------

class _ModeBar extends StatelessWidget {
  const _ModeBar({required this.mode, required this.onChanged});
  final ProxyMode mode;
  final ValueChanged<ProxyMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final items = [
      (ProxyMode.rule, tr('规则', 'Rule'), Icons.alt_route_rounded),
      (ProxyMode.global, tr('全局', 'Global'), Icons.public_rounded),
      (ProxyMode.direct, tr('直连', 'Direct'), Icons.link_off_rounded),
    ];
    return SegmentedButton<ProxyMode>(
      segments: [
        for (final item in items)
          ButtonSegment<ProxyMode>(
            value: item.$1,
            icon: Icon(item.$3, size: 15),
            label: Text(item.$2, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
      ],
      selected: {mode},
      showSelectedIcon: false,
      expandedInsets: EdgeInsets.zero,
      onSelectionChanged: (selection) {
        if (selection.isEmpty) return;
        final next = selection.first;
        if (next == mode) return;
        hapticSelect();
        onChanged(next);
      },
      style: const ButtonStyle(
        padding: WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 6, vertical: 8),
        ),
        textStyle: WidgetStatePropertyAll(
          TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Section 4: Clean traffic panel (speeds + 3 key metrics + 1 sparkline)
// -----------------------------------------------------------------------------

class _TrafficPanel extends StatelessWidget {
  const _TrafficPanel({required this.state, required this.telemetry});
  final AppState state;
  final TelemetryState telemetry;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final down = telemetry.traffic.isEmpty ? 0 : telemetry.traffic.last.down;
    final up = telemetry.traffic.isEmpty ? 0 : telemetry.traffic.last.up;
    const upColor = Color(0xFF4285F4);
    final activeNode = state.activeNode;
    final latency = activeNode == null ? null : state.latencies[activeNode.tag];

    return RoutaCard(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            tr('实时流量', 'Live traffic'),
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: p.text,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _SpeedStat(
                  icon: Icons.arrow_downward_rounded,
                  label: tr('下载', 'Download'),
                  value: '${formatBytes(down)}/s',
                  color: p.accent,
                ),
              ),
              Container(width: 1, height: 38, color: p.border),
              const SizedBox(width: 14),
              Expanded(
                child: _SpeedStat(
                  icon: Icons.arrow_upward_rounded,
                  label: tr('上传', 'Upload'),
                  value: '${formatBytes(up)}/s',
                  color: upColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Divider(height: 1, color: p.border.withValues(alpha: 0.75)),
          const SizedBox(height: 9),
          Row(
            children: [
              Expanded(
                child: _InlineMetric(
                  label: tr('延迟', 'Ping'),
                  value: latency == null ? '—' : '$latency ms',
                ),
              ),
              Expanded(
                child: _InlineMetric(
                  label: tr('连接', 'Conn'),
                  value: '${telemetry.connections.length}',
                ),
              ),
              Expanded(
                child: _InlineMetric(
                  label: tr('内核', 'Core'),
                  value: telemetry.coreMemoryBytes != null
                      ? formatBytes(telemetry.coreMemoryBytes!)
                      : '—',
                ),
              ),
              Expanded(
                child: _InlineMetric(
                  label: tr('应用', 'App'),
                  value: telemetry.processRssBytes != null
                      ? formatBytes(telemetry.processRssBytes!)
                      : '—',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          TrafficSparkline(
            points: telemetry.traffic,
            downColor: p.accent,
            upColor: upColor,
            gridColor: p.border,
            height: 76,
          ),
        ],
      ),
    );
  }
}

class _SpeedStat extends StatelessWidget {
  const _SpeedStat({
    required this.icon,
    required this.label,
    required this.value,
    required this.color,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  color: p.muted,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.w600,
            fontFeatures: RoutaTheme.tabular,
            letterSpacing: -0.3,
            color: p.text,
          ),
        ),
      ],
    );
  }
}

class _InlineMetric extends StatelessWidget {
  const _InlineMetric({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 11, color: p.muted),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            fontFamily: RoutaTheme.monoFont,
            fontFeatures: RoutaTheme.tabular,
            color: p.textSecondary,
          ),
        ),
      ],
    );
  }
}

String _maskExitIp(String ip) {
  final v4 = ip.trim().split('.');
  if (v4.length == 4) return '${v4[0]}.**.**.${v4[3]}';
  if (ip.contains(':')) {
    final parts = ip.split(':').where((e) => e.isNotEmpty).toList();
    if (parts.length >= 4) {
      return '${parts[0]}:${parts[1]}:**:**:${parts[parts.length - 2]}:${parts.last}';
    }
  }
  return ip;
}

String _flagEmoji(String? code) {
  final cc = (code ?? '').trim().toUpperCase();
  if (!RegExp(r'^[A-Z]{2}$').hasMatch(cc)) return '🌐';
  return String.fromCharCodes(cc.codeUnits.map((c) => 0x1F1E6 + (c - 65)));
}

String _formatExitLine(Map<String, dynamic> exit) {
  final flag = _flagEmoji(exit['countryCode']?.toString());
  final country = exit['country']?.toString() ?? '';
  final city = exit['city']?.toString() ?? '';
  final place = [country, city].where((e) => e.isNotEmpty).join(' · ');
  final ip = _maskExitIp(exit['query']?.toString() ?? '');
  final out = <String>[place.isEmpty ? flag : '$flag $place'];
  if (ip.isNotEmpty) out.add(ip);
  return out.join(' · ');
}

// -----------------------------------------------------------------------------
// Below-the-fold cards (subscriptions, scenes, exit diagnostics)
// -----------------------------------------------------------------------------
