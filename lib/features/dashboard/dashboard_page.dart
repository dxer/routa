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
import '../../core/models/proxy_node.dart';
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
    final hasLatencyHint = ref.watch(
      appControllerProvider.select(
        (s) => shouldShowOptimizeHint(
          connected: s.engineStatus == EngineStatus.connected,
          nodeCount: s.enabledNodes.length,
          latency: s.activeNode == null ? null : s.latencies[s.activeNode!.tag],
        ),
      ),
    );

    final nodeCard = _NodeCard(onOpenProxies: widget.onOpenProxies);
    final modeCard = const _ModeCard();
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
          title: context.l10n.routa_core_exe_not_found_72720c,
          actionLabel: context.l10n.retry_303964,
          onAction: controller.redetectCore,
        ),
        const SizedBox(height: 12),
      ],
      if (engineError != null) ...[
        _NoticeBanner(
          color: p.danger,
          icon: Icons.error_outline_rounded,
          title: EngineService.humanizeError(engineError, isZh: isZh),
          actionLabel: context.l10n.retry_303964,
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
                            nodeCard,
                            const SizedBox(height: 10),
                            modeCard,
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
          extraHintRow: hasLatencyHint,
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
                  SizedBox(height: dense ? 10 : 14),
                  if (hasNodes) ...[
                    nodeCard,
                    SizedBox(height: dense ? 8 : 10),
                    modeCard,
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
              context.l10n.clipboard_subscription_detected_301293,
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
            label: context.l10n.import_2b96bb,
            compact: true,
            busy: busy,
            onPressed: busy ? null : onImport,
          ),
          IconButton(
            tooltip: context.l10n.dismiss_ee052c,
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
  const _ConnectionDuration({required this.connectedAt, required this.running});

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
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            duration == null ? '--:--:--' : formatDurationHms(duration),
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 36,
              height: 1.05,
              fontWeight: FontWeight.w600,
              fontFamily: RoutaTheme.monoFont,
              fontFeatures: RoutaTheme.tabular,
              color: p.text,
              letterSpacing: 0.8,
            ),
          ),
        ),
        const SizedBox(height: 3),
        Text(
          context.l10n.connected_for_bee746,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            color: p.muted,
            letterSpacing: 0.2,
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
    final midSize = outerSize * 0.84;
    final innerSize = outerSize * 0.70;

    // Connected uses the semantic success green around a neutral metallic
    // disc; busy uses warning; idle stays quiet with a theme-accent glyph.
    final haloColor = active
        ? p.success.withValues(alpha: p.isDark ? 0.08 : 0.05)
        : (busy ? p.warning.withValues(alpha: 0.06) : Colors.transparent);
    final ringBorder = active
        ? p.success.withValues(alpha: p.isDark ? 0.85 : 0.72)
        : (busy
              ? p.warning.withValues(alpha: 0.55)
              : p.borderStrong.withValues(alpha: p.isDark ? 0.9 : 0.8));
    final iconColor = disconnecting
        ? p.muted
        : (connecting ? p.warning : (active ? p.success : p.accent));

    final semanticsLabel = active
        ? context.l10n.disconnect_58cb3b
        : (connecting ? context.l10n.cancel_connection_87feaa : context.l10n.connect_5752f8);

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
          scale: _pressed ? 0.96 : 1.0,
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutCubic,
          child: SizedBox(
            width: outerSize,
            height: outerSize,
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Outer ambient ring: static glow while connected, one-shot
                // 300ms crossfade on state changes. Zero idle animation.
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeOutCubic,
                  width: outerSize,
                  height: outerSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: haloColor,
                    border: Border.all(color: ringBorder, width: 1.5),
                    boxShadow: active
                        ? [
                            BoxShadow(
                              color: p.success.withValues(
                                alpha: p.isDark ? 0.28 : 0.16,
                              ),
                              blurRadius: outerSize * 0.16,
                            ),
                          ]
                        : null,
                  ),
                ),
                if (busy)
                  SizedBox(
                    width: outerSize - 10,
                    height: outerSize - 10,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.2,
                      color: p.warning,
                      backgroundColor: Colors.transparent,
                    ),
                  ),
                // Recessed middle ring gives the dial its instrument bezel.
                AnimatedContainer(
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  width: midSize,
                  height: midSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: p.isDark
                          ? const [Color(0xFF242628), Color(0xFF141516)]
                          : const [Color(0xFFF7F9FC), Color(0xFFDCE1E9)],
                    ),
                    border: Border.all(
                      color: p.isDark
                          ? Colors.white.withValues(alpha: 0.05)
                          : p.border,
                      width: 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: p.isDark ? 0.42 : 0.08,
                        ),
                        blurRadius: 14,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                ),
                // Inner disc stays neutral in every state; the ring and icon
                // carry the status color.
                AnimatedContainer(
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  width: innerSize,
                  height: innerSize,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: p.isDark
                          ? const [Color(0xFF313437), Color(0xFF1B1D1F)]
                          : const [Colors.white, Color(0xFFE7EBF1)],
                    ),
                    border: Border.all(
                      color: active
                          ? p.success.withValues(alpha: p.isDark ? 0.38 : 0.26)
                          : (p.isDark
                                ? Colors.white.withValues(alpha: 0.08)
                                : p.border),
                      width: 1,
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(
                          alpha: p.isDark ? 0.50 : 0.10,
                        ),
                        blurRadius: 18,
                        offset: const Offset(0, 7),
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
                        color: iconColor,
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
      EngineStatus.connected => context.l10n.connected_863545,
      EngineStatus.connecting => context.l10n.connecting_56d14c,
      EngineStatus.disconnecting => context.l10n.stopping_19f98f,
      EngineStatus.error => context.l10n.error_f24e19,
      EngineStatus.disconnected => context.l10n.disconnected_2bdc29,
    };
    final statusColor = switch (status) {
      EngineStatus.connected => p.success,
      EngineStatus.connecting || EngineStatus.disconnecting => p.warning,
      EngineStatus.error => p.danger,
      EngineStatus.disconnected => p.muted,
    };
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
          const SizedBox(height: 4),
          _ExitIpRow(
            exit: exit,
            checking: checkingExitIp,
            onDetect: controller.detectExitIp,
          ),
        ],
      );
    } else if (busy) {
      infoSlot = Text(
        connecting
            ? context.l10n.establishing_tunnel_tap_to_cancel_887ba2
            : context.l10n.closing_tunnel_8ad463,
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
            label: context.l10n.import_subscription_9644e0,
            icon: Icons.add_link_rounded,
            onPressed: () => showAddSubscriptionSheet(context),
          ),
          RoutaButton(
            label: context.l10n.demo_data_6a3ff2,
            variant: RoutaButtonVariant.ghost,
            onPressed: controller.loadDemoData,
          ),
        ],
      );
    } else {
      infoSlot = Text(
        context.l10n.tap_the_button_to_connect_79cc05,
        key: const ValueKey('idle'),
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 13, color: p.muted),
      );
    }

    final dial = dialDiameter ?? (compact ? 168.0 : 188.0);
    final vPad = dense ? 0.0 : (compact ? 6.0 : 16.0);
    final topGap = dense ? 10.0 : (compact ? 16.0 : 24.0);
    final bottomGap = dense ? 8.0 : (compact ? 12.0 : 16.0);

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
          RepaintBoundary(
            child: _PowerDialButton(
              status: status,
              diameter: dial,
              onTap: controller.toggleConnection,
            ),
          ),
          SizedBox(height: bottomGap),
          // Fixed minimum height keeps lower controls steady across transitions.
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: compact ? 88 : 96),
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

