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
    final hasNodes = ref.watch(
      appControllerProvider.select((s) => s.enabledNodes.isNotEmpty),
    );
    final controller = ref.read(appControllerProvider.notifier);
    final p = context.palette;
    final isZh = context.isZh;
    final wide = MediaQuery.sizeOf(context).width >= 960;
    final hPad = wide ? 36.0 : 18.0;

    final controlCard = _ControlGroupCard(
      onOpenProxies: widget.onOpenProxies,
    );
    final trafficPanel = _TrafficPanel(
      active: widget.active,
      onOpenActivity: _openActivity,
    );

    final banners = <Widget>[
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
        const SizedBox(height: 12),
      ],
      if (engineError != null) ...[
        _NoticeBanner(
          color: p.danger,
          icon: Icons.error_outline_rounded,
          title: EngineService.humanizeError(engineError, isZh: isZh),
          actionLabel: tr('重试', 'Retry'),
          onAction: controller.connect,
        ),
        const SizedBox(height: 12),
      ],
    ];

    if (wide) {
      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(hPad, 36, hPad, 32),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1080),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ...banners,
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      flex: 5,
                      child: _HeroPowerZone(
                        pageActive: widget.active,
                        compact: false,
                      ),
                    ),
                    const SizedBox(width: 28),
                    Expanded(
                      flex: 6,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (hasNodes) ...[
                            controlCard,
                            const SizedBox(height: 12),
                          ],
                          trafficPanel,
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    }

    // Mobile: the focal power dial breathes in the upper-middle area while
    // node/mode controls sit inside the lower thumb arc. A min-height column
    // lets short screens tighten spacing and shrink the dial so the live
    // activity card (including its bottom padding) stays fully above the
    // bottom navigation bar; very small screens or banners still scroll.
    return LayoutBuilder(
      builder: (context, constraints) {
        final viewportHeight = constraints.hasBoundedHeight
            ? constraints.maxHeight
            : 800.0;
        final bannerCount = banners.length ~/ 2;
        final dial = dashboardDialDiameter(
          viewportHeight,
          bannerCount: bannerCount,
        );
        final dense = viewportHeight - bannerCount * 72.0 < 740;
        final vTop = dense ? 10.0 : 14.0;
        final vBottom = dense ? 12.0 : 16.0;
        final minHeight = (viewportHeight - vTop - vBottom).clamp(
          0.0,
          double.infinity,
        );
        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(hPad, vTop, hPad, vBottom),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: IntrinsicHeight(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ...banners,
                  Expanded(
                    child: Center(
                      child: _HeroPowerZone(
                        pageActive: widget.active,
                        compact: true,
                        dialDiameter: dial,
                        dense: dense,
                      ),
                    ),
                  ),
                  SizedBox(height: dense ? 12 : 16),
                  if (hasNodes) ...[
                    controlCard,
                    SizedBox(height: dense ? 10 : 12),
                  ],
                  trafficPanel,
                ],
              ),
            ),
          ),
        );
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
      border: Border.all(color: p.accent.withValues(alpha: 0.24)),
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
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      color: Color.alphaBlend(
        color.withValues(alpha: p.isDark ? 0.12 : 0.06),
        p.surface,
      ),
      border: Border.all(color: color.withValues(alpha: 0.24)),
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
// Section 1: Minimal status header + focal circular power control
// -----------------------------------------------------------------------------

class _ConnectionDuration extends StatefulWidget {
  const _ConnectionDuration({
    required this.connectedAt,
    required this.running,
  });

  final DateTime? connectedAt;
  final bool running;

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
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        Text(
          tr('时长', 'Elapsed'),
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
            color: p.muted,
            letterSpacing: 0.2,
          ),
        ),
        const SizedBox(width: 8),
        Text(
          duration == null ? '--:--' : formatDuration(duration),
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 28,
            fontWeight: FontWeight.w600,
            fontFamily: RoutaTheme.monoFont,
            fontFeatures: RoutaTheme.tabular,
            color: p.text,
            letterSpacing: 1.2,
          ),
        ),
      ],
    );
  }
}

class _PowerDialButton extends StatefulWidget {
  const _PowerDialButton({
    required this.status,
    required this.diameter,
    required this.onTap,
  });

  final EngineStatus status;
  final double diameter;
  final VoidCallback onTap;

  @override
  State<_PowerDialButton> createState() => _PowerDialButtonState();
}

