import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/l10n.dart';
import '../../app/state/app_controller.dart';
import '../../app/theme/routa_theme.dart';
import '../../app/widgets/add_subscription_sheet.dart';
import '../../app/widgets/import_helpers.dart';
import '../../app/widgets/network_check_dialog.dart';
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
  Timer? _memoryTimer;
  Duration _memoryInterval = const Duration(seconds: 30);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _checkClipboard();
      _syncMemorySampler(forceRefresh: true);
    });
  }

  @override
  void didUpdateWidget(covariant DashboardPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.active != widget.active) {
      _scheduleMemorySync(forceRefresh: widget.active);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkClipboard();
      _scheduleMemorySync(forceRefresh: true);
    }
  }

  @override
  void dispose() {
    _memoryTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _scheduleMemorySync({bool forceRefresh = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncMemorySampler(forceRefresh: forceRefresh);
    });
  }

  void _syncMemorySampler({bool forceRefresh = false}) {
    final state = ref.read(appControllerProvider);
    final route = ModalRoute.of(context);
    final routeCurrent = route?.isCurrent ?? true;
    final shouldRun = mounted &&
        widget.active &&
        state.appInForeground &&
        state.engineStatus == EngineStatus.connected &&
        routeCurrent;
    if (!shouldRun) {
      _memoryTimer?.cancel();
      _memoryTimer = null;
      return;
    }
    final interval = Duration(
      seconds: state.settings.powerSaver ? 60 : 30,
    );
    if (!forceRefresh &&
        _memoryTimer != null &&
        _memoryInterval == interval) {
      return;
    }
    _memoryInterval = interval;
    _memoryTimer?.cancel();
    unawaited(ref.read(appControllerProvider.notifier).refreshMemory());
    _memoryTimer = Timer.periodic(interval, (_) {
      if (!mounted) return;
      final current = ref.read(appControllerProvider);
      if (!widget.active ||
          !current.appInForeground ||
          current.engineStatus != EngineStatus.connected) {
        return;
      }
      final currentRoute = ModalRoute.of(context);
      if (currentRoute != null && !currentRoute.isCurrent) return;
      unawaited(ref.read(appControllerProvider.notifier).refreshMemory());
    });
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
    _scheduleMemorySync(forceRefresh: true);
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(
      appControllerProvider.select(
        (s) => s.engineStatus == EngineStatus.connected,
      ),
      (_, _) => _scheduleMemorySync(forceRefresh: true),
    );
    ref.listen<bool>(
      appControllerProvider.select((s) => s.appInForeground),
      (_, _) => _scheduleMemorySync(forceRefresh: true),
    );
    ref.listen<bool>(
      appControllerProvider.select((s) => s.settings.powerSaver),
      (_, _) => _scheduleMemorySync(forceRefresh: true),
    );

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

    final trafficCard = _TrafficCard(active: widget.active);
    final networkCard = const _NetworkCard();
    final metrics = _MetricsRow(
      active: widget.active,
      onOpenActivity: _openActivity,
    );
    final modeCard = const _ModeControlCard();
    final lineCard = _CurrentLineCard(onOpenProxies: widget.onOpenProxies);

    final header = <Widget>[
      const RoutaPageBar(title: 'Routa', height: 48),
      const SizedBox(height: 8),
      ...banners,
    ];

    if (!wide) {
      return LayoutBuilder(
        builder: (context, constraints) {
          final textScale = MediaQuery.textScalerOf(context).scale(1.0);
          final fillScreen =
              constraints.maxHeight >= 660 &&
              textScale < 1.3 &&
              hasNodes &&
              banners.isEmpty;
          final spacious = fillScreen && constraints.maxHeight >= 760;
          final cardGap = spacious ? 10.0 : 8.0;
          if (fillScreen) {
            return SizedBox(
              height: constraints.maxHeight,
              child: Padding(
                padding: EdgeInsets.fromLTRB(hPad, 6, hPad, 16),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 760),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ...header,
                        Expanded(
                          child: _TrafficCard(
                            active: widget.active,
                            expandChart: true,
                            spacious: spacious,
                          ),
                        ),
                        SizedBox(height: cardGap),
                        _NetworkCard(spacious: spacious),
                        SizedBox(height: cardGap),
                        _MetricsRow(
                          active: widget.active,
                          onOpenActivity: _openActivity,
                          spacious: spacious,
                        ),
                        SizedBox(height: cardGap),
                        modeCard,
                        const SizedBox(height: 6),
                        lineCard,
                        const SizedBox(height: 12),
                        const HomeVpnSwitch(),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(hPad, 6, hPad, 16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ...header,
                    if (!hasNodes) ...[
                      const _EmptyOnboardingCard(),
                      const SizedBox(height: 14),
                    ],
                    trafficCard,
                    const SizedBox(height: 8),
                    networkCard,
                    const SizedBox(height: 8),
                    metrics,
                    const SizedBox(height: 8),
                    modeCard,
                    const SizedBox(height: 6),
                    lineCard,
                    const SizedBox(height: 12),
                    const HomeVpnSwitch(),
                  ],
                ),
              ),
            ),
          );
        },
      );
    }

    final wideContent = <Widget>[
      ...header,
      if (!hasNodes) ...[
        const _EmptyOnboardingCard(),
        const SizedBox(height: 14),
      ],
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 6,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                trafficCard,
                const SizedBox(height: 8),
                networkCard,
              ],
            ),
          ),
          const SizedBox(width: 22),
          Expanded(
            flex: 5,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                metrics,
                const SizedBox(height: 8),
                modeCard,
                const SizedBox(height: 6),
                lineCard,
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 12),
      const HomeVpnSwitch(),
    ];

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(hPad, 6, hPad, 16),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1040),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: wideContent,
          ),
        ),
      ),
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

