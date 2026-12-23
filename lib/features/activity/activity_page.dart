import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/l10n.dart';
import '../../app/state/app_controller.dart';
import '../../app/theme/routa_theme.dart';
import '../../app/widgets/dialogs.dart';
import '../../app/widgets/routa_widgets.dart';
import '../../app/widgets/scene_icon.dart';
import '../../core/engine/clash_api.dart';
import '../../core/engine/android_vpn_channel.dart';
import '../../core/engine/engine_service.dart';
import '../../core/models/routing.dart';
import '../../core/utils/local_dialog.dart';

class ActivityPage extends ConsumerStatefulWidget {
  const ActivityPage({super.key, this.active = true, this.embedded = false});
  final bool active;
  final bool embedded;

  @override
  ConsumerState<ActivityPage> createState() => _ActivityPageState();
}

class _ActivityPageState extends ConsumerState<ActivityPage> {
  int _tab = 0;
  final _connSearchCtrl = TextEditingController();
  final _logSearchCtrl = TextEditingController();
  String _connQuery = '';
  String _logQuery = '';
  String _level = 'all';
  bool _paused = false;
  bool _showHistory = false;
  List<ConnectionInfo> _frozenConnections = const [];
  bool _wasVisible = true;
  int? _androidSdk;

  @override
  void initState() {
    super.initState();
    if (Platform.isAndroid) {
      AndroidVpnChannel.getSdkInt().then((sdk) {
        if (mounted) setState(() => _androidSdk = sdk);
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final visible = TickerMode.valuesOf(context).enabled;
    if (!visible && _wasVisible) {
      // Leaving the Activity page (or backgrounding) resets verbose log
      // streaming back to the battery-friendly Warn level and unfreezes the
      // connection list so stale entries never linger.
      final controller = ref.read(appControllerProvider.notifier);
      if (ref.read(appControllerProvider).logLevel != 'warn') {
        controller.setLogLevel('warn');
      }
      _paused = false;
      _frozenConnections = const [];
    }
    _wasVisible = visible;
  }

  @override
  void dispose() {
    _connSearchCtrl.dispose();
    _logSearchCtrl.dispose();
    super.dispose();
  }

  Future<void> _copyLogs(List<LogEntry> logs) async {
    final text = logs
        .map(
          (e) =>
              '[${_fmtTime(e.time)}] [${e.level.toUpperCase()}] [${e.source}] ${e.message}',
        )
        .join('\n');
    await Clipboard.setData(ClipboardData(text: text));
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            trArgs('已复制 {0} 条日志', 'Copied {0} lines', [logs.length]),
          ),
        ),
      );
    }
  }

  Future<void> _exportLogs(AppState state, List<LogEntry> logs) async {
    final text = _buildLogReport(context, state, logs);
    final now = DateTime.now();
    final name =
        'routa-logs-${now.year}${now.month.toString().padLeft(2, '0')}${now.day.toString().padLeft(2, '0')}-${now.hour.toString().padLeft(2, '0')}${now.minute.toString().padLeft(2, '0')}.txt';
    final saved = await LocalDialog.saveTextFile(
      suggestedName: name,
      content: text,
      title: tr('导出日志', 'Export logs'),
    );
    if (mounted && saved != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(trArgs('已导出：{0}', 'Exported: {0}', [saved]))),
      );
    }
  }

  List<LogEntry> _filteredLogs(List<LogEntry> logs) {
    final q = _logQuery.trim().toLowerCase();
    return logs.where((entry) {
      if (_level != 'all' && entry.level != _level) return false;
      if (q.isEmpty) return true;
      return entry.message.toLowerCase().contains(q) ||
          entry.source.toLowerCase().contains(q);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appControllerProvider);
    final telemetry = widget.active
        ? ref.watch(telemetryProvider)
        : ref.read(telemetryProvider);
    final controller = ref.read(appControllerProvider.notifier);
    final p = context.palette;
    final isZh = context.isZh;
    final wide = MediaQuery.sizeOf(context).width >= 960;
    final hPad = wide ? 32.0 : 16.0;
    final connected = state.engineStatus == EngineStatus.connected;
    final visibleLogs = _tab == 1
        ? _filteredLogs(telemetry.logs)
        : const <LogEntry>[];
    ref.listen<EngineStatus>(
      appControllerProvider.select((s) => s.engineStatus),
      (previous, next) {
        if (next != EngineStatus.connected && _paused && mounted) {
          setState(() {
            _paused = false;
            _frozenConnections = const [];
          });
        }
      },
    );

    final actions = _tab == 0
        ? [
            IconButton(
              tooltip: _paused ? (tr('继续刷新', 'Resume')) : (tr('暂停刷新', 'Pause')),
              onPressed: () {
                hapticSelect();
                setState(() {
                  _paused = !_paused;
                  if (_paused) {
                    _frozenConnections = List<ConnectionInfo>.of(
                      telemetry.connections,
                    );
                  }
                });
              },
              icon: Icon(
                _paused
                    ? Icons.play_circle_outline_rounded
                    : Icons.pause_circle_outline_rounded,
                size: 21,
                color: _paused ? p.accent : p.textSecondary,
              ),
            ),
            if (connected && telemetry.connections.isNotEmpty)
              IconButton(
                tooltip: tr('断开全部', 'Close all'),
                onPressed: controller.closeAllConnections,
                icon: Icon(Icons.link_off_rounded, size: 21, color: p.danger),
              ),
          ]
        : [
            IconButton(
              tooltip: tr('复制', 'Copy'),
              onPressed: visibleLogs.isEmpty
                  ? null
                  : () => _copyLogs(visibleLogs),
              icon: Icon(Icons.copy_rounded, size: 19, color: p.textSecondary),
            ),
            IconButton(
              tooltip: tr('导出', 'Export'),
              onPressed: visibleLogs.isEmpty
                  ? null
                  : () => _exportLogs(state, visibleLogs),
              icon: Icon(
                Icons.file_download_outlined,
                size: 20,
                color: p.textSecondary,
              ),
            ),
            IconButton(
              tooltip: tr('清空', 'Clear'),
              onPressed: telemetry.logs.isEmpty ? null : controller.clearLogs,
              icon: Icon(
                Icons.delete_sweep_outlined,
                size: 20,
                color: p.textSecondary,
              ),
            ),
          ];
    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            hPad,
            widget.embedded ? 0 : (wide ? 14 : 6),
            hPad,
            0,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!widget.embedded)
                    RoutaPageBar(
                      leading: Navigator.of(context).canPop()
                          ? IconButton(
                              tooltip: MaterialLocalizations.of(context)
                                  .backButtonTooltip,
                              onPressed: () => Navigator.of(context).maybePop(),
                              icon: Icon(
                                Icons.arrow_back_rounded,
                                color: p.text,
                              ),
                            )
                          : null,
                      title: tr('活动与日志', 'Activity & logs'),
                      actions: actions,
                    )
                  else
                    Align(
                      alignment: Alignment.centerRight,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: actions,
                      ),
                    ),
                  const SizedBox(height: 4),
                  _FullTabBar(
                    index: _tab,
                    onChanged: (i) => setState(() => _tab = i),
                    labels: [
                      trArgs('连接 ({0})', 'Connections ({0})', [
                        telemetry.connections.length,
                      ]),
                      trArgs('日志 ({0})', 'Logs ({0})', [telemetry.logs.length]),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Expanded(
                    child: _tab == 0
                        ? _buildConnections(
                            context,
                            telemetry,
                            controller,
                            connected,
                            isZh,
                            p,
                          )
                        : _buildLogs(
                            context,
                            state,
                            controller,
                            visibleLogs,
                            isZh,
                            p,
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

  Widget _buildConnections(
    BuildContext context,
    TelemetryState telemetry,
    AppController controller,
    bool connected,
    bool isZh,
    RoutaPalette p,
  ) {
    final q = _connQuery.trim().toLowerCase();
    bool matches(ConnectionInfo c) {
      if (q.isEmpty) return true;
      return c.target.toLowerCase().contains(q) ||
          c.processLabel.toLowerCase().contains(q) ||
          c.rule.toLowerCase().contains(q) ||
          c.rulePayload.toLowerCase().contains(q) ||
          c.node.toLowerCase().contains(q);
    }

    final activeSource = _paused ? _frozenConnections : telemetry.connections;
    final activeList = activeSource.where(matches).toList();
    final historyList = telemetry.connectionHistory
        .where((h) => matches(h.info))
        .toList();
    final total = _showHistory
        ? telemetry.connectionHistory.length
        : activeSource.length;
    final latestConnections = telemetry.connections;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: _SubTabBar(
                labels: [
                  trArgs('活跃 ({0})', 'Active ({0})', [
                    latestConnections.length,
                  ]),
                  trArgs('最近历史 ({0})', 'History ({0})', [
                    telemetry.connectionHistory.length,
                  ]),
                ],
                index: _showHistory ? 1 : 0,
                onChanged: (i) => setState(() => _showHistory = i == 1),
              ),
            ),
            if (_showHistory && telemetry.connectionHistory.isNotEmpty) ...[
              const SizedBox(width: 6),
              IconButton(
                tooltip: tr('清空历史', 'Clear history'),
                visualDensity: VisualDensity.compact,
                onPressed: controller.clearConnectionHistory,
                icon: Icon(
                  Icons.delete_sweep_outlined,
                  size: 19,
                  color: p.textSecondary,
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _connSearchCtrl,
          onChanged: (v) => setState(() => _connQuery = v),
          decoration: InputDecoration(
            hintText: tr('筛选域名 / 规则 / 节点', 'Filter host / rule / node'),
            prefixIcon: Icon(Icons.search_rounded, size: 18, color: p.muted),
            suffixIcon: _connQuery.isEmpty
                ? null
                : IconButton(
                    icon: Icon(Icons.close_rounded, size: 16, color: p.muted),
                    onPressed: () {
                      _connSearchCtrl.clear();
                      setState(() => _connQuery = '');
                    },
                  ),
          ),
        ),
        if (_paused && !_showHistory) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(
                Icons.pause_circle_outline_rounded,
                size: 14,
                color: p.accent,
              ),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  tr('已暂停刷新，列表不会自动变化', 'Refresh paused — the list is frozen'),
                  style: TextStyle(
                    fontSize: 11.5,
                    color: p.accent,
                    fontWeight: FontWeight.w600,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 8),
        Expanded(
          child: total == 0
              ? Center(
                  child: EmptyState(
                    compact: true,
                    icon: _showHistory
                        ? Icons.history_rounded
                        : (connected
                              ? Icons.hourglass_empty_rounded
                              : Icons.power_off_rounded),
                    title: _showHistory
                        ? (tr('暂无历史连接', 'No connection history'))
                        : (connected
                              ? (tr('暂无活跃连接', 'No connections'))
                              : (tr('未连接', 'Disconnected'))),
                    description: _showHistory
                        ? (tr(
                            '已关闭的连接会保留最近 200 条，可随时补建分流规则',
                            'The last 200 closed connections stay here for quick rules',
                          ))
                        : '',
                  ),
                )
              : _showHistory
              ? (historyList.isEmpty
                    ? Center(
                        child: EmptyState(
                          compact: true,
                          icon: Icons.search_off_rounded,
                          title: tr('无匹配历史', 'No matching history'),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.only(bottom: 24),
                        itemCount: historyList.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 7),
                        itemBuilder: (context, index) {
                          final entry = historyList[index];
                          return _ConnectionTile(
                            connection: entry.info,
                            closedAt: entry.closedAt,
                            onTap: () => _showConnectionActions(
                              context,
                              entry.info,
                              _androidSdk,
                            ),
                          );
                        },
                      ))
              : (activeList.isEmpty
                    ? Center(
                        child: EmptyState(
                          compact: true,
                          icon: Icons.search_off_rounded,
                          title: tr('无匹配连接', 'No matches'),
                        ),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.only(bottom: 24),
                        itemCount: activeList.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 7),
                        itemBuilder: (context, index) => _ConnectionTile(
                          connection: activeList[index],
                          onClose: () {
                            controller.closeConnection(activeList[index].id);
                            if (_paused) {
                              setState(() {
                                _frozenConnections = _frozenConnections
                                    .where((c) => c.id != activeList[index].id)
                                    .toList();
                              });
                            }
                          },
                          onTap: () => _showConnectionActions(
                            context,
                            activeList[index],
                            _androidSdk,
                          ),
                        ),
                      )),
        ),
      ],
    );
  }

  Future<void> _showConnectionActions(
    BuildContext context,
    ConnectionInfo c,
    int? androidSdk,
  ) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      constraints: const BoxConstraints(maxWidth: 520),
      builder: (_) =>
          _ConnectionActionsSheet(connection: c, androidSdk: androidSdk),
    );
  }

  Widget _buildLogs(
    BuildContext context,
    AppState state,
    AppController controller,
    List<LogEntry> logs,
    bool isZh,
    RoutaPalette p,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              tr('内核日志级别', 'Core log level'),
              style: TextStyle(
                fontSize: 11.5,
                color: p.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: _LogLevelChips(
                  level: state.logLevel,
                  onChanged: (v) {
                    hapticSelect();
                    controller.setLogLevel(v);
                  },
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        TextField(
          controller: _logSearchCtrl,
          onChanged: (v) => setState(() => _logQuery = v),
          decoration: InputDecoration(
            hintText: tr('搜索日志', 'Search logs'),
            prefixIcon: Icon(Icons.search_rounded, size: 18, color: p.muted),
            suffixIcon: _logQuery.isEmpty
                ? null
                : IconButton(
                    icon: Icon(Icons.close_rounded, size: 16, color: p.muted),
                    onPressed: () {
                      _logSearchCtrl.clear();
                      setState(() => _logQuery = '');
                    },
                  ),
          ),
        ),
        const SizedBox(height: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: _LevelFilter(
            level: _level,
            onChanged: (v) => setState(() => _level = v),
            isZh: isZh,
          ),
        ),
        const SizedBox(height: 10),
        Expanded(
          child: RoutaCard(
            padding: const EdgeInsets.fromLTRB(10, 8, 10, 8),
            color: p.isDark ? const Color(0xFF0B0E12) : p.surfaceAlt,
            child: logs.isEmpty
                ? Center(
                    child: EmptyState(
                      compact: true,
                      icon: Icons.terminal_rounded,
                      title: tr('暂无日志', 'No logs'),
                    ),
                  )
                : ListView.builder(
                    reverse: true,
                    padding: const EdgeInsets.only(bottom: 4),
                    itemCount: logs.length,
                    itemBuilder: (context, index) =>
                        _LogRow(entry: logs[logs.length - 1 - index]),
                  ),
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  String _buildLogReport(
    BuildContext context,
    AppState state,
    List<LogEntry> logs,
  ) {
    final buffer = StringBuffer()
      ..writeln('Routa diagnostics')
      ..writeln('time: ${DateTime.now().toIso8601String()}')
      ..writeln(
        'core: ${state.corePath ?? 'bundled/missing'} (${state.coreVersion ?? 'unknown'})',
      )
      ..writeln('status: ${state.engineStatus.name}')
      ..writeln(
        'nodes: ${state.enabledNodes.length}, subs: ${state.subscriptions.length}',
      )
      ..writeln(
        'mode: ${state.settings.proxyMode.name}, tun: ${state.settings.tunEnabled}',
      )
      ..writeln('--- logs (${logs.length}) ---');
    for (final e in logs) {
      buffer.writeln(
        '[${e.time.toIso8601String()}] [${e.level.toUpperCase()}] [${e.source}] ${e.message}',
      );
    }
    return buffer.toString();
  }
}

String _fmtTime(DateTime t) =>
    '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}:${t.second.toString().padLeft(2, '0')}';

class _FullTabBar extends StatelessWidget {
  const _FullTabBar({
    required this.index,
    required this.onChanged,
    required this.labels,
  });
  final int index;
  final ValueChanged<int> onChanged;
  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<int>(
      segments: [
        for (var i = 0; i < labels.length; i++)
          ButtonSegment<int>(
            value: i,
            label: Text(
              labels[i],
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      selected: {index},
      showSelectedIcon: false,
      expandedInsets: EdgeInsets.zero,
      onSelectionChanged: (selection) {
        if (selection.isEmpty) return;
        final next = selection.first;
        if (next == index) return;
        hapticSelect();
        onChanged(next);
      },
      style: const ButtonStyle(
        padding: WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 8, vertical: 9),
        ),
        textStyle: WidgetStatePropertyAll(
          TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

class _LevelFilter extends StatelessWidget {
  const _LevelFilter({
    required this.level,
    required this.onChanged,
    required this.isZh,
  });
  final String level;
  final ValueChanged<String> onChanged;
  final bool isZh;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final levels = [
      ('all', tr('全部', 'All')),
      ('info', 'Info'),
      ('warning', 'Warn'),
      ('error', 'Error'),
    ];
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final item in levels) ...[
          ChoiceChip(
            selected: level == item.$1,
            onSelected: (_) => onChanged(item.$1),
            showCheckmark: false,
            label: Text(item.$2),
            labelStyle: TextStyle(
              fontSize: 12,
              fontWeight: level == item.$1 ? FontWeight.w700 : FontWeight.w500,
              color: level == item.$1 ? p.accent : p.textSecondary,
            ),
            backgroundColor: p.surface,
            selectedColor: p.accentSoft,
            side: BorderSide(
              color: level == item.$1
                  ? p.accent.withValues(alpha: 0.45)
                  : p.border,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(RoutaTheme.radiusSm),
            ),
            visualDensity: const VisualDensity(horizontal: -2, vertical: -2),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          if (item.$1 != 'error') const SizedBox(width: 6),
        ],
      ],
    );
  }
}

class _ConnectionTile extends StatelessWidget {
  const _ConnectionTile({
    required this.connection,
    this.onClose,
    required this.onTap,
    this.closedAt,
  });
  final ConnectionInfo connection;
  final VoidCallback? onClose;
  final VoidCallback onTap;
  final DateTime? closedAt;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final c = connection;
    final elapsed = DateTime.now().difference(c.start);
    return RoutaCard(
      padding: const EdgeInsets.fromLTRB(16, 14, 10, 14),
      onTap: onTap,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        c.destinationPort > 0
                            ? '${c.target}:${c.destinationPort}'
                            : c.target,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      closedAt == null
                          ? formatDuration(elapsed)
                          : '${context.tr('关闭于', 'closed')} ${_fmtTime(closedAt!)}',
                      style: TextStyle(
                        fontSize: 11,
                        color: p.muted,
                        fontFamily: RoutaTheme.monoFont,
                        fontFeatures: RoutaTheme.tabular,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                Wrap(
                  spacing: 5,
                  runSpacing: 4,
                  children: [
                    if (c.processLabel.isNotEmpty)
                      RoutaPill(
                        label: c.processLabel,
                        color: p.textSecondary,
                        fontSize: 10,
                        maxWidth: 130,
                      ),
                    if (c.network.isNotEmpty)
                      RoutaPill(
                        label: c.network.toUpperCase(),
                        color: p.muted,
                        mono: true,
                        fontSize: 9.5,
                      ),
                    if (c.rule.isNotEmpty)
                      RoutaPill(
                        label: c.rulePayload.isNotEmpty
                            ? '${c.rule} · ${c.rulePayload}'
                            : c.rule,
                        color: p.accent,
                        fontSize: 10,
                        maxWidth: 160,
                      ),
                    if (c.node.isNotEmpty)
                      RoutaPill(
                        label: c.node,
                        color: p.textSecondary,
                        fontSize: 10,
                        maxWidth: 140,
                      ),
                  ],
                ),
                const SizedBox(height: 5),
                Text(
                  '↓ ${formatBytes(c.download)}   ↑ ${formatBytes(c.upload)}',
                  style: TextStyle(
                    fontSize: 11,
                    color: p.muted,
                    fontFamily: RoutaTheme.monoFont,
                    fontFeatures: RoutaTheme.tabular,
                  ),
                ),
              ],
            ),
          ),
          if (onClose != null)
            IconButton(
              tooltip: context.tr('断开', 'Close'),
              visualDensity: VisualDensity.compact,
              onPressed: onClose,
              icon: Icon(Icons.close_rounded, size: 17, color: p.muted),
            )
          else
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: Icon(
                Icons.chevron_right_rounded,
                size: 18,
                color: p.muted,
              ),
            ),
        ],
      ),
    );
  }
}

