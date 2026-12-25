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
import '../../core/compiler/singbox_config_compiler.dart';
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
    // Only auto-probe the clipboard during initial empty onboarding to avoid
    // repeated Android 12+ "pasted from clipboard" prompts on every resume.
    if (ref.read(appControllerProvider).subscriptions.isNotEmpty) {
      if (_clipCandidate != null) setState(() => _clipCandidate = null);
      return;
    }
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
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => const ActivityPage(),
        settings: const RouteSettings(name: 'activity'),
      ),
    );
    if (!mounted) return;
    if (ref.read(appControllerProvider).settings.powerSaver) {
      final controller = ref.read(appControllerProvider.notifier);
      if (ref.read(appControllerProvider).logLevel != 'warn') {
        controller.setLogLevel('warn');
      }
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
    final hPad = wide ? 36.0 : 16.0;

    final banners = <Widget>[
      if (_clipCandidate != null) ...[
        _ClipboardBanner(
          busy: _clipImporting,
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
      final heroCard = _HeroConnectionCard(
        pageActive: widget.active,
        spacious: true,
      );
      final controlGroup = _ControlGroup(onOpenProxies: widget.onOpenProxies);
      final trafficPanel = _TrafficPanel(
        active: widget.active,
        onOpenActivity: _openActivity,
        spacious: true,
      );
      return SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(hPad, 14, hPad, 32),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: hasNodes ? 1040 : 540),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const RoutaPageBar(title: 'Routa'),
                const SizedBox(height: 8),
                ...banners,
                if (hasNodes)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(flex: 5, child: heroCard),
                      const SizedBox(width: 24),
                      Expanded(
                        flex: 6,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            controlGroup,
                            const SizedBox(height: 14),
                            trafficPanel,
                          ],
                        ),
                      ),
                    ],
                  )
                else ...[
                  heroCard,
                  const SizedBox(height: 14),
                  trafficPanel,
                ],
              ],
            ),
          ),
        ),
      );
    }

    // Mobile (Plan A — balanced 40/60 vertical rhythm on tall 20:9 phones
    // while keeping every card tightly grouped and fitting cleanly on 360x780).
    final connected = ref.watch(
      appControllerProvider.select(
        (s) => s.engineStatus == EngineStatus.connected,
      ),
    );
    final showActivityEntry = ref.watch(
      appControllerProvider.select((s) => s.settings.showActivityLogEntry),
    );
    final hasActivityCard = connected || showActivityEntry;
    final controlGroup = _ControlGroup(onOpenProxies: widget.onOpenProxies);

    return LayoutBuilder(
      builder: (context, constraints) {
        final vh = constraints.hasBoundedHeight ? constraints.maxHeight : 720.0;
        final spacious = vh >= 720;
        final sectionGap = spacious ? 14.0 : 12.0;
        final bannerCount = banners.length ~/ 2;
        final estContent = 64.0 +
            (spacious ? 250.0 : 216.0) +
            (hasNodes ? (spacious ? 132.0 : 128.0) : 0.0) +
            (connected
                ? (spacious ? 206.0 : 186.0)
                : (showActivityEntry ? 64.0 : 0.0)) +
            bannerCount * 72.0 +
            sectionGap * (hasActivityCard ? 2 : 1) +
            20.0;
        final extra = (vh - estContent).clamp(0.0, 240.0);
        // Spread spare height across the top lead, inter-card gaps and bottom
        // padding so tall phones no longer leave one large empty block below
        // the activity card.
        final topLeadGap = spacious ? (6.0 + extra * 0.30) : 4.0;
        final innerGap = sectionGap + (spacious ? extra * 0.12 : 0.0);
        final bottomPad = (spacious ? 24.0 : 12.0) + (spacious ? extra * 0.25 : 0.0);
        final heroCard = _HeroConnectionCard(
          pageActive: widget.active,
          spacious: spacious,
        );
        final trafficPanel = _TrafficPanel(
          active: widget.active,
          onOpenActivity: _openActivity,
          spacious: spacious,
        );

        return SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(hPad, 6, hPad, bottomPad),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const RoutaPageBar(title: 'Routa'),
              SizedBox(height: topLeadGap),
              ...banners,
              heroCard,
              if (hasNodes) ...[
                SizedBox(height: innerGap),
                controlGroup,
              ],
              if (hasActivityCard) ...[
                SizedBox(height: innerGap),
                trafficPanel,
              ],
            ],
          ),
        );
      },
    );
  }
}