class _ExitIpRow extends StatefulWidget {
  const _ExitIpRow({
    required this.exit,
    required this.checking,
    required this.onDetect,
  });

  final Map<String, dynamic>? exit;
  final bool checking;
  final VoidCallback onDetect;

  @override
  State<_ExitIpRow> createState() => _ExitIpRowState();
}

class _ExitIpRowState extends State<_ExitIpRow> {
  bool _reveal = false;

  @override
  void didUpdateWidget(covariant _ExitIpRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_fullExitIp(oldWidget.exit) != _fullExitIp(widget.exit)) {
      _reveal = false;
    }
  }

  Future<void> _copyIp() async {
    final ip = _fullExitIp(widget.exit);
    if (ip.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: ip));
    if (!mounted) return;
    hapticSelect();
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          content: Text(context.l10n.exit_ip_copied_eb2e6c),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final exit = widget.exit;
    final hasExit = exit != null;
    final ip = _fullExitIp(exit);
    final line = hasExit
        ? _formatExitLine(exit, reveal: _reveal)
        : context.l10n.detect_exit_ip_b5fde7;

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Flexible(
          child: InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: widget.checking ? null : widget.onDetect,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.checking)
                    SizedBox(
                      width: 12,
                      height: 12,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.6,
                        color: p.muted,
                      ),
                    )
                  else if (!hasExit)
                    Icon(Icons.public_rounded, size: 13, color: p.muted),
                  if (widget.checking || !hasExit) const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      line,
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
        ),
        if (hasExit && ip.isNotEmpty) ...[
          _MiniIconButton(
            icon: _reveal
                ? Icons.visibility_off_rounded
                : Icons.visibility_rounded,
            tooltip: _reveal
                ? context.l10n.hide_ip_c3aeae
                : context.l10n.show_ip_526b27,
            onTap: () {
              hapticSelect();
              setState(() => _reveal = !_reveal);
            },
          ),
          _MiniIconButton(
            icon: Icons.copy_rounded,
            tooltip: context.l10n.copy_ip_623850,
            onTap: _copyIp,
          ),
        ],
      ],
    );
  }
}

