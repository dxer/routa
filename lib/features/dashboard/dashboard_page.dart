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
  String? _clipCandidate;
  String? _clipDismissed;
  bool _clipImporting = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkClipboard();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _checkClipboard();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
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

  Future<void> _openActivity() async {
    await Navigator.of(context)
        .push<void>(MaterialPageRoute(builder: (_) => const ActivityPage()));
    if (!mounted) return;
    final controller = ref.read(appControllerProvider.notifier);
    if (ref.read(appControllerProvider).logLevel != 'warn') {
      controller.setLogLevel('warn');
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasCorePath = ref.watch(
      appControllerProvider.select((s) => s.corePath != null),
    );
    final engineError = ref.watch(
      appControllerProvider.select(
        (s) => s.engineStatus == EngineStatus.error ? s.engineError : null,
      ),
    );
    final controller = ref.read(appControllerProvider.notifier);
    final p = context.palette;
    final isZh = context.isZh;
    final wide = MediaQuery.sizeOf(context).width >= 960;
    final hPad = wide ? 32.0 : 16.0;

    final heroCard = _HeroStatusCard(
      pageActive: widget.active,
      compact: !wide,
    );
    final nodeBar = _NodeBarCard(
      onOpenProxies: widget.onOpenProxies,
    );
    const modeBar = _ModeBar();
    final trafficPanel = _TrafficPanel(
      active: widget.active,
      onOpenActivity: _openActivity,
    );

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(hPad, 8, hPad, 32),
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
              if (!hasCorePath) ...[
                _NoticeBanner(
                  color: p.warning,
                  icon: Icons.memory_rounded,
                  title: tr('未找到内核 routa-core.exe', 'routa-core.exe not found'),
                  actionLabel: tr('重试', 'Retry'),
                  onAction: controller.redetectCore,
                ),
                const SizedBox(height: RoutaTheme.gap),
              ],
              if (engineError != null) ...[
                _NoticeBanner(
                  color: p.danger,
                  icon: Icons.error_outline_rounded,
                  title: EngineService.humanizeError(
                    engineError,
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

class _ConnectionDuration extends StatefulWidget {
  const _ConnectionDuration({
    required this.connectedAt,
    required this.running,
    required this.compact,
  });

  final DateTime? connectedAt;
  final bool running;
  final bool compact;

  @override
  State<_ConnectionDuration> createState() => _ConnectionDurationState();
}

class _ConnectionDurationState extends State<_ConnectionDuration> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _syncTimer();
  }

  @override
  void didUpdateWidget(covariant _ConnectionDuration oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.running != widget.running ||
        oldWidget.connectedAt != widget.connectedAt) {
      _syncTimer();
    }
  }

  void _syncTimer() {
    final shouldTick = widget.running && widget.connectedAt != null;
    if (shouldTick && _timer == null) {
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) setState(() {});
      });
    } else if (!shouldTick) {
      _timer?.cancel();
      _timer = null;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final connectedAt = widget.connectedAt;
    final duration = connectedAt == null
        ? null
        : DateTime.now().difference(connectedAt);
    return Text(
      duration == null ? '--:--' : formatDuration(duration),
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: widget.compact ? 35 : 39,
        fontWeight: FontWeight.w700,
        fontFamily: RoutaTheme.monoFont,
        fontFeatures: RoutaTheme.tabular,
        color: p.text,
        letterSpacing: 0.8,
      ),
    );
  }
}

class _HeroStatusCard extends ConsumerWidget {
  const _HeroStatusCard({
    required this.pageActive,
    required this.compact,
  });

  final bool pageActive;
  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final controller = ref.read(appControllerProvider.notifier);
    final status = ref.watch(
      appControllerProvider.select((s) => s.engineStatus),
    );
    final nodeCount = ref.watch(
      appControllerProvider.select((s) => s.enabledNodes.length),
    );
    final switching = ref.watch(
      appControllerProvider.select((s) => s.switching),
    );
    final exit = ref.watch(appControllerProvider.select((s) => s.exitIp));
    final checkingExitIp = ref.watch(
      appControllerProvider.select((s) => s.checkingExitIp),
    );
    final connectedAt = ref.watch(
      appControllerProvider.select((s) => s.connectedAt),
    );
    final appInForeground = ref.watch(
      appControllerProvider.select((s) => s.appInForeground),
    );
    final engineWarning = ref.watch(
      appControllerProvider.select((s) => s.engineWarning),
    );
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

    final exitLine = exit == null ? null : _formatExitLine(exit);