class _ClipboardBanner extends StatelessWidget {
  const _ClipboardBanner({
    required this.busy,
    required this.onImport,
    required this.onDismiss,
  });

  final bool busy;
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
                fontWeight: FontWeight.w600,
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
// Section 1: Google Material 3 tonal hero connection card (Plan A)
// -----------------------------------------------------------------------------

class _HeroConnectionCard extends ConsumerWidget {
  const _HeroConnectionCard({
    required this.pageActive,
    this.spacious = false,
  });

  final bool pageActive;
  final bool spacious;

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
    final disconnecting = status == EngineStatus.disconnecting;
    final isError = status == EngineStatus.error;
    final busy = connecting || disconnecting;

    final cardColor = switch (status) {
      EngineStatus.connected => p.accentContainer,
      EngineStatus.connecting || EngineStatus.disconnecting => p.accentSoft,
      EngineStatus.error => Color.alphaBlend(
          p.danger.withValues(alpha: p.isDark ? 0.14 : 0.08),
          p.surface,
        ),
      EngineStatus.disconnected => p.surface,
    };

    final statusText = switch (status) {
      EngineStatus.connected => context.l10n.connected_863545,
      EngineStatus.connecting => context.l10n.connecting_56d14c,
      EngineStatus.disconnecting => context.l10n.stopping_19f98f,
      EngineStatus.error => context.l10n.error_f24e19,
      EngineStatus.disconnected => context.l10n.disconnected_2bdc29,
    };
    final statusIconColor = switch (status) {
      EngineStatus.connected || EngineStatus.connecting => p.text,
      EngineStatus.error => p.danger,
      EngineStatus.disconnecting || EngineStatus.disconnected => p.textSecondary,
    };

    final Widget leadingIcon;
    if (busy) {
      leadingIcon = SizedBox(
        width: 24,
        height: 24,
        child: CircularProgressIndicator(
          strokeWidth: 2.2,
          color: p.accent,
        ),
      );
    } else {
      leadingIcon = Icon(
        switch (status) {
          EngineStatus.connected => Icons.verified_user_outlined,
          EngineStatus.error => Icons.gpp_bad_outlined,
          _ => Icons.shield_outlined,
        },
        size: 26,
        color: statusIconColor,
      );
    }

    final Widget middleContent;
    if (active) {
      middleContent = _ExitIpRow(
        key: const ValueKey('exit-ip'),
        exit: exit,
        checking: checkingExitIp,
        onDetect: controller.detectExitIp,
      );
    } else if (busy) {
      middleContent = Padding(
        key: ValueKey(connecting ? 'connecting-msg' : 'disconnecting-msg'),
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(
          connecting
              ? context.l10n.establishing_tunnel_tap_to_cancel_887ba2
              : context.l10n.closing_tunnel_8ad463,
          style: TextStyle(fontSize: 13.5, color: p.textSecondary),
        ),
      );
    } else if (nodeCount == 0) {
      middleContent = Padding(
        key: const ValueKey('empty-msg'),
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(
          context.l10n.no_subscription_3e830d,
          style: TextStyle(fontSize: 13.5, color: p.textSecondary),
        ),
      );
    } else {
      middleContent = Padding(
        key: const ValueKey('idle-msg'),
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Text(
          context.l10n.tap_the_button_to_connect_79cc05,
          style: TextStyle(fontSize: 13.5, color: p.textSecondary),
        ),
      );
    }