class _PowerDialButtonState extends State<_PowerDialButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final active = widget.status == EngineStatus.connected;
    final connecting = widget.status == EngineStatus.connecting;
    final disconnecting = widget.status == EngineStatus.disconnecting;
    final busy = connecting || disconnecting;
    final canTap = !disconnecting;
    final outerSize = widget.diameter;
    final innerSize = outerSize * 0.72;

    // Gentle emerald outer ring gives an unmistakable connected cue even on
    // the default monochrome Obsidian theme.
    final ringAccent = active ? p.success : p.warning;
    final discColor = active ? p.accent : p.surface;
    final iconColor = active ? p.accentContrast : p.text;
    final haloColor = active
        ? ringAccent.withValues(alpha: p.isDark ? 0.14 : 0.10)
        : (busy
              ? p.warning.withValues(alpha: p.isDark ? 0.12 : 0.08)
              : Colors.transparent);
    final outerBorder = active
        ? ringAccent.withValues(alpha: p.isDark ? 0.42 : 0.32)
        : (busy ? p.warning.withValues(alpha: 0.32) : p.border);
    final innerBorder = active
        ? Colors.white.withValues(alpha: p.isDark ? 0.22 : 0.18)
        : (p.isDark ? p.borderStrong.withValues(alpha: 0.85) : p.borderStrong);

    final semanticsLabel = active
        ? tr('断开连接', 'Disconnect')
        : (connecting
              ? tr('取消连接', 'Cancel connection')
              : tr('连接', 'Connect'));

    return Semantics(
      button: true,
      enabled: canTap,
      label: semanticsLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: canTap ? (_) => setState(() => _pressed = true) : null,
        onTapCancel: () {
          if (_pressed) setState(() => _pressed = false);
        },
        onTapUp: canTap ? (_) => setState(() => _pressed = false) : null,
        onTap: canTap
            ? () {
                hapticImpact();
                widget.onTap();
              }
            : null,
        child: AnimatedScale(
          scale: _pressed ? 0.94 : 1.0,
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutCubic,
          child: SizedBox(
            width: outerSize,
            height: outerSize,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Quiet concentric ambient ring (one-shot transition, zero idle CPU).
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutCubic,
                  width: outerSize,
                  height: outerSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: haloColor,
                    border: Border.all(color: outerBorder, width: 1.25),
                    boxShadow: active
                        ? [
                            BoxShadow(
                              color: ringAccent.withValues(
                                alpha: p.isDark ? 0.24 : 0.16,
                              ),
                              blurRadius: 34,
                              spreadRadius: 2,
                            ),
                          ]
                        : null,
                  ),
                ),
                if (busy)
                  SizedBox(
                    width: outerSize - 2,
                    height: outerSize - 2,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: p.warning,
                      backgroundColor: Colors.transparent,
                    ),
                  ),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  width: innerSize,
                  height: innerSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: discColor,
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: active
                          ? [
                              Color.lerp(discColor, Colors.white, 0.10)!,
                              Color.lerp(discColor, Colors.black, 0.08)!,
                            ]
                          : [
                              p.isDark
                                  ? const Color(0xFF232325)
                                  : Colors.white,
                              p.isDark
                                  ? const Color(0xFF151517)
                                  : const Color(0xFFF1F3F7),
                            ],
                    ),
                    border: Border.all(color: innerBorder, width: 1),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: p.isDark ? 0.50 : 0.10,
                        ),
                        blurRadius: 20,
                        offset: const Offset(0, 8),
                      ),
                    ],
                  ),
                  child: Center(
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      child: Icon(
                        connecting
                            ? Icons.close_rounded
                            : Icons.power_settings_new_rounded,
                        key: ValueKey(
                          connecting ? 'cancel' : (active ? 'on' : 'off'),
                        ),
                        size: innerSize * (connecting ? 0.34 : 0.38),
                        color: disconnecting
                            ? p.muted
                            : (connecting ? p.warning : iconColor),
                      ),
                    ),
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

class _HeroPowerZone extends ConsumerWidget {
  const _HeroPowerZone({
    required this.pageActive,
    required this.compact,
    this.dialDiameter,
    this.dense = false,
  });

  final bool pageActive;
  final bool compact;
  final double? dialDiameter;
  final bool dense;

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
    final connecting = status == EngineStatus.connecting;
    final busy = connecting || status == EngineStatus.disconnecting;

