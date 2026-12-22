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

class _DashboardPageState extends ConsumerState<DashboardPage> with WidgetsBindingObserver {
  Timer? _ticker;
  String? _clipCandidate;
  String? _clipDismissed;
  bool _clipImporting = false;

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
    if (oldWidget.active != widget.active) _syncTicker();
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
      if (candidate != _clipCandidate) setState(() => _clipCandidate = candidate);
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
    final shouldTick = widget.active && s.appInForeground && s.engineStatus == EngineStatus.connected;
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
    final telemetry = widget.active ? ref.watch(telemetryProvider) : ref.read(telemetryProvider);
    final controller = ref.read(appControllerProvider.notifier);
    final p = context.palette;
    final isZh = context.isZh;
    final connected = state.engineStatus == EngineStatus.connected;
    final duration = connected && state.connectedAt != null
        ? DateTime.now().difference(state.connectedAt!)
        : null;

    final wide = MediaQuery.sizeOf(context).width >= 960;
    final hPad = wide ? 28.0 : 16.0;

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

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(hPad, wide ? 14 : 6, hPad, 28),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1120),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              RoutaPageBar(
                leading: wide ? null : const RoutaLogo(size: 26),
                title: wide ? (isZh ? '首页' : 'Home') : 'Routa',
              ),
              const SizedBox(height: 6),
              if (_clipCandidate != null) ...[
                _ClipboardBanner(
                  busy: _clipImporting,
                  isZh: isZh,
                  onImport: _importClipboard,
                  onDismiss: _dismissClipboard,
                ),
                const SizedBox(height: 8),
              ],
              if (state.corePath == null) ...[
                _NoticeBanner(
                  color: p.warning,
                  icon: Icons.memory_rounded,
                  title: isZh ? '未找到内核 routa-core.exe' : 'routa-core.exe not found',
                  actionLabel: isZh ? '重试' : 'Retry',
                  onAction: controller.redetectCore,
                ),
                const SizedBox(height: RoutaTheme.gap),
              ],
              if (state.engineStatus == EngineStatus.error && state.engineError != null) ...[
                _NoticeBanner(
                  color: p.danger,
                  icon: Icons.error_outline_rounded,
                  title: EngineService.humanizeError(state.engineError!, isZh: isZh),
                  actionLabel: isZh ? '重试' : 'Retry',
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
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 6,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          trafficPanel,
                        ],
                      ),
                    ),
                  ],
                )
              else ...[
                // One-screen four-section layout: Status -> Node -> Mode -> Traffic
                heroCard,
                const SizedBox(height: 11),
                nodeBar,
                const SizedBox(height: 11),
                modeBar,
                const SizedBox(height: 11),
                trafficPanel,
              ],
            ],
          ),
        ),
      ),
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
              isZh ? '检测到剪贴板订阅 / 节点' : 'Clipboard subscription detected',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: p.text),
            ),
          ),
          const SizedBox(width: 6),
          RoutaButton(
            label: isZh ? '导入' : 'Import',
            compact: true,
            busy: busy,
            onPressed: busy ? null : onImport,
          ),
          IconButton(
            tooltip: isZh ? '忽略' : 'Dismiss',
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
      color: Color.alphaBlend(color.withValues(alpha: p.isDark ? 0.12 : 0.06), p.surface),
      border: Border.all(color: color.withValues(alpha: 0.28)),
      borderRadius: BorderRadius.circular(RoutaTheme.radiusMd),
      child: Row(
        children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: p.text),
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
            child: Text(actionLabel, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5)),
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
    final isZh = context.isZh;
    final status = state.engineStatus;
    final active = status == EngineStatus.connected;
    final busy = status == EngineStatus.connecting || status == EngineStatus.disconnecting;

    final statusText = switch (status) {
      EngineStatus.connected => isZh ? '已连接' : 'Connected',
      EngineStatus.connecting => isZh ? '连接中' : 'Connecting',
      EngineStatus.disconnecting => isZh ? '断开中' : 'Stopping',
      EngineStatus.error => isZh ? '连接异常' : 'Error',
      EngineStatus.disconnected => isZh ? '未连接' : 'Disconnected',
    };
    final statusColor = switch (status) {
      EngineStatus.connected => p.success,
      EngineStatus.connecting || EngineStatus.disconnecting => p.warning,
      EngineStatus.error => p.danger,
      EngineStatus.disconnected => p.muted,
    };

    final exit = state.exitIp;
    final exitLine = exit == null ? null : _formatExitLine(exit);

    final ringSize = compact ? 116.0 : 136.0;
    final buttonSize = compact ? 84.0 : 98.0;

    return RoutaCard(
      padding: EdgeInsets.fromLTRB(16, 13, 16, compact ? 16 : 22),
      gradient: active
          ? LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Color.alphaBlend(p.accent.withValues(alpha: p.isDark ? 0.13 : 0.06), p.surface),
                p.surface,
              ],
            )
          : null,
      border: Border.all(color: active ? p.accent.withValues(alpha: 0.30) : p.border),
      child: Column(
        children: [
          // Single concise status row
          Row(
            children: [
              Container(
                width: 7.5,
                height: 7.5,
                decoration: BoxDecoration(
                  color: statusColor,
                  shape: BoxShape.circle,
                  boxShadow: active ? [BoxShadow(color: statusColor.withValues(alpha: 0.5), blurRadius: 6)] : null,
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  statusText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: statusColor),
                ),
              ),
              if (active && state.enabledNodes.length > 1)
                InkWell(
                  borderRadius: BorderRadius.circular(RoutaTheme.radiusXs),
                  onTap: state.switching ? null : controller.smartSwitch,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (state.switching)
                          SizedBox(width: 12, height: 12, child: CircularProgressIndicator(strokeWidth: 1.8, color: p.accent))
                        else
                          Icon(Icons.swap_horiz_rounded, size: 15, color: p.accent),
                        const SizedBox(width: 4),
                        Text(
                          isZh ? '换线' : 'Switch',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: p.accent),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          SizedBox(height: compact ? 10 : 18),
          // Restrained precision power control (no neon ripples, low power)
          Semantics(
            button: true,
            label: active ? (isZh ? '断开连接' : 'Disconnect') : (isZh ? '连接' : 'Connect'),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: busy
                  ? null
                  : () {
                      hapticImpact();
                      controller.toggleConnection();
                    },
              child: Container(
                width: ringSize,
                height: ringSize,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: active ? p.accent.withValues(alpha: 0.24) : p.border,
                    width: 1.2,
                  ),
                ),
                child: Container(
                  width: ringSize - 16,
                  height: ringSize - 16,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: active ? p.accent.withValues(alpha: 0.48) : p.borderStrong,
                      width: 1.2,
                    ),
                  ),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeOut,
                    width: buttonSize,
                    height: buttonSize,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: active ? p.accent : p.surfaceAlt,
                      boxShadow: active
                          ? [
                              BoxShadow(
                                color: p.accent.withValues(alpha: p.isDark ? 0.34 : 0.24),
                                blurRadius: 18,
                                offset: const Offset(0, 6),
                              ),
                            ]
                          : null,
                    ),
                    child: Center(
                      child: busy
                          ? SizedBox(
                              width: 26,
                              height: 26,
                              child: CircularProgressIndicator(
                                strokeWidth: 2.5,
                                color: active ? p.accentContrast : p.accent,
                              ),
                            )
                          : Icon(
                              Icons.power_settings_new_rounded,
                              size: compact ? 34 : 40,
                              color: active
                                  ? p.accentContrast
                                  : (status == EngineStatus.error ? p.danger : p.textSecondary),
                            ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          SizedBox(height: compact ? 12 : 16),
          // Tabular duration or quiet action cue (never repeats status label)
          Text(
            active && duration != null
                ? formatDuration(duration!)
                : (busy
                    ? (status == EngineStatus.connecting
                        ? (isZh ? '建立连接…' : 'Starting…')
                        : (isZh ? '正在停止…' : 'Stopping…'))
                    : (isZh ? '点击连接' : 'Tap to connect')),
            style: TextStyle(
              fontSize: active ? (compact ? 25 : 29) : 14.5,
              fontWeight: active ? FontWeight.w700 : FontWeight.w600,
              fontFamily: active ? RoutaTheme.monoFont : null,
              fontFeatures: active ? RoutaTheme.tabular : null,
              letterSpacing: active ? 0.8 : 0.1,
              color: active ? p.text : p.muted,
              height: 1.15,
            ),
          ),
          if (active) ...[
            const SizedBox(height: 8),
            InkWell(
              borderRadius: BorderRadius.circular(RoutaTheme.radiusSm),
              onTap: state.checkingExitIp ? null : () => controller.detectExitIp(),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (state.checkingExitIp)
                      SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(strokeWidth: 1.6, color: p.muted),
                      )
                    else
                      Flexible(
                        child: Text(
                          exitLine ?? (isZh ? '获取出口信息' : 'Detect exit IP'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: p.muted,
                            fontFeatures: RoutaTheme.tabular,
                          ),
                        ),
                      ),
                    if (!state.checkingExitIp) ...[
                      const SizedBox(width: 4),
                      Icon(Icons.refresh_rounded, size: 13, color: p.muted),
                    ],
                  ],
                ),
              ),
            ),
          ] else if (!active && state.enabledNodes.isEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                RoutaButton(
                  label: isZh ? '导入订阅' : 'Import subscription',
                  icon: Icons.add_link_rounded,
                  compact: true,
                  onPressed: () => showAddSubscriptionSheet(context),
                ),
                RoutaButton(
                  label: isZh ? '示例数据' : 'Demo data',
                  variant: RoutaButtonVariant.ghost,
                  compact: true,
                  onPressed: controller.loadDemoData,
                ),
              ],
            ),
          ],
          if (state.engineWarning != null) ...[
            const SizedBox(height: 6),
            Text(
              state.engineWarning!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11.5, color: p.warning),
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
    final isZh = context.isZh;
    final connected = state.engineStatus == EngineStatus.connected;
    final node = state.activeNode;
    final latency = node == null ? null : state.latencies[node.tag];
    final tested = node != null && state.latencies.containsKey(node.tag);
    final lColor = latencyColor(context, latency);

    return RoutaCard(
      padding: const EdgeInsets.fromLTRB(14, 11, 8, 11),
      borderRadius: BorderRadius.circular(RoutaTheme.radiusMd),
      onTap: () => showQuickNodeSheet(context, onManageAll: onOpenProxies),
      child: Row(
        children: [
          Expanded(
            child: Row(
              children: [
                Flexible(
                  child: Text(
                    node?.name ?? (state.enabledNodes.isEmpty ? (isZh ? '未添加订阅' : 'No subscription') : (isZh ? '自动优选' : 'Auto select')),
                    style: TextStyle(fontSize: 14.5, fontWeight: FontWeight.w700, color: p.text),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (node != null) ...[
                  const SizedBox(width: 8),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 92),
                    child: Text(
                      node.displayBadge(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                        color: p.muted,
                        fontFamily: RoutaTheme.monoFont,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (tested)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
              decoration: BoxDecoration(
                color: lColor.withValues(alpha: p.isDark ? 0.16 : 0.10),
                borderRadius: BorderRadius.circular(RoutaTheme.radiusXs),
              ),
              child: Text(
                latency == null ? (isZh ? '超时' : 'TO') : '${latency}ms',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  fontFamily: RoutaTheme.monoFont,
                  fontFeatures: RoutaTheme.tabular,
                  color: lColor,
                ),
              ),
            ),
          if (connected && node != null)
            IconButton(
              tooltip: isZh ? '测速' : 'Ping',
              visualDensity: VisualDensity.compact,
              onPressed: () => controller.testNodeDelay(node.tag),
              icon: Icon(Icons.refresh_rounded, size: 18, color: p.muted),
            ),
          Icon(Icons.chevron_right_rounded, size: 19, color: p.muted),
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
    final isZh = context.isZh;
    final items = [
      (ProxyMode.rule, isZh ? '规则' : 'Rule', Icons.alt_route_rounded),
      (ProxyMode.global, isZh ? '全局' : 'Global', Icons.public_rounded),
      (ProxyMode.direct, isZh ? '直连' : 'Direct', Icons.link_off_rounded),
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
        padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 6, vertical: 8)),
        textStyle: WidgetStatePropertyAll(TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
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
    final isZh = context.isZh;
    final down = telemetry.traffic.isEmpty ? 0 : telemetry.traffic.last.down;
    final up = telemetry.traffic.isEmpty ? 0 : telemetry.traffic.last.up;
    const upColor = Color(0xFF4C8DFF);
    final activeNode = state.activeNode;
    final latency = activeNode == null ? null : state.latencies[activeNode.tag];

    return RoutaCard(
      padding: const EdgeInsets.fromLTRB(15, 14, 15, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: _SpeedStat(
                  icon: Icons.arrow_downward_rounded,
                  label: isZh ? '下载' : 'Download',
                  value: '${formatBytes(down)}/s',
                  color: p.accent,
                ),
              ),
              Container(width: 1, height: 38, color: p.border),
              const SizedBox(width: 14),
              Expanded(
                child: _SpeedStat(
                  icon: Icons.arrow_upward_rounded,
                  label: isZh ? '上传' : 'Upload',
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
                  label: isZh ? '延迟' : 'Ping',
                  value: latency == null ? '—' : '$latency ms',
                ),
              ),
              Expanded(
                child: _InlineMetric(
                  label: isZh ? '连接' : 'Conn',
                  value: '${telemetry.connections.length}',
                ),
              ),
              Expanded(
                child: _InlineMetric(
                  label: isZh ? '内核' : 'Core',
                  value: telemetry.coreMemoryBytes != null ? formatBytes(telemetry.coreMemoryBytes!) : '—',
                ),
              ),
              Expanded(
                child: _InlineMetric(
                  label: isZh ? '应用' : 'App',
                  value: telemetry.processRssBytes != null ? formatBytes(telemetry.processRssBytes!) : '—',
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
                style: TextStyle(fontSize: 11.5, color: p.muted, fontWeight: FontWeight.w500),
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
            fontSize: 19,
            fontWeight: FontWeight.w700,
            fontFeatures: RoutaTheme.tabular,
            letterSpacing: -0.4,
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