    final pillHeight = spacious ? 54.0 : 50.0;
    final Widget actionSlot;
    if (!active && !busy && nodeCount == 0) {
      actionSlot = Row(
        children: [
          Expanded(
            child: _HeroPillButton(
              label: context.l10n.import_subscription_9644e0,
              icon: Icons.add_link_rounded,
              filled: true,
              height: pillHeight,
              color: p.accent,
              foregroundColor: p.accentContrast,
              onPressed: () => showAddSubscriptionSheet(context),
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: controller.loadDemoData,
            style: TextButton.styleFrom(
              foregroundColor: p.accent,
              minimumSize: Size(0, pillHeight),
              padding: const EdgeInsets.symmetric(horizontal: 14),
            ),
            child: Text(
              context.l10n.demo_data_6a3ff2,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      );
    } else if (active) {
      actionSlot = _HeroPillButton(
        label: context.l10n.disconnect_58cb3b,
        filled: false,
        height: pillHeight,
        color: p.isDark
            ? p.accent.withValues(alpha: 0.16)
            : p.surface.withValues(alpha: 0.88),
        foregroundColor: p.accent,
        onPressed: controller.toggleConnection,
      );
    } else if (connecting) {
      actionSlot = _HeroPillButton(
        label: context.l10n.cancel_connection_87feaa,
        filled: false,
        height: pillHeight,
        color: p.surface.withValues(alpha: p.isDark ? 0.36 : 0.72),
        foregroundColor: p.accent,
        borderColor: p.accent.withValues(alpha: 0.32),
        onPressed: controller.toggleConnection,
      );
    } else if (disconnecting) {
      actionSlot = _HeroPillButton(
        label: context.l10n.stopping_19f98f,
        filled: false,
        height: pillHeight,
        color: p.surface.withValues(alpha: p.isDark ? 0.24 : 0.5),
        foregroundColor: p.muted,
        onPressed: null,
      );
    } else {
      actionSlot = _HeroPillButton(
        label: context.l10n.connect_5752f8,
        filled: true,
        height: pillHeight,
        color: isError ? p.danger : p.accent,
        foregroundColor: isError ? RoutaPalette.onColor(p.danger) : p.accentContrast,
        onPressed: controller.toggleConnection,
      );
    }

    return AnimatedContainer(
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      padding: EdgeInsets.fromLTRB(
        20,
        spacious ? 26 : 19,
        20,
        spacious ? 24 : 17,
      ),
      decoration: BoxDecoration(
        color: cardColor,
        borderRadius: BorderRadius.circular(RoutaTheme.radiusXl),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 38),
            child: Row(
              children: [
                leadingIcon,
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    statusText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 22,
                      height: 1.2,
                      fontWeight: FontWeight.w500,
                      letterSpacing: -0.2,
                      color: p.text,
                    ),
                  ),
                ),
                if (active) ...[
                  const SizedBox(width: 8),
                  _ConnectionDuration(
                    connectedAt: connectedAt,
                    running: pageActive && appInForeground,
                  ),
                ],
              ],
            ),
          ),
          SizedBox(height: spacious ? 18 : 10),
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 38),
            child: Align(
              alignment: Alignment.centerLeft,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                switchInCurve: Curves.easeOutCubic,
                switchOutCurve: Curves.easeIn,
                child: middleContent,
              ),
            ),
          ),
          if (engineWarning != null) ...[
            const SizedBox(height: 6),
            Text(
              engineWarning,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 12, color: p.warning),
            ),
          ],
          SizedBox(height: spacious ? 22 : 14),
          actionSlot,
        ],
      ),
    );
  }
}

class _HeroPillButton extends StatelessWidget {
  const _HeroPillButton({
    required this.label,
    required this.filled,
    required this.color,
    required this.foregroundColor,
    required this.onPressed,
    this.height = 50,
    this.icon,
    this.borderColor,
  });