class _EmptyOnboardingCard extends ConsumerWidget {
  const _EmptyOnboardingCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final controller = ref.read(appControllerProvider.notifier);
    return RoutaCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: p.surfaceAlt,
                  borderRadius: BorderRadius.circular(RoutaTheme.radiusSm),
                ),
                child: Icon(
                  Icons.add_link_rounded,
                  size: 19,
                  color: p.textSecondary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.l10n.no_subscription_3e830d,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w500,
                        color: p.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      context.l10n.import_a_subscription_to_switch_line_0c05af,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: p.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              RoutaButton(
                label: context.l10n.import_subscription_9644e0,
                icon: Icons.add_link_rounded,
                compact: true,
                onPressed: () => showAddSubscriptionSheet(context),
              ),
              RoutaButton(
                label: context.l10n.demo_data_6a3ff2,
                variant: RoutaButtonVariant.tonal,
                compact: true,
                onPressed: controller.loadDemoData,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Read-only cards
// -----------------------------------------------------------------------------

class _TrafficCard extends ConsumerWidget {
  const _TrafficCard({
    required this.active,
    this.expandChart = false,
    this.spacious = false,
  });

  final bool active;
  final bool expandChart;
  final bool spacious;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final connected = ref.watch(
      appControllerProvider.select(
        (s) => s.engineStatus == EngineStatus.connected,
      ),
    );
    final snapshot = active
        ? ref.watch(
            telemetryProvider.select(
              (t) => (
                traffic: t.traffic,
                sessionDown: t.sessionDown,
                sessionUp: t.sessionUp,
              ),
            ),
          )
        : (() {
            final t = ref.read(telemetryProvider);
            return (
              traffic: t.traffic,
              sessionDown: t.sessionDown,
              sessionUp: t.sessionUp,
            );
          })();
    final down = snapshot.traffic.isEmpty ? 0 : snapshot.traffic.last.down;
    final up = snapshot.traffic.isEmpty ? 0 : snapshot.traffic.last.up;
    final downParts = splitSpeedParts(down);
    final upParts = splitSpeedParts(up);

    final chartWidget = ExcludeSemantics(
      child: RepaintBoundary(
        child: Container(
          decoration: BoxDecoration(
            color: p.surfaceAlt.withValues(alpha: p.isDark ? 0.45 : 0.65),
            borderRadius: BorderRadius.circular(RoutaTheme.radiusSm),
          ),
          clipBehavior: Clip.antiAlias,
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
    );

    return RoutaCard(
      padding: EdgeInsets.fromLTRB(
        14,
        spacious ? 14 : 10,
        14,
        spacious ? 12 : 10,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.show_chart_rounded,
                size: 16,
                color: p.textSecondary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  context.l10n.live_traffic_title_2f8a1c,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: p.text,
                  ),
                ),
              ),
              if (!connected)
                Text(
                  context.l10n.disconnected_2bdc29,
                  style: TextStyle(fontSize: 11.5, color: p.muted),
                ),
            ],
          ),
          SizedBox(height: spacious ? 12 : 8),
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
                  numberSize: spacious ? 25 : 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: _SpeedStat(
                  icon: Icons.arrow_upward_rounded,
                  label: context.l10n.upload_983a55,
                  number: upParts.number,
                  unit: upParts.unit,
                  accentColor: p.textSecondary,
                  valueColor: p.text,
                  numberSize: spacious ? 25 : 22,
                ),
              ),
            ],
          ),
          SizedBox(height: spacious ? 12 : 8),
          if (expandChart)
            Expanded(
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: chartWidget,
              ),
            )
          else
            SizedBox(height: 54, child: chartWidget),
          SizedBox(height: spacious ? 12 : 8),
          Divider(
            height: 1,
            color: p.border.withValues(alpha: p.isDark ? 0.6 : 0.65),
          ),
          SizedBox(height: spacious ? 10 : 6),
          Row(
            children: [
              _TrafficRing(
                down: snapshot.sessionDown,
                up: snapshot.sessionUp,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.l10n.session_383bf7,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: p.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 1),
                    Text(
                      '↓ ${formatBytes(snapshot.sessionDown)}  ↑ ${formatBytes(snapshot.sessionUp)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        fontFeatures: RoutaTheme.tabular,
                        color: p.text,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TrafficRing extends StatelessWidget {
  const _TrafficRing({required this.down, required this.up});

  final int down;
  final int up;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: SizedBox(
          width: 32,
          height: 32,
          child: CustomPaint(
            painter: _TrafficRingPainter(
              down: down,
              up: up,
              trackColor: p.surfaceAlt,
              downColor: p.accent,
              upColor: p.accent.withValues(alpha: 0.42),
            ),
          ),
        ),
      ),
    );
  }
}