class _MiniIconButton extends StatelessWidget {
  const _MiniIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: SizedBox(
            width: 38,
            height: 38,
            child: Icon(icon, size: 16, color: p.textSecondary),
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Section 2: Active node card + standalone 3-way proxy mode bar
// -----------------------------------------------------------------------------

const int kHighLatencyWarningMs = 180;

/// Shows the node-card optimization hint only when switching could actually
/// help: connected, more than one candidate, and a measured latency above the
/// warning threshold.
bool shouldShowOptimizeHint({
  required bool connected,
  required int nodeCount,
  required int? latency,
}) {
  return connected &&
      nodeCount > 1 &&
      latency != null &&
      latency >= kHighLatencyWarningMs;
}

const Map<String, String> _regionFlags = {
  'hk': '🇭🇰',
  'jp': '🇯🇵',
  'us': '🇺🇸',
  'sg': '🇸🇬',
  'tw': '🇹🇼',
  'kr': '🇰🇷',
  'gb': '🇬🇧',
  'de': '🇩🇪',
  'fr': '🇫🇷',
  'ca': '🇨🇦',
  'au': '🇦🇺',
  'nl': '🇳🇱',
  'ru': '🇷🇺',
  'tr': '🇹🇷',
  'in': '🇮🇳',
};

class _NodeCard extends ConsumerWidget {
  const _NodeCard({required this.onOpenProxies});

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
    final showHint = shouldShowOptimizeHint(
      connected: connected,
      nodeCount: nodeCount,
      latency: latency,
    );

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
            onTap: () =>
                showQuickNodeSheet(context, onManageAll: onOpenProxies),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 11, 8, 11),
              child: Row(
                children: [
                  _NodeAvatar(node: node, connected: connected),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                node?.name ??
                                    (nodeCount == 0
                                        ? context.l10n.no_subscription_3e830d
                                        : context.l10n.auto_select_ee3d97),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 15.5,
                                  fontWeight: FontWeight.w600,
                                  color: p.text,
                                ),
                              ),
                            ),
                            if (node != null) ...[
                              const SizedBox(width: 8),
                              _ProtocolBadge(label: node.displayBadge()),
                            ],
                          ],
                        ),
                        if (node == null) ...[
                          const SizedBox(height: 2),
                          Text(
                            context.l10n.tap_to_choose_a_node_0f5385,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: p.textSecondary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (tested) ...[
                    const SizedBox(width: 8),
                    Text(
                      latency == null ? context.l10n.to_333f36 : '${latency}ms',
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
                      tooltip: context.l10n.ping_23b7f3,
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(
                        minWidth: 38,
                        minHeight: 38,
                      ),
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
                    padding: const EdgeInsets.only(right: 2),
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
          if (showHint) ...[
            Divider(
              height: 1,
              indent: 14,
              endIndent: 14,
              color: p.border.withValues(alpha: p.isDark ? 0.85 : 0.75),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      context.l10n.high_latency_consider_switching_52281f,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: p.warning,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _OptimizeButton(
                    busy: switching,
                    onTap: controller.smartSwitch,
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _NodeAvatar extends StatelessWidget {
  const _NodeAvatar({required this.node, required this.connected});

  final ProxyNode? node;
  final bool connected;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final flag = node == null ? '' : (_regionFlags[node!.region.code] ?? '');
    return Container(
      width: 40,
      height: 40,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(12),
      ),
      child: flag.isNotEmpty
          ? Text(flag, style: const TextStyle(fontSize: 20))
          : Icon(
              Icons.hub_rounded,
              size: 20,
              color: connected ? p.accent : p.textSecondary,
            ),
    );
  }
}

class _ProtocolBadge extends StatelessWidget {
  const _ProtocolBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: p.border.withValues(alpha: 0.9)),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 54),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.3,
            color: p.textSecondary,
          ),
        ),
      ),
    );
  }
}