  final String label;
  final bool filled;
  final Color color;
  final Color foregroundColor;
  final VoidCallback? onPressed;
  final double height;
  final IconData? icon;
  final Color? borderColor;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      child: Material(
        color: color,
        shape: StadiumBorder(
          side: borderColor == null
              ? BorderSide.none
              : BorderSide(color: borderColor!),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: enabled
              ? () {
                  hapticImpact();
                  onPressed!();
                }
              : null,
          child: SizedBox(
            height: height,
            child: Center(
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 18, color: foregroundColor),
                    const SizedBox(width: 8),
                  ],
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: filled ? FontWeight.w600 : FontWeight.w500,
                      letterSpacing: 0.1,
                      color: foregroundColor,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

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
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Text(
          duration == null ? '--:--:--' : formatDurationHms(duration),
          style: TextStyle(
            fontSize: 15.5,
            height: 1.15,
            fontWeight: FontWeight.w500,
            fontFeatures: RoutaTheme.tabular,
            color: p.text,
            letterSpacing: 0.1,
          ),
        ),
        const SizedBox(height: 1),
        Text(
          context.l10n.connected_for_bee746,
          style: TextStyle(
            fontSize: 10.5,
            fontWeight: FontWeight.w400,
            color: p.textSecondary,
          ),
        ),
      ],
    );
  }
}