class _ConnectionActionsSheet extends ConsumerWidget {
  const _ConnectionActionsSheet({required this.connection, this.androidSdk});
  final ConnectionInfo connection;
  final int? androidSdk;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appControllerProvider);
    final controller = ref.read(appControllerProvider.notifier);
    final p = context.palette;
    final isZh = context.isZh;
    final c = connection;
    final host = c.host.isNotEmpty ? c.host : c.destinationIp;

    Widget action(
      IconData icon,
      Color color,
      String title,
      VoidCallback onTap,
    ) {
      return Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Material(
          color: p.surfaceAlt,
          borderRadius: BorderRadius.circular(RoutaTheme.radiusMd),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              Navigator.of(context).pop();
              onTap();
            },
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              child: Row(
                children: [
                  Icon(icon, size: 18, color: color),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 13.5,
                      ),
                    ),
                  ),
                  Icon(Icons.add_rounded, size: 17, color: p.muted),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        18 + MediaQuery.of(context).viewPadding.bottom,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr('快捷分流', 'Quick rule'),
                        style: context.texts.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        host.isEmpty
                            ? '—'
                            : '$host${c.destinationPort > 0 ? ':${c.destinationPort}' : ''}',
                        style: TextStyle(
                          fontFamily: RoutaTheme.monoFont,
                          fontSize: 12,
                          color: p.muted,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close_rounded, color: p.muted),
                ),
              ],
            ),
            const SizedBox(height: 10),
            action(
              Icons.link_off_rounded,
              p.success,
              tr('始终直连', 'Always direct'),
              () => controller.addRuleForConnection(
                c,
                const RouteTarget(TargetKind.direct),
              ),
            ),
            action(
              Icons.shield_outlined,
              p.accent,
              tr('始终代理', 'Always proxy'),
              () => controller.addRuleForConnection(
                c,
                const RouteTarget(TargetKind.proxy),
              ),
            ),
            action(
              Icons.auto_awesome_rounded,
              p.accent,
              tr('自动优选', 'Auto select'),
              () => controller.addRuleForConnection(
                c,
                const RouteTarget(TargetKind.auto),
              ),
            ),
            action(
              Icons.block_rounded,
              p.danger,
              tr('始终拦截', 'Always reject'),
              () => controller.addRuleForConnection(
                c,
                const RouteTarget(TargetKind.reject),
              ),
            ),
            _TargetPickerAction(
              icon: Icons.alt_route_rounded,
              title: tr('选择指定节点 / 节点组…', 'Choose node / group…'),
              onPicked: (target) {
                controller.addRuleForConnection(c, target);
                Navigator.of(context).pop();
              },
            ),
            if (Platform.isAndroid &&
                c.process.isNotEmpty &&
                (androidSdk == null || androidSdk! >= 29))
              _TargetPickerAction(
                icon: Icons.apps_rounded,
                title: trArgs('按应用分流：{0}…', 'Per-app rule: {0}…', [
                  c.processLabel,
                ]),
                onPicked: (target) {
                  controller.upsertAppRule(
                    identifier: c.process,
                    target: target,
                    kind: MatchKind.packageName,
                    note: c.processLabel,
                  );
                  Navigator.of(context).pop();
                },
              ),
            if (state.scenes.isNotEmpty) ...[
              const SizedBox(height: 10),
              Text(
                tr('归入场景', 'Add to scene'),
                style: TextStyle(
                  fontSize: 12,
                  color: p.muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 7,
                runSpacing: 7,
                children: [
                  for (final scene in state.scenes)
                    InkWell(
                      borderRadius: BorderRadius.circular(RoutaTheme.radiusSm),
                      onTap: () {
                        Navigator.of(context).pop();
                        controller.addMatcherToScene(scene.id, c);
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 7,
                        ),
                        decoration: BoxDecoration(
                          color: p.surfaceAlt,
                          borderRadius: BorderRadius.circular(
                            RoutaTheme.radiusSm,
                          ),
                          border: Border.all(color: p.border),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            SceneIcon(scene: scene, size: 26),
                            const SizedBox(width: 6),
                            Text(
                              scene.title(isZh),
                              style: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _LogRow extends StatelessWidget {
  const _LogRow({required this.entry});
  final LogEntry entry;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = switch (entry.level) {
      'error' => p.danger,
      'warning' => p.warning,
      'debug' => p.muted,
      _ => p.textSecondary,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2.5, horizontal: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _fmtTime(entry.time),
            style: TextStyle(
              fontSize: 10.5,
              color: p.muted,
              fontFamily: RoutaTheme.monoFont,
              fontFeatures: RoutaTheme.tabular,
              height: 1.45,
            ),
          ),
          const SizedBox(width: 6),
          Container(
            width: 38,
            padding: const EdgeInsets.symmetric(vertical: 1),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(RoutaTheme.radiusXs),
            ),
            child: Text(
              entry.level == 'warning' ? 'WARN' : entry.level.toUpperCase(),
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: SelectableText(
              entry.message,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.45,
                color: entry.level == 'error' || entry.level == 'warning'
                    ? color
                    : p.text,
                fontFamily: RoutaTheme.monoFont,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SubTabBar extends StatelessWidget {
  const _SubTabBar({
    required this.labels,
    required this.index,
    required this.onChanged,
  });
  final List<String> labels;
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<int>(
      segments: [
        for (var i = 0; i < labels.length; i++)
          ButtonSegment<int>(
            value: i,
            label: Text(
              labels[i],
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      selected: {index},
      showSelectedIcon: false,
      expandedInsets: EdgeInsets.zero,
      onSelectionChanged: (selection) {
        if (selection.isEmpty) return;
        final next = selection.first;
        if (next == index) return;
        hapticSelect();
        onChanged(next);
      },
      style: const ButtonStyle(
        padding: WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        ),
        textStyle: WidgetStatePropertyAll(
          TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}

class _LogLevelChips extends StatelessWidget {
  const _LogLevelChips({required this.level, required this.onChanged});
  final String level;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final options = const [
      ('warn', 'Warn'),
      ('info', 'Info'),
      ('debug', 'Debug'),
    ];
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final item in options) ...[
          ChoiceChip(
            selected: level == item.$1,
            onSelected: (_) => onChanged(item.$1),
            showCheckmark: false,
            label: Text(item.$2),
            labelStyle: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: level == item.$1 ? p.accentContrast : p.textSecondary,
            ),
            backgroundColor: p.surfaceAlt,
            selectedColor: level == item.$1 ? p.accent : p.surfaceAlt,
            side: BorderSide(color: level == item.$1 ? p.accent : p.border),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(RoutaTheme.radiusXs),
            ),
            visualDensity: const VisualDensity(horizontal: -3, vertical: -3),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          ),
          if (item.$1 != 'debug') const SizedBox(width: 5),
        ],
      ],
    );
  }
}

class _TargetPickerAction extends ConsumerWidget {
  const _TargetPickerAction({
    required this.icon,
    required this.title,
    required this.onPicked,
  });
  final IconData icon;
  final String title;
  final ValueChanged<RouteTarget> onPicked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(RoutaTheme.radiusMd),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () async {
            final picked = await pickRouteTarget(context, ref);
            if (picked != null) onPicked(picked);
          },
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            child: Row(
              children: [
                Icon(icon, size: 18, color: p.accent),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 13.5,
                    ),
                  ),
                ),
                Icon(Icons.chevron_right_rounded, size: 17, color: p.muted),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