class _TrafficRingPainter extends CustomPainter {
  const _TrafficRingPainter({
    required this.down,
    required this.up,
    required this.trackColor,
    required this.downColor,
    required this.upColor,
  });

  final int down;
  final int up;
  final Color trackColor;
  final Color downColor;
  final Color upColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 3.5;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final track = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, track);
    final total = down + up;
    if (total <= 0) return;
    var start = -math.pi / 2;
    final downSweep = math.pi * 2 * (down / total);
    if (down > 0) {
      final paint = Paint()
        ..color = downColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(rect, start, downSweep, false, paint);
      start += downSweep;
    }
    if (up > 0) {
      final paint = Paint()
        ..color = upColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(rect, start, math.pi * 2 * (up / total), false, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _TrafficRingPainter oldDelegate) {
    return oldDelegate.down != down ||
        oldDelegate.up != up ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.downColor != downColor ||
        oldDelegate.upColor != upColor;
  }
}

class _NetworkCard extends ConsumerStatefulWidget {
  const _NetworkCard({this.spacious = false});

  final bool spacious;

  @override
  ConsumerState<_NetworkCard> createState() => _NetworkCardState();
}

class _NetworkCardState extends ConsumerState<_NetworkCard> {
  bool _reveal = false;

  Future<void> _copyIp(String ip) async {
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
    final controller = ref.read(appControllerProvider.notifier);
    ref.listen<String>(
      appControllerProvider.select((s) => _fullExitIp(s.exitIp)),
      (previous, next) {
        if (previous != next && mounted && _reveal) {
          setState(() => _reveal = false);
        }
      },
    );
    final connected = ref.watch(
      appControllerProvider.select(
        (s) => s.engineStatus == EngineStatus.connected,
      ),
    );
    final exit = ref.watch(appControllerProvider.select((s) => s.exitIp));
    final checking = ref.watch(
      appControllerProvider.select((s) => s.checkingExitIp),
    );
    final hasExit = exit != null;
    final ip = _fullExitIp(exit);
    final masked = hasExit ? _maskExitIp(ip) : '';
    final ipLine = hasExit ? (_reveal ? ip : masked) : '';
    final country = exit?['country']?.toString() ?? '';
    final city = exit?['city']?.toString() ?? '';
    final isp = exit?['isp']?.toString() ?? '';
    final countryCode = exit?['countryCode']?.toString();
    final regionParts = [country, city, isp].where((e) => e.isNotEmpty).join(' · ');
    final flag = _flagEmoji(countryCode);
    final regionText = hasExit && (flag.isNotEmpty || regionParts.isNotEmpty)
        ? [if (flag.isNotEmpty) flag, if (regionParts.isNotEmpty) regionParts].join(' ')
        : '';

    return RoutaCard(
      padding: EdgeInsets.fromLTRB(
        14,
        widget.spacious ? 6 : 4,
        6,
        widget.spacious ? 12 : 8,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(
                Icons.explore_rounded,
                size: 17,
                color: p.textSecondary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  context.l10n.network_detection_title_7b3d4e,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w500,
                    color: p.text,
                  ),
                ),
              ),
              IconButton(
                tooltip: context.l10n.network_check_58441d,
                constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
                onPressed: () => showNetworkCheckPage(context),
                icon: Icon(
                  Icons.settings_rounded,
                  size: 19,
                  color: p.textSecondary,
                ),
              ),
            ],
          ),
          if (hasExit)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      button: true,
                      enabled: connected && !checking,
                      label: context.l10n.detect_exit_ip_b5fde7,
                      child: Tooltip(
                        message: context.l10n.detect_exit_ip_b5fde7,
                        excludeFromSemantics: true,
                        child: GestureDetector(
                          key: const ValueKey('network_exit_ip_area'),
                          behavior: HitTestBehavior.opaque,
                          onTap: checking || !connected
                              ? null
                              : () {
                                  hapticSelect();
                                  controller.detectExitIp();
                                },
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 44),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  if (checking) ...[
                                    SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 1.6,
                                        color: p.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                  ],
                                  Flexible(
                                    child: Text(
                                      ipLine,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: widget.spacious ? 21 : 19,
                                        height: 1.15,
                                        fontWeight: FontWeight.w600,
                                        fontFamily: RoutaTheme.monoFont,
                                        fontFeatures: RoutaTheme.tabular,
                                        color: p.text,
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
                  ),
                  if (ip.isNotEmpty) ...[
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
                      onTap: () => _copyIp(ip),
                    ),
                  ],
                ],
              ),
            )
          else
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Align(
                alignment: Alignment.centerLeft,
                child: !connected
                    ? Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.public_rounded,
                            size: 16,
                            color: p.muted,
                          ),
                          const SizedBox(width: 6),
                          Text(
                            context.l10n.disconnected_2bdc29,
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 13,
                              color: p.textSecondary,
                            ),
                          ),
                        ],
                      )
                    : Semantics(
                        button: true,
                        enabled: !checking,
                        label: checking
                            ? context.l10n.checking_exit_ip_7e3f1a
                            : context.l10n.detect_exit_ip_b5fde7,
                        child: Tooltip(
                          message: context.l10n.detect_exit_ip_b5fde7,
                          excludeFromSemantics: true,
                          child: GestureDetector(
                            key: const ValueKey('network_detect_exit_area'),
                            behavior: HitTestBehavior.opaque,
                            onTap: checking
                                ? null
                                : () {
                                    hapticSelect();
                                    controller.detectExitIp();
                                  },
                            child: ConstrainedBox(
                              constraints: const BoxConstraints(minHeight: 44),
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    if (checking)
                                      SizedBox(
                                        width: 14,
                                        height: 14,
                                        child: CircularProgressIndicator(
                                          strokeWidth: 1.6,
                                          color: p.accent,
                                        ),
                                      )
                                    else
                                      Icon(
                                        Icons.refresh_rounded,
                                        size: 16,
                                        color: p.accent,
                                      ),
                                    const SizedBox(width: 6),
                                    Text(
                                      checking
                                          ? context
                                                .l10n
                                                .checking_exit_ip_7e3f1a
                                          : context
                                                .l10n
                                                .detect_exit_ip_b5fde7,
                                      maxLines: 1,
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w500,
                                        color: p.accent,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
              ),
            ),
          if (hasExit && regionText.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(right: 6, top: 1),
              child: Text(
                regionText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 11.5, color: p.textSecondary),
              ),
            ),
        ],
      ),
    );
  }
}