class _ExitIpRow extends StatefulWidget {
  const _ExitIpRow({
    super.key,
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
      children: [
        Expanded(
          child: InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: widget.checking ? null : widget.onDetect,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (widget.checking)
                        SizedBox(
                          width: 13,
                          height: 13,
                          child: CircularProgressIndicator(
                            strokeWidth: 1.6,
                            color: p.textSecondary,
                          ),
                        )
                      else if (!hasExit)
                        Icon(
                          Icons.public_rounded,
                          size: 14,
                          color: p.textSecondary,
                        ),
                      if (widget.checking || !hasExit) const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          line,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: p.isDark
                                ? p.text.withValues(alpha: 0.88)
                                : p.textSecondary,
                            fontFeatures: RoutaTheme.tabular,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        if (hasExit && ip.isNotEmpty) ...[
          _MiniIconButton(
            icon: _reveal
                ? Icons.visibility_rounded
                : Icons.visibility_off_rounded,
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
            width: 48,
            height: 48,
            child: Icon(
              icon,
              size: 18,
              color: p.isDark ? p.text.withValues(alpha: 0.86) : p.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Section 2: M3 Expressive grouped node card + segmented mode bar
// -----------------------------------------------------------------------------

const int kHighLatencyWarningMs = 200;

/// Shows the node-card optimization hint when switching could actually help:
/// connected, not in direct mode, more than one candidate, and either a slow
/// measured latency or a completed ping timeout.
bool shouldShowOptimizeHint({
  required bool connected,
  required int nodeCount,
  required int? latency,
  bool tested = false,
  bool directMode = false,
}) {
  if (!connected || directMode || nodeCount <= 1) return false;
  if (latency != null) return latency >= kHighLatencyWarningMs;
  return tested;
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

const _groupTopRadius = BorderRadius.vertical(
  top: Radius.circular(RoutaTheme.radiusLg),
  bottom: Radius.circular(4),
);

const _groupBottomRadius = BorderRadius.vertical(
  top: Radius.circular(4),
  bottom: Radius.circular(RoutaTheme.radiusLg),
);

class _ControlGroup extends StatelessWidget {
  const _ControlGroup({required this.onOpenProxies});

  final VoidCallback onOpenProxies;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        _NodeCard(onOpenProxies: onOpenProxies),
        const SizedBox(height: 2),
        const _ModeCard(),
      ],
    );
  }
}

class _NodeCard extends ConsumerStatefulWidget {
  const _NodeCard({required this.onOpenProxies});

  final VoidCallback onOpenProxies;

  @override
  ConsumerState<_NodeCard> createState() => _NodeCardState();
}

class _NodeCardState extends ConsumerState<_NodeCard> {
  bool _pinging = false;

  Future<void> _pingNode(String tag) async {
    if (_pinging) return;
    setState(() => _pinging = true);
    try {
      await ref.read(appControllerProvider.notifier).testNodeDelay(tag);
    } finally {
      if (mounted) setState(() => _pinging = false);
    }
  }

  String? _formatGroupSource(
    BuildContext context,
    ({String? tag, String? groupName}) sel,
  ) {
    final tag = sel.tag;
    if (tag == null) return null;
    if (tag == SingboxConfigCompiler.autoTag) {
      return context.l10n.auto_select_ee3d97;
    }
    if (tag.startsWith('group-')) return sel.groupName;
    if (tag.startsWith('region-')) {
      return Regions.byCode(tag.substring('region-'.length))
          .label(context.isZh);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final controller = ref.read(appControllerProvider.notifier);
    final connected = ref.watch(
      appControllerProvider.select(
        (s) => s.engineStatus == EngineStatus.connected,
      ),
    );
    final directMode = ref.watch(
      appControllerProvider.select(
        (s) => s.settings.proxyMode == ProxyMode.direct,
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
    final groupSource = ref.watch(
      appControllerProvider.select((s) {
        final tag = s.settings.selectedNodeTag;
        final groupName = (tag != null && tag.startsWith('group-'))
            ? s.groupById(tag.substring('group-'.length))?.name
            : null;
        return (tag: tag, groupName: groupName);
      }),
    );
    final sourceLabel = _formatGroupSource(context, groupSource);

    final timedOut = tested && latency == null;
    final lColor = latencyColor(context, latency);
    final showHint = shouldShowOptimizeHint(
      connected: connected,
      nodeCount: nodeCount,
      latency: latency,
      tested: tested,
      directMode: directMode,
    );
    final hintColor = timedOut ? p.danger : p.warning;

    return RoutaCard(
      padding: EdgeInsets.zero,
      borderRadius: _groupTopRadius,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AnimatedOpacity(
            opacity: directMode ? 0.62 : 1.0,
            duration: const Duration(milliseconds: 200),
            child: InkWell(
              onTap: () =>
                  showQuickNodeSheet(context, onManageAll: widget.onOpenProxies),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                child: Row(
                  children: [
                    _NodeAvatar(
                      node: node,
                      connected: connected && !directMode,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            node == null
                                ? (nodeCount == 0
                                      ? context.l10n.no_subscription_3e830d
                                      : context.l10n.auto_select_ee3d97)
                                : (_regionFlags.containsKey(node.region.code)
                                      ? stripLeadingFlag(node.name)
                                      : node.name),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w500,
                              color: p.text,
                            ),
                          ),
                          const SizedBox(height: 3),
                          if (node != null)
                            Row(
                              children: [
                                _ProtocolBadge(label: node.displayBadge()),
                                if (directMode) ...[
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      context.l10n.direct_mode_350877,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: p.muted,
                                      ),
                                    ),
                                  ),
                                ] else if (sourceLabel != null) ...[
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      sourceLabel,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11.5,
                                        color: p.muted,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            )
                          else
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
                      ),
                    ),
                    if (tested && !directMode) ...[
                      const SizedBox(width: 8),
                      Text(
                        latency == null
                            ? context.l10n.to_333f36
                            : '${latency}ms',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          fontFamily: RoutaTheme.monoFont,
                          fontFeatures: RoutaTheme.tabular,
                          color: lColor,
                        ),
                      ),
                    ],
                    if (connected && node != null && !directMode)
                      IconButton(
                        tooltip: context.l10n.ping_23b7f3,
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        onPressed:
                            _pinging ? null : () => _pingNode(node.tag),
                        icon: _pinging
                            ? SizedBox(
                                width: 15,
                                height: 15,
                                child: CircularProgressIndicator(
                                  strokeWidth: 1.8,
                                  color: p.textSecondary,
                                ),
                              )
                            : Icon(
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
          ),
          if (showHint) ...[
            Divider(
              height: 1,
              indent: 14,
              endIndent: 14,
              color: p.border.withValues(alpha: p.isDark ? 0.75 : 0.7),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 7, 10, 7),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      timedOut
                          ? '${context.l10n.to_333f36} · ${context.l10n.test_and_optimize_the_line_9d9014}'
                          : context.l10n.high_latency_consider_switching_52281f,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: hintColor,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  _OptimizeButton(
                    busy: switching,
                    color: hintColor,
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
      width: 42,
      height: 42,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(RoutaTheme.radiusSm),
      ),
      child: flag.isNotEmpty
          ? Text(flag, style: const TextStyle(fontSize: 21))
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
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(RoutaTheme.radiusXs),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 64),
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
  const _OptimizeButton({
    required this.busy,
    required this.color,
    required this.onTap,
  });

  final bool busy;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final label = busy
        ? context.l10n.optimizing_e60459
        : context.l10n.optimize_ac1c36;
    return Tooltip(
      message: context.l10n.test_and_optimize_the_line_9d9014,
      child: Semantics(
        button: true,
        enabled: !busy,
        label: label,
        child: Material(
          color: color.withValues(alpha: p.isDark ? 0.14 : 0.10),
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: busy ? null : onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 30),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 11),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (busy)
                      SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(
                          strokeWidth: 1.8,
                          color: color,
                        ),
                      )
                    else
                      Icon(Icons.swap_horiz_rounded, size: 15, color: color),
                    const SizedBox(width: 4),
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: color,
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
    return RoutaCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      borderRadius: _groupBottomRadius,
      child: RoutaSegmented<ProxyMode>(
        value: mode,
        onChanged: controller.setProxyMode,
        options: [
          (ProxyMode.rule, context.l10n.auto_214d40),
          (ProxyMode.global, context.l10n.global_5075eb),
          (ProxyMode.direct, context.l10n.direct_70d485),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Section 3: Flat Digital Wellbeing style live activity card
// -----------------------------------------------------------------------------

class _TrafficPanel extends ConsumerWidget {
  const _TrafficPanel({
    required this.active,
    required this.onOpenActivity,
    this.spacious = false,
  });
  final bool active;
  final VoidCallback onOpenActivity;
  final bool spacious;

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
        onTap: onOpenActivity,
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: p.surfaceAlt,
                borderRadius: BorderRadius.circular(RoutaTheme.radiusSm),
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
                  fontWeight: FontWeight.w500,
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

    final snapshot = active
        ? ref.watch(
            telemetryProvider.select(
              (t) => (
                traffic: t.traffic,
                sessionDown: t.sessionDown,
                sessionUp: t.sessionUp,
                connCount: t.connections.length,
              ),
            ),
          )
        : (() {
            final t = ref.read(telemetryProvider);
            return (
              traffic: t.traffic,
              sessionDown: t.sessionDown,
              sessionUp: t.sessionUp,
              connCount: t.connections.length,
            );
          })();
    final down = snapshot.traffic.isEmpty ? 0 : snapshot.traffic.last.down;
    final up = snapshot.traffic.isEmpty ? 0 : snapshot.traffic.last.up;
    final downParts = splitSpeedParts(down);
    final upParts = splitSpeedParts(up);

    return RoutaCard(
      padding: EdgeInsets.fromLTRB(
        20,
        spacious ? 20 : 16,
        20,
        spacious ? 20 : 14,
      ),
      onTap: showActivityEntry ? onOpenActivity : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        context.l10n.live_activity_491de4,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: spacious ? 15.5 : 14.5,
                          fontWeight: FontWeight.w500,
                          color: p.text,
                        ),
                      ),
                    ),
                    if (showActivityEntry) ...[
                      const SizedBox(width: 8),
                      Flexible(
                        child: Text(
                          context.l10n.activity_logs_324fb4,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: p.textSecondary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 1),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: p.textSecondary,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              ExcludeSemantics(
                child: RepaintBoundary(
                  child: SizedBox(
                    width: spacious ? 72 : 64,
                    height: spacious ? 28 : 24,
                    child: CustomPaint(
                      painter: _TrafficSparklinePainter(
                        values: [
                          for (final point in snapshot.traffic)
                            (point.down + point.up).toDouble(),
                        ],
                        color: p.accent,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: spacious ? 18 : 12),
          Row(
            children: [
              Expanded(
                child: _SpeedStat(
                  icon: Icons.arrow_downward_rounded,
                  label: context.l10n.download_db4ce6,
                  number: downParts.number,
                  unit: downParts.unit,
                  accentColor: p.textSecondary,
                  valueColor: p.text,
                  numberSize: spacious ? 28 : 26,
                ),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: _SpeedStat(
                  icon: Icons.arrow_upward_rounded,
                  label: context.l10n.upload_983a55,
                  number: upParts.number,
                  unit: upParts.unit,
                  accentColor: p.textSecondary,
                  valueColor: p.text,
                  numberSize: spacious ? 28 : 26,
                ),
              ),
            ],
          ),
          SizedBox(height: spacious ? 18 : 12),
          Divider(
            height: 1,
            indent: 0,
            endIndent: 0,
            color: p.border.withValues(alpha: p.isDark ? 0.6 : 0.65),
          ),
          SizedBox(height: spacious ? 14 : 10),
          Row(
            children: [
              Expanded(
                child: _InlineMetric(
                  label: context.l10n.session_383bf7,
                  value:
                      '↓${formatBytes(snapshot.sessionDown)} ↑${formatBytes(snapshot.sessionUp)}',
                ),
              ),
              const SizedBox(width: 12),
              _InlineMetric(
                label: context.l10n.connections_eb1cec,
                value: '${snapshot.connCount}',
                alignEnd: true,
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
    final recent = values.length > 30
        ? values.sublist(values.length - 30)
        : values;
    var maxValue = 0.0;
    for (final v in recent) {
      if (v > maxValue) maxValue = v;
    }
    if (recent.length < 2 || maxValue <= 0) {
      final line = Paint()
        ..color = color.withValues(alpha: 0.28)
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(0, midY), Offset(size.width, midY), line);
      return;
    }
    // Avoid amplifying tiny idle samples into a dramatic spike.
    const minScale = 16 * 1024.0;
    if (maxValue < minScale) maxValue = minScale;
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
    required this.number,
    required this.unit,
    required this.accentColor,
    required this.valueColor,
    this.numberSize = 26,
  });

  final IconData icon;
  final String label;
  final String number;
  final String unit;
  final Color accentColor;
  final Color valueColor;
  final double numberSize;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 14, color: accentColor),
            const SizedBox(width: 4),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  color: accentColor,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Flexible(
              child: Text(
                number,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: numberSize,
                  height: 1.15,
                  fontWeight: FontWeight.w500,
                  fontFeatures: RoutaTheme.tabular,
                  letterSpacing: -0.4,
                  color: valueColor,
                ),
              ),
            ),
            const SizedBox(width: 4),
            Text(
              unit,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: p.textSecondary,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _InlineMetric extends StatelessWidget {
  const _InlineMetric({
    required this.label,
    required this.value,
    this.alignEnd = false,
  });

  final String label;
  final String value;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      mainAxisAlignment:
          alignEnd ? MainAxisAlignment.end : MainAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 13.5, color: p.textSecondary),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
              fontFeatures: RoutaTheme.tabular,
              color: p.text,
            ),
          ),
        ),
      ],
    );
  }
}

/// Removes a leading regional-indicator flag emoji (e.g. `🇺🇸 colo3 tuic`
/// → `colo3 tuic`) so the node card never renders two identical flags side by
/// side when [_NodeAvatar] already shows the region flag.
String stripLeadingFlag(String name) {
  final trimmed = name.trim();
  final runes = trimmed.runes.toList();
  bool isRI(int r) => r >= 0x1F1E6 && r <= 0x1F1FF;
  if (runes.length >= 2 && isRI(runes[0]) && isRI(runes[1])) {
    final rest = String.fromCharCodes(runes.sublist(2)).trimLeft();
    if (rest.isNotEmpty) return rest;
  }
  return trimmed;
}

/// Splits a formatted byte rate into value and unit (`12.4`, `MB/s`).
({String number, String unit}) splitSpeedParts(int bytesPerSec) {
  final raw = formatBytes(bytesPerSec);
  final idx = raw.indexOf(' ');
  if (idx == -1) return (number: raw, unit: '/s');
  return (number: raw.substring(0, idx), unit: '${raw.substring(idx + 1)}/s');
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