    final statusText = switch (status) {
      EngineStatus.connected => tr('已连接', 'Connected'),
      EngineStatus.connecting => tr('连接中…', 'Connecting…'),
      EngineStatus.disconnecting => tr('断开中…', 'Stopping…'),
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

    final Widget infoSlot;
    if (active) {
      infoSlot = Column(
        key: const ValueKey('connected'),
        mainAxisSize: MainAxisSize.min,
        children: [
          _ConnectionDuration(
            connectedAt: connectedAt,
            running: pageActive && appInForeground,
          ),
          const SizedBox(height: 6),
          InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: checkingExitIp ? null : () => controller.detectExitIp(),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // The exit line already leads with a country flag (or a
                  // globe fallback), so only show the outline globe while no
                  // exit info has been resolved yet.
                  if (checkingExitIp)
                    SizedBox(
                      width: 12,
                      height: 12,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.6,
                        color: p.muted,
                      ),
                    )
                  else if (exitLine == null)
                    Icon(Icons.public_rounded, size: 13, color: p.muted),
                  if (checkingExitIp || exitLine == null)
                    const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      exitLine ?? tr('检测出口 IP', 'Detect exit IP'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: p.textSecondary,
                        fontFeatures: RoutaTheme.tabular,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    } else if (busy) {
      infoSlot = Text(
        connecting
            ? tr('正在建立连接，轻触可取消', 'Establishing tunnel · tap to cancel')
            : tr('正在断开连接…', 'Closing tunnel…'),
        key: ValueKey(connecting ? 'connecting' : 'disconnecting'),
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 13, color: p.textSecondary),
      );
    } else if (nodeCount == 0) {
      infoSlot = Wrap(
        key: const ValueKey('empty'),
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
      );
    } else {
      infoSlot = Text(
        tr('轻触按钮开启连接', 'Tap the button to connect'),
        key: const ValueKey('idle'),
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 13, color: p.muted),
      );
    }

    final dial = dialDiameter ?? (compact ? 168.0 : 186.0);
    final vPad = dense ? 2.0 : (compact ? 8.0 : 20.0);
    final topGap = dense ? 14.0 : (compact ? 24.0 : 30.0);
    final bottomGap = dense ? 10.0 : (compact ? 20.0 : 24.0);

    return Padding(
      padding: EdgeInsets.symmetric(vertical: vPad),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: statusColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 8),
              Text(
                statusText,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                  color: active ? p.text : p.textSecondary,
                  letterSpacing: 0.2,
                ),
              ),
            ],
          ),
          SizedBox(height: topGap),
          _PowerDialButton(
            status: status,
            diameter: dial,
            onTap: controller.toggleConnection,
          ),
          SizedBox(height: bottomGap),
          // Fixed minimum height keeps lower controls steady across transitions.
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 72),
            child: Center(
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 220),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeIn,
                child: infoSlot,
              ),
            ),
          ),
          if (engineWarning != null) ...[
            const SizedBox(height: 8),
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
// Section 2: Unified control card (active node + 3-way proxy mode)
// -----------------------------------------------------------------------------

class _ControlGroupCard extends ConsumerWidget {
  const _ControlGroupCard({required this.onOpenProxies});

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
    final nodeCount = ref.watch(
      appControllerProvider.select((s) => s.enabledNodes.length),
    );
    final switching = ref.watch(
      appControllerProvider.select((s) => s.switching),
    );
    final mode = ref.watch(
      appControllerProvider.select((s) => s.settings.proxyMode),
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
      padding: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      border: p.isDark
          ? null
          : Border.all(color: p.border.withValues(alpha: 0.7)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: () => showQuickNodeSheet(context, onManageAll: onOpenProxies),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 8, 16),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: p.surfaceAlt,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.hub_rounded,
                      size: 20,
                      color: connected ? p.accent : p.textSecondary,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          node?.name ??
                              (nodeCount == 0
                                  ? tr('未添加订阅', 'No subscription')
                                  : tr('自动优选', 'Auto select')),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15.5,
                            fontWeight: FontWeight.w600,
                            color: p.text,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          node != null
                              ? '${tr('当前节点', 'Current')} · ${node.type.toUpperCase()}'
                              : tr('点击选择线路', 'Tap to choose a node'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: p.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (tested) ...[
                    const SizedBox(width: 8),
                    Text(
                      latency == null ? tr('超时', 'TO') : '${latency}ms',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        fontFamily: RoutaTheme.monoFont,
                        fontFeatures: RoutaTheme.tabular,
                        color: lColor,
                      ),
                    ),
                  ],
                  if (connected && node != null)
                    IconButton(
                      tooltip: tr('测速', 'Ping'),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => controller.testNodeDelay(node.tag),
                      icon: Icon(
                        Icons.refresh_rounded,
                        size: 19,
                        color: p.textSecondary,
                      ),
                    )
                  else
                    const SizedBox(width: 6),
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: p.muted,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Divider(
            height: 1,
            indent: 16,
            endIndent: 16,
            color: p.border.withValues(alpha: p.isDark ? 0.85 : 0.75),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: _ModePillBar(
                    mode: mode,
                    onChanged: controller.setProxyMode,
                  ),
                ),
                if (connected && nodeCount > 1) ...[
                  const SizedBox(width: 8),
                  Tooltip(
                    message: tr('测速并优选线路', 'Test and optimize the line'),
                    child: Material(
                      color: p.surfaceAlt,
                      borderRadius: BorderRadius.circular(999),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(999),
                        onTap: switching ? null : controller.smartSwitch,
                        child: SizedBox(
                          height: 40,
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (switching)
                                  SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: p.accent,
                                    ),
                                  )
                                else
                                  Icon(
                                    Icons.swap_horiz_rounded,
                                    size: 16,
                                    color: p.textSecondary,
                                  ),
                                const SizedBox(width: 4),
                                Text(
                                  tr('优选', 'Optimize'),
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                    color: p.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ModePillBar extends StatelessWidget {
  const _ModePillBar({required this.mode, required this.onChanged});
  final ProxyMode mode;
  final ValueChanged<ProxyMode> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final items = [
      (ProxyMode.rule, tr('自动', 'Auto')),
      (ProxyMode.global, tr('全局', 'Global')),
      (ProxyMode.direct, tr('直连', 'Direct')),
    ];
    return Container(
      height: 40,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        children: [
          for (final item in items)
            Expanded(
              child: _ModeSegment(
                label: item.$2,
                selected: mode == item.$1,
                onTap: () {
                  if (mode == item.$1) return;
                  hapticSelect();
                  onChanged(item.$1);
                },
              ),
            ),
        ],
      ),
    );
  }
}

class _ModeSegment extends StatelessWidget {
  const _ModeSegment({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(999),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected
                ? (p.isDark ? p.surfaceRaised : p.surface)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
            boxShadow: selected && !p.isDark
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 6,
                      offset: const Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected ? p.text : p.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Section 3: Adaptive live activity panel (compact link when idle)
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
    final connected = ref.watch(
      appControllerProvider.select(
        (s) => s.engineStatus == EngineStatus.connected,
      ),
    );
    final showActivityEntry = ref.watch(
      appControllerProvider.select((s) => s.settings.showActivityLogEntry),
    );

    return AnimatedSize(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: _buildPanel(context, ref, p, connected, showActivityEntry),
    );
  }

  Widget _buildPanel(
    BuildContext context,
    WidgetRef ref,
    RoutaPalette p,
    bool connected,
    bool showActivityEntry,
  ) {
    if (!connected) {
      if (!showActivityEntry) return const SizedBox.shrink();
      return RoutaCard(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: p.isDark
            ? null
            : Border.all(color: p.border.withValues(alpha: 0.7)),
        onTap: onOpenActivity,
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: p.surfaceAlt,
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                Icons.show_chart_rounded,
                size: 19,
                color: p.textSecondary,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                tr('活动与日志', 'Activity & logs'),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                  color: p.text,
                ),
              ),
            ),
            Text(
              tr('未连接', 'Idle'),
              style: TextStyle(fontSize: 12.5, color: p.muted),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, size: 20, color: p.muted),
          ],
        ),
      );
    }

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
    // Neutral cool silver keeps dark mode cohesive across all accent colors.
    final upColor = p.isDark ? const Color(0xFFB0B3B8) : p.textSecondary;
    final latencyTone = latency == null
        ? p.muted
        : latencyColor(context, latency);

    return RoutaCard(
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      border: p.isDark
          ? null
          : Border.all(color: p.border.withValues(alpha: 0.7)),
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
                    fontSize: 14,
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
                    fontWeight: FontWeight.w500,
                    color: p.textSecondary,
                  ),
                ),
                const SizedBox(width: 2),
                Icon(Icons.chevron_right_rounded, size: 18, color: p.muted),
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
              Container(
                width: 1,
                height: 36,
                color: p.border.withValues(alpha: 0.8),
              ),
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
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _InlineMetric(
                  label: tr('延迟', 'Ping'),
                  value: latency == null ? '—' : '${latency}ms',
                  valueColor: latencyTone,
                ),
              ),
              Expanded(
                child: _InlineMetric(
                  label: tr('活跃连接', 'Connections'),
                  value: '${telemetry.connections.length}',
                ),
              ),
              Expanded(
                flex: 2,
                child: _InlineMetric(
                  label: tr('本次流量', 'Session'),
                  value:
                      '↓${formatBytes(telemetry.sessionDown)} ↑${formatBytes(telemetry.sessionUp)}',
                ),
              ),
            ],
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
        const SizedBox(height: 4),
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
  const _InlineMetric({
    required this.label,
    required this.value,
    this.valueColor,
  });

  final String label;
  final String value;
  final Color? valueColor;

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
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            fontFamily: RoutaTheme.monoFont,
            fontFeatures: RoutaTheme.tabular,
            color: valueColor ?? p.textSecondary,
          ),
        ),
      ],
    );
  }
}

/// Picks the focal dial diameter for the compact home layout. A 168dp dial
/// fits screens with roughly 676dp of usable height; shorter viewports trade
/// dial size for keeping the live activity card fully above the bottom
/// navigation bar instead of clipping its rounded bottom.
double dashboardDialDiameter(double viewportHeight, {int bannerCount = 0}) {
  final available = viewportHeight - bannerCount * 72.0;
  return (available - 508).clamp(112.0, 168.0).toDouble();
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