class _MetricsRow extends StatelessWidget {
  const _MetricsRow({
    required this.active,
    required this.onOpenActivity,
    this.spacious = false,
  });

  final bool active;
  final VoidCallback onOpenActivity;
  final bool spacious;

  @override
  Widget build(BuildContext context) {
    final activeCard = _ActiveConnectionsCard(
      active: active,
      onOpenActivity: onOpenActivity,
      spacious: spacious,
    );
    final memoryCard = _MemoryCard(spacious: spacious);
    if (MediaQuery.sizeOf(context).width < 332 ||
        MediaQuery.textScalerOf(context).scale(1.0) >= 1.3) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          activeCard,
          const SizedBox(height: 12),
          memoryCard,
        ],
      );
    }
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: activeCard),
          const SizedBox(width: 12),
          Expanded(child: memoryCard),
        ],
      ),
    );
  }
}

class _ActiveConnectionsCard extends ConsumerWidget {
  const _ActiveConnectionsCard({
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
    final showEntry = ref.watch(
      appControllerProvider.select(
        (s) => s.settings.showActivityLogEntry,
      ),
    );
    final counts = active
        ? ref.watch(
            telemetryProvider.select((t) {
              var tcp = 0;
              var udp = 0;
              for (final c in t.connections) {
                if (c.network.toLowerCase() == 'udp') {
                  udp++;
                } else {
                  tcp++;
                }
              }
              return (total: t.connections.length, tcp: tcp, udp: udp);
            }),
          )
        : (() {
            final t = ref.read(telemetryProvider);
            var tcp = 0;
            var udp = 0;
            for (final c in t.connections) {
              if (c.network.toLowerCase() == 'udp') {
                udp++;
              } else {
                tcp++;
              }
            }
            return (total: t.connections.length, tcp: tcp, udp: udp);
          })();

    return RoutaCard(
      padding: EdgeInsets.all(spacious ? 14 : 11),
      onTap: showEntry ? onOpenActivity : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(
                Icons.hub_rounded,
                size: 16,
                color: p.textSecondary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  context.l10n.connections_eb1cec,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: p.text,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: spacious ? 14 : 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                connected ? '${counts.total}' : '--',
                maxLines: 1,
                style: TextStyle(
                  fontSize: spacious ? 26 : 23,
                  height: 1.1,
                  fontWeight: FontWeight.w500,
                  letterSpacing: -0.3,
                  fontFeatures: RoutaTheme.tabular,
                  color: p.text,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                connected
                    ? 'TCP ${counts.tcp} · UDP ${counts.udp}'
                    : context.l10n.disconnected_2bdc29,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: p.textSecondary),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MemoryCard extends ConsumerWidget {
  const _MemoryCard({this.spacious = false});

  final bool spacious;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final connected = ref.watch(
      appControllerProvider.select(
        (s) => s.engineStatus == EngineStatus.connected,
      ),
    );
    final memory = ref.watch(
      telemetryProvider.select(
        (t) => (
          core: t.coreMemoryBytes,
          total: t.processRssBytes,
        ),
      ),
    );
    final primaryBytes = memory.total ?? memory.core;
    final primary = _splitBytesParts(primaryBytes);
    final subtitle = !connected
        ? context.l10n.disconnected_2bdc29
        : memory.core != null
        ? '${context.l10n.core_heap_159dcd} ${formatBytes(memory.core!)}'
        : memory.total != null
        ? context.l10n.app_total_9f590f
        : '--';

    return RoutaCard(
      padding: EdgeInsets.all(spacious ? 14 : 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(
                Icons.memory_rounded,
                size: 16,
                color: p.textSecondary,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  context.l10n.memory_info_title_9c1e2d,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w500,
                    color: p.text,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: spacious ? 14 : 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Flexible(
                    child: Text(
                      primary?.number ?? '--',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: spacious ? 26 : 23,
                        height: 1.1,
                        fontWeight: FontWeight.w500,
                        letterSpacing: -0.3,
                        fontFeatures: RoutaTheme.tabular,
                        color: p.text,
                      ),
                    ),
                  ),
                  if (primary != null) ...[
                    const SizedBox(width: 4),
                    Text(
                      primary.unit,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: p.textSecondary,
                      ),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 12, color: p.textSecondary),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Bottom fixed action dock: current line -> mode -> VPN switch
// -----------------------------------------------------------------------------

class _ModeControlCard extends StatelessWidget {
  const _ModeControlCard();

  @override
  Widget build(BuildContext context) {
    return const RoutaCard(
      padding: EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      child: _DockModeBar(),
    );
  }
}

class _CurrentLineCard extends StatelessWidget {
  const _CurrentLineCard({required this.onOpenProxies});

  final VoidCallback onOpenProxies;

  @override
  Widget build(BuildContext context) {
    return RoutaCard(
      key: const ValueKey('home_line_card'),
      padding: const EdgeInsets.fromLTRB(10, 2, 10, 6),
      child: _LineSelector(onOpenProxies: onOpenProxies),
    );
  }
}

/// Floating VPN switch shown above the bottom navigation bar on the home tab.
///
/// The status area is read-only; only the compact action button on the right
/// toggles the connection so tapping the pill or its status text cannot
/// accidentally disconnect.
class HomeVpnSwitch extends ConsumerWidget {
  const HomeVpnSwitch({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = context.l10n;
    final p = context.palette;
    final controller = ref.read(appControllerProvider.notifier);
    final status = ref.watch(
      appControllerProvider.select((s) => s.engineStatus),
    );
    final nodeCount = ref.watch(
      appControllerProvider.select((s) => s.enabledNodes.length),
    );
    final connectedAt = ref.watch(
      appControllerProvider.select((s) => s.connectedAt),
    );
    final appInForeground = ref.watch(
      appControllerProvider.select((s) => s.appInForeground),
    );
    final powerSaver = ref.watch(
      appControllerProvider.select((s) => s.settings.powerSaver),
    );

    final connected = status == EngineStatus.connected;
    final connecting = status == EngineStatus.connecting;
    final disconnecting = status == EngineStatus.disconnecting;
    final busy = connecting || disconnecting;
    final hasNodes = nodeCount > 0;

    final title = switch (status) {
      EngineStatus.connected => l.connected_863545,
      EngineStatus.connecting => l.connecting_56d14c,
      EngineStatus.disconnecting => l.disconnecting_539b35,
      EngineStatus.error => l.error_f24e19,
      EngineStatus.disconnected => l.disconnected_2bdc29,
    };
    final actionLabel = switch (status) {
      EngineStatus.connected => l.disconnect_58cb3b,
      EngineStatus.connecting => l.cancel_connection_87feaa,
      EngineStatus.disconnecting => l.stopping_19f98f,
      EngineStatus.error || EngineStatus.disconnected => l.connect_5752f8,
    };
    final actionIcon = switch (status) {
      EngineStatus.connected => Icons.pause_rounded,
      EngineStatus.connecting => Icons.close_rounded,
      EngineStatus.disconnecting => Icons.stop_rounded,
      EngineStatus.error || EngineStatus.disconnected =>
        Icons.play_arrow_rounded,
    };
    final subtitle = !hasNodes && !connected && !busy
        ? l.no_subscription_3e830d
        : null;
    final enabled = switch (status) {
      EngineStatus.connected || EngineStatus.connecting => true,
      EngineStatus.disconnecting => false,
      EngineStatus.disconnected || EngineStatus.error => hasNodes,
    };

    final statusColor = switch (status) {
      EngineStatus.connected || EngineStatus.connecting => p.accent,
      EngineStatus.disconnecting => p.muted,
      EngineStatus.error => p.danger,
      EngineStatus.disconnected => hasNodes ? p.accent : p.muted,
    };
    final statusIcon = switch (status) {
      EngineStatus.connected => Icons.shield_rounded,
      EngineStatus.error => Icons.error_outline_rounded,
      EngineStatus.disconnected ||
      EngineStatus.connecting ||
      EngineStatus.disconnecting => Icons.shield_outlined,
    };
    final Color actionBackground;
    final Color actionForeground;
    if (!enabled) {
      actionBackground = p.surfaceAlt;
      actionForeground = p.muted;
    } else if (connected) {
      actionBackground = Color.alphaBlend(
        p.danger.withValues(alpha: p.isDark ? 0.22 : 0.14),
        p.surface,
      );
      actionForeground = p.danger;
    } else if (connecting) {
      actionBackground = p.accentSoft;
      actionForeground = p.accent;
    } else {
      actionBackground = p.accent;
      actionForeground = p.accentContrast;
    }

    final VoidCallback? onAction = !enabled
        ? null
        : () {
            hapticSelect();
            controller.toggleConnection();
          };
    return DecoratedBox(
      key: const ValueKey('home_vpn_capsule'),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(999),
        boxShadow: [
          BoxShadow(
            color: p.shadow.withValues(alpha: p.isDark ? 0.38 : 0.16),
            blurRadius: 18,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: p.surface,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 72),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  container: true,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 10, 10),
                    child: Row(
                      children: [
                        if (busy)
                          SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: statusColor,
                            ),
                          )
                        else
                          Icon(statusIcon, size: 24, color: statusColor),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 15.5,
                                  height: 1.18,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 0.1,
                                  color: p.text,
                                ),
                              ),
                              const SizedBox(height: 2),
                              if (connected)
                                FittedBox(
                                  fit: BoxFit.scaleDown,
                                  alignment: Alignment.centerLeft,
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        l.connected_for_bee746,
                                        maxLines: 1,
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          height: 1.2,
                                          color: p.muted,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      _LiveDurationText(
                                        connectedAt: connectedAt,
                                        running: appInForeground,
                                        color: p.textSecondary,
                                      ),
                                      if (powerSaver) ...[
                                        const SizedBox(width: 6),
                                        Text(
                                          '· ${l.power_saver_active_6d1e7f}',
                                          maxLines: 1,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            height: 1.2,
                                            color: p.muted,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                )
                              else if (subtitle != null)
                                Text(
                                  subtitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    height: 1.2,
                                    color: p.muted,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Tooltip(
                  message: actionLabel,
                  excludeFromSemantics: true,
                  child: Semantics(
                    button: true,
                    enabled: enabled,
                    label: actionLabel,
                    excludeSemantics: true,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints.tightFor(
                        width: 48,
                        height: 48,
                      ),
                      child: Material(
                        color: actionBackground,
                        shape: const CircleBorder(),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: onAction,
                          customBorder: const CircleBorder(),
                          child: Icon(
                            actionIcon,
                            size: 24,
                            color: actionForeground,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LineSelector extends ConsumerWidget {
  const _LineSelector({required this.onOpenProxies});

  final VoidCallback onOpenProxies;

  String _sourceLabel(
    BuildContext context,
    AppState state,
    String? selectedTag,
    ProxyNode? activeNode,
  ) {
    final l = context.l10n;
    final isZh = context.isZh;
    final scope = state.settings.selectedScope.trim();
    if (scope.startsWith('sub:')) {
      final id = scope.substring('sub:'.length);
      final sub = state.subscriptions.where((s) => s.id == id).firstOrNull;
      if (sub != null) return sub.name;
    }
    if (scope.startsWith('grp:')) {
      final id = scope.substring('grp:'.length);
      final group = state.groupById(id);
      if (group != null) return group.name;
    }
    if (selectedTag == null ||
        selectedTag == SingboxConfigCompiler.autoTag) {
      return l.choose_subscription_or_group_8a4f1c;
    }
    if (selectedTag.startsWith('group-')) {
      final id = selectedTag.substring('group-'.length);
      return state.groupById(id)?.name ?? l.group_d22ea7;
    }
    if (selectedTag.startsWith('region-')) {
      return Regions.byCode(selectedTag.substring('region-'.length))
          .label(isZh);
    }
    final nodeTag = activeNode?.tag ?? selectedTag;
    for (final sub in state.subscriptions) {
      if (sub.nodes.any((n) => n.tag == nodeTag)) return sub.name;
    }
    if (activeNode != null) {
      for (final group in state.customGroups) {
        if (group.resolveMembers(state.enabledNodes).contains(activeNode.tag)) {
          return group.name;
        }
      }
    }
    return l.manual_nodes_6fa609;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final controller = ref.read(appControllerProvider.notifier);
    final state = ref.watch(appControllerProvider);
    final connected = state.engineStatus == EngineStatus.connected;
    final directMode = state.settings.proxyMode == ProxyMode.direct;
    final node = state.activeNode;
    final nodeCount = state.enabledNodes.length;
    final selectedTag = state.settings.selectedNodeTag;
    final latency = node == null ? null : state.latencies[node.tag];
    final tested = node != null && state.latencies.containsKey(node.tag);
    final timedOut = tested && latency == null;
    final source = nodeCount == 0
        ? context.l10n.no_subscription_3e830d
        : _sourceLabel(context, state, selectedTag, node);
    final latencyColorValue = timedOut
        ? p.danger
        : latencyColor(context, latency);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(RoutaTheme.radiusSm),
        onTap: () {
          if (nodeCount == 0) {
            showAddSubscriptionSheet(context);
          } else {
            onOpenProxies();
          }
        },
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(6, 2, 2, 2),
            child: Row(
              children: [
                _LineAvatar(node: node, connected: connected && !directMode),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        source,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: p.text,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        children: [
                          if (node != null)
                            Flexible(
                              child: Text(
                                '${stripLeadingFlag(node.name)} · ${node.displayBadge()}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: p.textSecondary,
                                ),
                              ),
                            )
                          else
                            Flexible(
                              child: Text(
                                context.l10n
                                    .import_a_subscription_to_switch_line_0c05af,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: p.textSecondary,
                                ),
                              ),
                            ),
                          if (node != null && tested && !directMode) ...[
                            const SizedBox(width: 6),
                            Text(
                              latency == null ? context.l10n.to_333f36 : '${latency}ms',
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w600,
                                fontFamily: RoutaTheme.monoFont,
                                fontFeatures: RoutaTheme.tabular,
                                color: latencyColorValue,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
                if (node != null) ...[
                  const SizedBox(width: 2),
                  LatencyProbeButton(
                    tooltip: connected
                        ? context.l10n.test_delay_0289c8
                        : context.l10n.connect_first_to_test_latency_2a9c04,
                    onTest: connected
                        ? () async {
                            await controller.testNodeDelay(node.tag);
                          }
                        : null,
                  ),
                ],
                const SizedBox(width: 2),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: p.muted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LineAvatar extends StatelessWidget {
  const _LineAvatar({required this.node, required this.connected});

  final ProxyNode? node;
  final bool connected;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final flag = node == null ? '' : (_regionFlags[node!.region.code] ?? '');
    return Container(
      width: 34,
      height: 34,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(RoutaTheme.radiusSm),
      ),
      child: flag.isNotEmpty
          ? Text(flag, style: const TextStyle(fontSize: 18))
          : Icon(
              Icons.hub_rounded,
              size: 18,
              color: connected ? p.accent : p.textSecondary,
            ),
    );
  }
}

class _DockModeBar extends ConsumerWidget {
  const _DockModeBar();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final controller = ref.read(appControllerProvider.notifier);
    final mode = ref.watch(
      appControllerProvider.select((s) => s.settings.proxyMode),
    );
    return RoutaSegmented<ProxyMode>(
      value: mode,
      onChanged: controller.setProxyMode,
      height: 40,
      fontSize: 13,
      options: [
        (ProxyMode.rule, context.l10n.auto_214d40),
        (ProxyMode.global, context.l10n.global_5075eb),
        (ProxyMode.direct, context.l10n.direct_70d485),
      ],
    );
  }
}

class _LiveDurationText extends StatefulWidget {
  const _LiveDurationText({
    required this.connectedAt,
    required this.running,
    required this.color,
  });

  final DateTime? connectedAt;
  final bool running;
  final Color color;

  @override
  State<_LiveDurationText> createState() => _LiveDurationTextState();
}

class _LiveDurationTextState extends State<_LiveDurationText> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _syncTimer();
  }

  @override
  void didUpdateWidget(covariant _LiveDurationText oldWidget) {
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
    final connectedAt = widget.connectedAt;
    final duration = connectedAt == null
        ? null
        : DateTime.now().difference(connectedAt);
    return Text(
      duration == null ? '--:--:--' : formatDurationHms(duration),
      maxLines: 1,
      style: TextStyle(
        fontSize: 11.5,
        height: 1.2,
        fontWeight: FontWeight.w600,
        fontFeatures: RoutaTheme.tabular,
        color: widget.color,
      ),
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
              color: p.isDark
                  ? p.text.withValues(alpha: 0.86)
                  : p.textSecondary,
            ),
          ),
        ),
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
      final baselineY = size.height >= 40 ? size.height - 10 : midY;
      final line = Paint()
        ..color = color.withValues(alpha: 0.28)
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(
        Offset(6, baselineY),
        Offset(size.width - 6, baselineY),
        line,
      );
      return;
    }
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
                  fontSize: 12,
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

// -----------------------------------------------------------------------------
// Top-level helpers kept for unit tests and other surfaces
// -----------------------------------------------------------------------------

const int kHighLatencyWarningMs = 200;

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

/// Removes a leading regional-indicator flag emoji (e.g. `🇺🇸 colo3 tuic`
/// → `colo3 tuic`) so the line selector never renders two identical flags
/// side by side when the avatar already shows the region flag.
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

({String number, String unit})? _splitBytesParts(int? bytes) {
  if (bytes == null) return null;
  final raw = formatBytes(bytes);
  final idx = raw.indexOf(' ');
  if (idx == -1) return (number: raw, unit: 'B');
  return (
    number: raw.substring(0, idx),
    unit: raw.substring(idx + 1),
  );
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