    return RoutaCard(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      color: active && !p.isDark
          ? Color.alphaBlend(p.accent.withValues(alpha: 0.07), p.surface)
          : p.surface,
      border: Border.all(
        color: active
            ? p.borderStrong.withValues(alpha: p.isDark ? 0.5 : 0.8)
            : p.border,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(
                        alpha: p.isDark ? 0.16 : 0.11,
                      ),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 8,
                          height: 8,
                          decoration: BoxDecoration(
                            color: statusColor,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 7),
                        Flexible(
                          child: Text(
                            statusText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: statusColor,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              if (active && nodeCount > 1) ...[
                const SizedBox(width: 8),
                TextButton.icon(
                  onPressed: switching ? null : controller.smartSwitch,
                  icon: switching
                      ? SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: p.accent,
                          ),
                        )
                      : Icon(Icons.swap_horiz_rounded, size: 16),
                  label: Text(tr('换更稳线路', 'Switch')),
                  style: TextButton.styleFrom(
                    foregroundColor: p.accent,
                    backgroundColor: p.accentSoft,
                    minimumSize: const Size(0, 36),
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    textStyle: const TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ],
          ),
          SizedBox(height: compact ? 16 : 18),
          Semantics(
            button: true,
            label: active ? tr('断开连接', 'Disconnect') : tr('连接', 'Connect'),
            child: SizedBox(
              height: 62,
              child: FilledButton.icon(
                onPressed: busy
                    ? null
                    : () {
                        hapticImpact();
                        controller.toggleConnection();
                      },
                icon: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  switchInCurve: Curves.easeOutBack,
                  switchOutCurve: Curves.easeIn,
                  transitionBuilder: (child, animation) => ScaleTransition(
                    scale: Tween<double>(
                      begin: 0.82,
                      end: 1,
                    ).animate(animation),
                    child: FadeTransition(opacity: animation, child: child),
                  ),
                  child: busy
                      ? SizedBox(
                          key: const ValueKey('busy'),
                          width: 22,
                          height: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: p.accentContrast,
                          ),
                        )
                      : Icon(
                          Icons.power_settings_new_rounded,
                          key: ValueKey(active ? 'on' : 'off'),
                          size: 26,
                        ),
                ),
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
                  minimumSize: const Size.fromHeight(62),
                  shape: const StadiumBorder(),
                  side: BorderSide.none,
                  elevation: 0,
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
            _ConnectionDuration(
              connectedAt: connectedAt,
              running: pageActive && appInForeground,
              compact: compact,
            ),
            const SizedBox(height: 12),
            Center(
              child: Material(
                color: p.surfaceAlt,
                borderRadius: BorderRadius.circular(999),
                child: InkWell(
                  borderRadius: BorderRadius.circular(999),
                  onTap: checkingExitIp
                      ? null
                      : () => controller.detectExitIp(),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 7,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (checkingExitIp)
                          SizedBox(
                            width: 14,
                            height: 14,
                            child: CircularProgressIndicator(
                              strokeWidth: 1.8,
                              color: p.muted,
                            ),
                          )
                        else
                          Icon(
                            Icons.public_rounded,
                            size: 14,
                            color: p.textSecondary,
                          ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            exitLine ?? tr('获取出口信息', 'Detect exit IP'),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: p.textSecondary,
                              fontFeatures: RoutaTheme.tabular,
                            ),
                          ),
                        ),
                        if (!checkingExitIp) ...[
                          const SizedBox(width: 6),
                          Icon(
                            Icons.refresh_rounded,
                            size: 14,
                            color: p.muted,
                          ),
                        ],
                      ],
                    ),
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
            else if (nodeCount == 0)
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
          if (engineWarning != null) ...[
            const SizedBox(height: 10),
            Text(
              engineWarning,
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

class _NodeBarCard extends ConsumerWidget {
  const _NodeBarCard({required this.onOpenProxies});

  final VoidCallback onOpenProxies;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final controller = ref.read(appControllerProvider.notifier);
    final connected = ref.watch(
      appControllerProvider.select(
        (s) => s.engineStatus == EngineStatus.connected,
      ),
    );
    final node = ref.watch(appControllerProvider.select((s) => s.activeNode));
    final hasNodes = ref.watch(
      appControllerProvider.select((s) => s.enabledNodes.isNotEmpty),
    );
    final latency = ref.watch(
      appControllerProvider.select(
        (s) => node == null ? null : s.latencies[node.tag],
      ),
    );
    final tested = ref.watch(
      appControllerProvider.select(
        (s) => node != null && s.latencies.containsKey(node.tag),
      ),
    );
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
                            (!hasNodes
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

class _ModeBar extends ConsumerWidget {
  const _ModeBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(
      appControllerProvider.select((s) => s.settings.proxyMode),
    );
    final onChanged = ref.read(appControllerProvider.notifier).setProxyMode;
    final items = [
      (ProxyMode.rule, tr('自动', 'Auto'), Icons.auto_awesome_rounded),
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

class _TrafficPanel extends ConsumerWidget {
  const _TrafficPanel({
    required this.active,
    required this.onOpenActivity,
  });
  final bool active;
  final VoidCallback onOpenActivity;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final showActivityEntry = ref.watch(
      appControllerProvider.select((s) => s.settings.showActivityLogEntry),
    );
    final activeNodeTag = ref.watch(
      appControllerProvider.select((s) => s.activeNode?.tag),
    );
    final latency = ref.watch(
      appControllerProvider.select(
        (s) => activeNodeTag == null ? null : s.latencies[activeNodeTag],
      ),
    );
    final telemetry = active
        ? ref.watch(telemetryProvider)
        : ref.read(telemetryProvider);
    final down = telemetry.traffic.isEmpty ? 0 : telemetry.traffic.last.down;
    final up = telemetry.traffic.isEmpty ? 0 : telemetry.traffic.last.up;
    const upColor = Color(0xFF4285F4);

    return RoutaCard(
      padding: const EdgeInsets.all(20),
      onTap: showActivityEntry ? onOpenActivity : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  tr('实时活动', 'Live activity'),
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: p.text,
                  ),
                ),
              ),
              if (showActivityEntry) ...[
                Text(
                  tr('活动与日志', 'Activity & logs'),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: p.accent,
                  ),
                ),
                const SizedBox(width: 2),
                Icon(Icons.chevron_right_rounded, size: 18, color: p.accent),
              ],
            ],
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
                  label: tr('本次下行', 'Down total'),
                  value: formatBytes(telemetry.sessionDown),
                ),
              ),
              Expanded(
                child: _InlineMetric(
                  label: tr('本次上行', 'Up total'),
                  value: formatBytes(telemetry.sessionUp),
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