class _OptimizeButton extends StatelessWidget {
  const _OptimizeButton({required this.busy, required this.onTap});

  final bool busy;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final label = busy ? context.l10n.optimizing_e60459 : context.l10n.optimize_ac1c36;
    return Tooltip(
      message: context.l10n.test_and_optimize_the_line_9d9014,
      child: Semantics(
        button: true,
        enabled: !busy,
        label: label,
        child: Material(
          color: p.warning.withValues(alpha: p.isDark ? 0.12 : 0.08),
          shape: StadiumBorder(
            side: BorderSide(
              color: p.warning.withValues(alpha: p.isDark ? 0.38 : 0.30),
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: busy ? null : onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 32),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 10),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (busy)
                      SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(
                          strokeWidth: 1.8,
                          color: p.warning,
                        ),
                      )
                    else
                      Icon(
                        Icons.swap_horiz_rounded,
                        size: 15,
                        color: p.warning,
                      ),
                    const SizedBox(width: 4),
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: p.warning,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ModeCard extends ConsumerWidget {
  const _ModeCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(appControllerProvider.notifier);
    final mode = ref.watch(
      appControllerProvider.select((s) => s.settings.proxyMode),
    );
    return _ModePillBar(mode: mode, onChanged: controller.setProxyMode);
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
      (ProxyMode.rule, context.l10n.auto_214d40),
      (ProxyMode.global, context.l10n.global_5075eb),
      (ProxyMode.direct, context.l10n.direct_70d485),
    ];
    return Container(
      height: 46,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: p.border.withValues(alpha: p.isDark ? 0.9 : 0.75),
        ),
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
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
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
              color: selected ? p.accentSoft : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: selected
                    ? p.accent.withValues(alpha: p.isDark ? 0.42 : 0.30)
                    : Colors.transparent,
                width: 1,
              ),
              boxShadow: selected
                  ? [
                      BoxShadow(
                        color: p.accent.withValues(
                          alpha: p.isDark ? 0.16 : 0.10,
                        ),
                        blurRadius: 10,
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
                color: selected ? p.accent : p.textSecondary,
              ),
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
  const _TrafficPanel({required this.active, required this.onOpenActivity});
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
                context.l10n.activity_logs_324fb4,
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
              context.l10n.idle_115ad3,
              style: TextStyle(fontSize: 12.5, color: p.muted),
            ),
            const SizedBox(width: 4),
            Icon(Icons.chevron_right_rounded, size: 20, color: p.muted),
          ],
        ),
      );
    }

    final telemetry = active
        ? ref.watch(telemetryProvider)
        : ref.read(telemetryProvider);
    final down = telemetry.traffic.isEmpty ? 0 : telemetry.traffic.last.down;
    final up = telemetry.traffic.isEmpty ? 0 : telemetry.traffic.last.up;
    // Neutral cool silver keeps dark mode cohesive across all accent colors.
    final upColor = p.isDark ? const Color(0xFFB0B3B8) : p.textSecondary;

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
                  context.l10n.live_activity_491de4,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: p.text,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              ExcludeSemantics(
                child: RepaintBoundary(
                  child: SizedBox(
                    width: 64,
                    height: 22,
                    child: CustomPaint(
                      painter: _TrafficSparklinePainter(
                        values: [
                          for (final point in telemetry.traffic)
                            (point.down + point.up).toDouble(),
                        ],
                        color: p.success,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _SpeedStat(
                  icon: Icons.arrow_downward_rounded,
                  label: context.l10n.download_db4ce6,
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
                  label: context.l10n.upload_983a55,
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
                flex: 3,
                child: _InlineMetric(
                  label: context.l10n.session_383bf7,
                  value:
                      '↓${formatBytes(telemetry.sessionDown)} ↑${formatBytes(telemetry.sessionUp)}',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: _InlineMetric(
                  label: context.l10n.connections_eb1cec,
                  value: '${telemetry.connections.length}',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TrafficSparklinePainter extends CustomPainter {
  const _TrafficSparklinePainter({required this.values, required this.color});

  final List<double> values;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= 0 || size.height <= 0) return;
    final midY = size.height / 2;
    if (values.length < 2) {
      final line = Paint()
        ..color = color.withValues(alpha: 0.28)
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(0, midY), Offset(size.width, midY), line);
      return;
    }
    final recent = values.length > 30
        ? values.sublist(values.length - 30)
        : values;
    var maxValue = 0.0;
    for (final v in recent) {
      if (v > maxValue) maxValue = v;
    }
    if (maxValue <= 0) maxValue = 1;
    const pad = 2.0;
    final usableW = size.width - pad * 2;
    final usableH = size.height - pad * 2;
    final path = Path();
    for (var i = 0; i < recent.length; i++) {
      final x = pad + usableW * (i / (recent.length - 1));
      final norm = (recent[i] / maxValue).clamp(0.0, 1.0);
      final y = pad + usableH * (1 - norm);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
    }
    final fill = Path.from(path)
      ..lineTo(size.width - pad, size.height)
      ..lineTo(pad, size.height)
      ..close();
    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [color.withValues(alpha: 0.16), color.withValues(alpha: 0.0)],
      ).createShader(Offset.zero & size);
    canvas.drawPath(fill, fillPaint);
    final stroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(path, stroke);
  }

  bool _sameValues(List<double> a, List<double> b) {
    if (identical(a, b)) return true;
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  bool shouldRepaint(covariant _TrafficSparklinePainter oldDelegate) {
    return oldDelegate.color != color ||
        !_sameValues(oldDelegate.values, values);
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
            color: p.textSecondary,
          ),
        ),
      ],
    );
  }
}

/// Picks the focal dial diameter for the compact home layout. The budget
/// includes the live activity card and, when present, the node-card
/// optimization hint row; shorter viewports shrink the dial first before the
/// home falls back to scrolling.
double dashboardDialDiameter(
  double viewportHeight, {
  int bannerCount = 0,
  bool extraHintRow = false,
}) {
  final available =
      viewportHeight - bannerCount * 72.0 - (extraHintRow ? 46.0 : 0.0);
  return (available - 510).clamp(112.0, 176.0).toDouble();
}

String _fullExitIp(Map<String, dynamic>? exit) =>
    exit?['query']?.toString().trim() ?? '';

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

String _formatExitLine(Map<String, dynamic> exit, {bool reveal = false}) {
  final flag = _flagEmoji(exit['countryCode']?.toString());
  final country = exit['country']?.toString() ?? '';
  final city = exit['city']?.toString() ?? '';
  final place = [country, city].where((e) => e.isNotEmpty).join(' · ');
  final rawIp = exit['query']?.toString() ?? '';
  final ip = reveal ? rawIp : _maskExitIp(rawIp);
  final out = <String>[place.isEmpty ? flag : '$flag $place'];
  if (ip.isNotEmpty) out.add(ip);
  return out.join(' · ');
}
