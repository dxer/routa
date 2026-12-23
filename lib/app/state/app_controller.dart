import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/backup/backup_service.dart';
import '../../core/compiler/singbox_config_compiler.dart';
import '../../core/l10n.dart';
import '../../core/engine/clash_api.dart';
import '../../core/engine/engine_service.dart';
import '../../core/models/app_settings.dart';
import '../../core/models/proxy_node.dart';
import '../../core/models/routing.dart';
import '../../core/models/subscription.dart';
import '../../core/parser/subscription_fetcher.dart';
import '../../core/parser/subscription_parser.dart';
import '../../core/routing/catalogs.dart';
import '../../core/routing/route_inspector.dart';
import '../../core/routing/rule_set_manager.dart';
import '../../core/utils/net_probe.dart';
import '../../core/storage/app_repository.dart';

final repositoryProvider = Provider<AppRepository>(
  (ref) => throw UnimplementedError('repositoryProvider not overridden'),
);
final ruleSetManagerProvider = Provider<RuleSetManager>(
  (ref) => throw UnimplementedError('ruleSetManagerProvider not overridden'),
);
final engineProvider = Provider<EngineService>(
  (ref) => throw UnimplementedError('engineProvider not overridden'),
);

final appControllerProvider = NotifierProvider<AppController, AppState>(
  AppController.new,
);

class TrafficPoint {
  const TrafficPoint({
    required this.time,
    required this.up,
    required this.down,
  });
  final DateTime time;
  final int up;
  final int down;
}

class ClosedConnection {
  const ClosedConnection({required this.info, required this.closedAt});
  final ConnectionInfo info;
  final DateTime closedAt;
}

class NetworkCheckItem {
  const NetworkCheckItem({required this.zh, required this.en, required this.ok, this.detail});
  final String zh;
  final String en;
  final bool ok;
  final String? detail;

  String label(bool isZh) => trForBool(isZh, zh, en);
}

class ValidationOutcome {
  const ValidationOutcome({
    required this.ok,
    required this.output,
    required this.warnings,
    required this.configJson,
  });
  final bool ok;
  final String output;
  final List<String> warnings;
  final String configJson;
}

/// High-frequency data (traffic samples, logs, connections and memory stats)
/// lives in its own provider so updates once per second do not rebuild every
/// screen that only depends on subscriptions/routing/settings state.
class TelemetryState {
  const TelemetryState({
    this.traffic = const [],
    this.sessionUp = 0,
    this.sessionDown = 0,
    this.connections = const [],
    this.connectionHistory = const [],
    this.logs = const [],
    this.coreMemoryBytes,
    this.processRssBytes,
    this.uiMemoryBytes,
    this.vpnMemoryBytes,
  });

  final List<TrafficPoint> traffic;
  final int sessionUp;
  final int sessionDown;
  final List<ConnectionInfo> connections;
  final List<ClosedConnection> connectionHistory;
  final List<LogEntry> logs;
  final int? coreMemoryBytes;
  final int? processRssBytes;
  final int? uiMemoryBytes;
  final int? vpnMemoryBytes;

  TelemetryState copyWith({
    List<TrafficPoint>? traffic,
    int? sessionUp,
    int? sessionDown,
    List<ConnectionInfo>? connections,
    List<ClosedConnection>? connectionHistory,
    List<LogEntry>? logs,
    int? coreMemoryBytes,
    int? processRssBytes,
    int? uiMemoryBytes,
    int? vpnMemoryBytes,
    bool clearMemory = false,
  }) {
    return TelemetryState(
      traffic: traffic ?? this.traffic,
      sessionUp: sessionUp ?? this.sessionUp,
      sessionDown: sessionDown ?? this.sessionDown,
      connections: connections ?? this.connections,
      connectionHistory: connectionHistory ?? this.connectionHistory,
      logs: logs ?? this.logs,
      coreMemoryBytes: clearMemory
          ? null
          : (coreMemoryBytes ?? this.coreMemoryBytes),
      processRssBytes: clearMemory
          ? null
          : (processRssBytes ?? this.processRssBytes),
      uiMemoryBytes: clearMemory
          ? null
          : (uiMemoryBytes ?? this.uiMemoryBytes),
      vpnMemoryBytes: clearMemory
          ? null
          : (vpnMemoryBytes ?? this.vpnMemoryBytes),
    );
  }
}

class TelemetryNotifier extends Notifier<TelemetryState> {
  @override
  TelemetryState build() => const TelemetryState();

  void setInitialLogs(List<LogEntry> logs) {
    state = state.copyWith(logs: logs);
  }

  void resetSession() {
    state = state.copyWith(traffic: const [], sessionUp: 0, sessionDown: 0);
  }

  void setSessionTotals({required int up, required int down}) {
    if (state.sessionUp == up && state.sessionDown == down) return;
    state = state.copyWith(sessionUp: up, sessionDown: down);
  }

  void addTraffic(TrafficSample sample) {
    final next = List<TrafficPoint>.of(state.traffic)
      ..add(
        TrafficPoint(time: DateTime.now(), up: sample.up, down: sample.down),
      );
    if (next.length > 60) next.removeRange(0, next.length - 60);
    state = state.copyWith(
      traffic: next,
      sessionUp: state.sessionUp + sample.up,
      sessionDown: state.sessionDown + sample.down,
    );
  }

  void addLog(LogEntry entry) {
    final next = List<LogEntry>.of(state.logs)..add(entry);
    if (next.length > 800) next.removeRange(0, next.length - 800);
    state = state.copyWith(logs: next);
  }

  void clearLogs() {
    state = state.copyWith(logs: const []);
  }

  List<ClosedConnection> _historyWith(
    List<ConnectionInfo> closed,
    List<ClosedConnection> current,
  ) {
    if (closed.isEmpty) return current;
    final now = DateTime.now();
    final next = <ClosedConnection>[
      for (final c in closed.reversed) ClosedConnection(info: c, closedAt: now),
      ...current,
    ];
    if (next.length > 200) next.removeRange(200, next.length);
    return next;
  }

  void setConnections(List<ConnectionInfo> connections) {
    final previous = state.connections;
    final nextIds = connections.map((c) => c.id).toSet();
    final vanished = previous.where((c) => !nextIds.contains(c.id)).toList();
    if (vanished.isEmpty) {
      state = state.copyWith(connections: connections);
      return;
    }
    state = state.copyWith(
      connections: connections,
      connectionHistory: _historyWith(vanished, state.connectionHistory),
    );
  }

  /// Records all currently active connections as closed (used on disconnect).
  void disconnectConnections() {
    final closed = state.connections;
    state = state.copyWith(
      connections: const [],
      connectionHistory: _historyWith(closed, state.connectionHistory),
    );
  }

  void removeConnection(String id) {
    final closing = state.connections.where((c) => c.id == id).firstOrNull;
    state = state.copyWith(
      connections: state.connections.where((c) => c.id != id).toList(),
      connectionHistory: closing == null
          ? state.connectionHistory
          : _historyWith([closing], state.connectionHistory),
    );
  }

  void closeAllConnections() {
    final closing = List<ConnectionInfo>.of(state.connections);
    state = state.copyWith(
      connections: const [],
      connectionHistory: _historyWith(closing, state.connectionHistory),
    );
  }

  void clearHistory() {
    state = state.copyWith(connectionHistory: const []);
  }

  void setMemory({int? core, int? rss, int? ui, int? vpn}) {
    if (core == null && rss == null && ui == null && vpn == null) return;
    state = state.copyWith(
      coreMemoryBytes: core ?? state.coreMemoryBytes,
      processRssBytes: rss ?? state.processRssBytes,
      uiMemoryBytes: ui ?? state.uiMemoryBytes,
      vpnMemoryBytes: vpn ?? state.vpnMemoryBytes,
    );
  }

  void clearMemory() {
    state = state.copyWith(clearMemory: true);
  }
}

final telemetryProvider = NotifierProvider<TelemetryNotifier, TelemetryState>(
  TelemetryNotifier.new,
);

class AppState {
  AppState({
    required this.settings,
    required this.subscriptions,
    required this.scenes,
    required this.customRules,
    this.customGroups = const [],
    this.customRuleSets = const [],
    required this.engineStatus,
    this.engineError,
    this.engineWarning,
    this.corePath,
    this.coreVersion,
    this.latencies = const {},
    this.health = const {},
    this.groupSelections = const {},
    this.logLevel = 'warn',
    this.ruleSetStatus = const {},
    this.lastRuleSetUpdate,
    this.testingDelays = false,
    this.switching = false,
    this.importing = false,
    this.appInForeground = false,
    this.notice,
    this.noticeSeq = 0,
    this.noticeError = false,
    this.lastConfigJson,
    this.exitIp,
    this.checkingExitIp = false,
    this.connectedAt,
  });

  final AppSettings settings;
  final List<Subscription> subscriptions;
  final List<SceneCard> scenes;
  final List<CustomRule> customRules;
  final List<CustomNodeGroup> customGroups;
  final List<CustomRuleSet> customRuleSets;
  final EngineStatus engineStatus;
  final String? engineError;
  final String? engineWarning;
  final String? corePath;
  final String? coreVersion;
  final Map<String, int?> latencies;
  final Map<String, List<bool>> health;
  final Map<String, String> groupSelections;
  final String logLevel;
  final Map<String, String> ruleSetStatus;
  final DateTime? lastRuleSetUpdate;
  final bool testingDelays;
  final bool switching;
  final bool importing;
  final bool appInForeground;
  final String? notice;
  final int noticeSeq;
  final bool noticeError;
  final String? lastConfigJson;
  final Map<String, dynamic>? exitIp;
  final bool checkingExitIp;
  final DateTime? connectedAt;

  /// Effective node pool used for compilation and UI: nodes from enabled
  /// subscriptions plus nodes explicitly picked by a custom node group, even
  /// when their source subscription is switched off. Cached per state snapshot
  /// so repeated lookups during a frame stay O(1).
  List<ProxyNode> get enabledNodes => _enabledCache;
  late final List<ProxyNode> _enabledCache = _computeEnabledNodes();

  List<ProxyNode> _computeEnabledNodes() {
    final out = <ProxyNode>[];
    final seen = <String>{};
    for (final sub in subscriptions) {
      if (!sub.enabled) continue;
      for (final n in sub.nodes) {
        if (seen.add(n.tag)) out.add(n);
      }
    }
    final explicit = <String>{for (final g in customGroups) ...g.nodeTags};
    if (explicit.isNotEmpty) {
      for (final sub in subscriptions) {
        if (sub.enabled) continue;
        for (final n in sub.nodes) {
          if (explicit.contains(n.tag) && seen.add(n.tag)) out.add(n);
        }
      }
    }
    return out;
  }

  ProxyNode? findNode(String? tag) {
    if (tag == null) return null;
    for (final node in enabledNodes) {
      if (node.tag == tag) return node;
    }
    return null;
  }

  /// The node traffic currently leaves through, resolving group indirection
  /// (auto / region / custom group selectors) to a concrete node tag.
  String? get activeNodeTag {
    final nodes = enabledNodes;
    if (nodes.isEmpty) return null;
    final nodeTags = nodes.map((n) => n.tag).toSet();

    String? resolve(String? tag, [int depth = 0]) {
      if (tag == null) return null;
      if (nodeTags.contains(tag)) return tag;
      if (depth >= 3) return null;
      if (tag == SingboxConfigCompiler.autoTag) {
        final autoNow = groupSelections[SingboxConfigCompiler.autoTag];
        if (autoNow != null && autoNow != SingboxConfigCompiler.autoTag) {
          return resolve(autoNow, depth + 1);
        }
        return null;
      }
      if (tag.startsWith('region-') || tag.startsWith('group-')) {
        final groupNow = groupSelections[tag];
        if (groupNow != null && groupNow != tag) {
          return resolve(groupNow, depth + 1);
        }
        if (tag.startsWith('group-')) {
          final grp = groupById(tag.substring('group-'.length));
          final members = grp?.resolveMembers(nodes) ?? const <String>[];
          if (members.isNotEmpty) return members.first;
        } else {
          final code = tag.substring('region-'.length);
          for (final n in nodes) {
            if (n.region.code == code) return n.tag;
          }
        }
      }
      return null;
    }

    final resolved =
        resolve(groupSelections[SingboxConfigCompiler.proxyTag]) ??
        resolve(settings.selectedNodeTag);
    if (resolved != null) return resolved;
    return nodes.first.tag;
  }

  ProxyNode? get activeNode {
    final tag = activeNodeTag;
    if (tag == null) return null;
    for (final node in enabledNodes) {
      if (node.tag == tag) return node;
    }
    return null;
  }

  /// Regions which currently have at least one enabled node, in catalog order.
  List<RegionInfo> get availableRegions {
    final codes = enabledNodes.map((n) => n.region.code).toSet();
    return Regions.all.where((r) => codes.contains(r.code)).toList();
  }

  SceneCard? sceneById(String id) {
    for (final s in scenes) {
      if (s.id == id) return s;
    }
    return null;
  }

  CustomNodeGroup? groupById(String id) {
    for (final g in customGroups) {
      if (g.id == id) return g;
    }
    return null;
  }

  int get ruleSetAvailableCount =>
      ruleSetStatus.values.where((s) => s == 'ok' || s == 'downloading').length;

  AppState copyWith({
    AppSettings? settings,
    List<Subscription>? subscriptions,
    List<SceneCard>? scenes,
    List<CustomRule>? customRules,
    List<CustomNodeGroup>? customGroups,
    List<CustomRuleSet>? customRuleSets,
    EngineStatus? engineStatus,
    String? engineError,
    bool clearEngineError = false,
    String? engineWarning,
    bool clearEngineWarning = false,
    String? corePath,
    String? coreVersion,
    Map<String, int?>? latencies,
    Map<String, List<bool>>? health,
    Map<String, String>? groupSelections,
    String? logLevel,
    Map<String, String>? ruleSetStatus,
    DateTime? lastRuleSetUpdate,
    bool? testingDelays,
    bool? switching,
    bool? importing,
    bool? appInForeground,
    String? notice,
    int? noticeSeq,
    bool? noticeError,
    String? lastConfigJson,
    bool clearConfig = false,
    Map<String, dynamic>? exitIp,
    bool clearExitIp = false,
    bool? checkingExitIp,
    DateTime? connectedAt,
    bool clearConnectedAt = false,
  }) {
    return AppState(
      settings: settings ?? this.settings,
      subscriptions: subscriptions ?? this.subscriptions,
      scenes: scenes ?? this.scenes,
      customRules: customRules ?? this.customRules,
      customGroups: customGroups ?? this.customGroups,
      customRuleSets: customRuleSets ?? this.customRuleSets,
      engineStatus: engineStatus ?? this.engineStatus,
      engineError: clearEngineError ? null : (engineError ?? this.engineError),
      engineWarning: clearEngineWarning
          ? null
          : (engineWarning ?? this.engineWarning),
      corePath: corePath ?? this.corePath,
      coreVersion: coreVersion ?? this.coreVersion,
      latencies: latencies ?? this.latencies,
      health: health ?? this.health,
      groupSelections: groupSelections ?? this.groupSelections,
      logLevel: logLevel ?? this.logLevel,
      ruleSetStatus: ruleSetStatus ?? this.ruleSetStatus,
      lastRuleSetUpdate: lastRuleSetUpdate ?? this.lastRuleSetUpdate,
      testingDelays: testingDelays ?? this.testingDelays,
      switching: switching ?? this.switching,
      importing: importing ?? this.importing,
      appInForeground: appInForeground ?? this.appInForeground,
      notice: notice ?? this.notice,
      noticeSeq: noticeSeq ?? this.noticeSeq,
      noticeError: noticeError ?? this.noticeError,
      lastConfigJson: clearConfig
          ? null
          : (lastConfigJson ?? this.lastConfigJson),
      exitIp: clearExitIp ? null : (exitIp ?? this.exitIp),
      checkingExitIp: checkingExitIp ?? this.checkingExitIp,
      connectedAt: clearConnectedAt ? null : (connectedAt ?? this.connectedAt),
    );
  }
}

String _canonicalJson(Object? value) {
  if (value is Map) {
    final keys = value.keys.map((e) => e.toString()).toList()..sort();
    final parts = <String>[];
    for (final key in keys) {
      Object? v;
      for (final entry in value.entries) {
        if (entry.key.toString() == key) {
          v = entry.value;
          break;
        }
      }
      parts.add('${jsonEncode(key)}:${_canonicalJson(v)}');
    }
    return '{${parts.join(',')}}';
  }
  if (value is List) return '[${value.map(_canonicalJson).join(',')}]';
  return jsonEncode(value);
}

/// Stable identity of a node's connection parameters, ignoring its display
/// name / tag. Used to remap references when a subscription renames nodes.
String _nodeIdentity(ProxyNode node) {
  final outbound = Map<String, dynamic>.of(node.outbound)..remove('tag');
  return '${node.type}|${node.server}|${node.port}|${_canonicalJson(outbound)}';
}

class AppController extends Notifier<AppState> {
  late AppRepository _repo;
  late EngineService _engine;
  late RuleSetManager _ruleSets;
  late TelemetryNotifier _telemetry;

  final List<StreamSubscription<dynamic>> _subs = [];
  Timer? _proxyTimer;
  Timer? _memoryTimer;
  Timer? _prefetchTimer;
  Timer? _autoUpdateTimer;
  Timer? _startupSubCheckTimer;
  Timer? _applyDebounceTimer;
  Timer? _exitIpTimer;
  bool _updatingRuleSets = false;
  final Set<String> _pendingRuleSetUpdates = {};
  bool _autoUpdatingSubs = false;
  bool _updatingAllSubs = false;

  bool get _isZh => state.settings.language == 'zh';
  String _t(String zh, String en) =>
      L10n.trIn(AppLanguage.fromCode(state.settings.language), zh, en);

  String _ta(String zh, String en, List<Object?> args) =>
      L10n.trArgsIn(AppLanguage.fromCode(state.settings.language), zh, en, args);

  @override
  AppState build() {
    final repo = ref.watch(repositoryProvider);
    final engine = ref.watch(engineProvider);
    final ruleSets = ref.watch(ruleSetManagerProvider);
    _repo = repo;
    _engine = engine;
    _ruleSets = ruleSets;
    _telemetry = ref.read(telemetryProvider.notifier);

    final store = repo.loadStore();
    final info = engine.info;
    final statusMap = <String, String>{
      for (final entry in RuleSetCatalog.entries)
        entry.id: ruleSets.isAvailable(entry.id) ? 'ok' : 'idle',
      for (final c in store.customRuleSets)
        c.id: ruleSets.isAvailable(c.id) ? 'ok' : 'idle',
    };
    final buffered = engine.bufferedLogs;
    final initialLogs = buffered.length > 300
        ? buffered.sublist(buffered.length - 300)
        : List<LogEntry>.of(buffered);
    if (initialLogs.isNotEmpty) _telemetry.setInitialLogs(initialLogs);

    _subs.add(engine.statusStream.listen(_onEngineStatus));
    _subs.add(engine.trafficStream.listen(_onTraffic));
    _subs.add(engine.connectionsStream.listen(_onConnections));
    _subs.add(engine.logStream.listen(_onLog));
    ref.onDispose(() {
      for (final s in _subs) {
        s.cancel();
      }
      _subs.clear();
      _proxyTimer?.cancel();
      _memoryTimer?.cancel();
      _prefetchTimer?.cancel();
      _autoUpdateTimer?.cancel();
      _startupSubCheckTimer?.cancel();
      _applyDebounceTimer?.cancel();
      _exitIpTimer?.cancel();
    });

    Future<void>.microtask(_afterInit);

    return AppState(
      settings: store.settings,
      subscriptions: store.subscriptions,
      scenes: store.scenes,
      customRules: store.customRules,
      customGroups: store.customGroups,
      customRuleSets: store.customRuleSets,
      engineStatus: info.status,
      engineError: info.error,
      engineWarning: info.warning,
      corePath: engine.corePath,
      coreVersion: engine.coreVersion,
      ruleSetStatus: statusMap,
      appInForeground: false,
      connectedAt: info.status == EngineStatus.connected
          ? info.connectedAt
          : null,
    );
  }

  Future<void> _afterInit() async {
    _prefetchTimer = Timer(const Duration(milliseconds: 1500), () {
      _prefetchMissingRuleSets();
    });
    _startupSubCheckTimer = Timer(
      const Duration(seconds: 3),
      () => checkAutoUpdateSubscriptions(),
    );
    if (Platform.isAndroid && state.engineStatus == EngineStatus.connected) {
      unawaited(
        _engine.updateNotificationDisplay(
          nodeName: state.activeNodeTag ?? '',
          settings: state.settings,
        ),
      );
    }
    unawaited(_maybeAutoBackup());
    if (state.settings.autoConnect && state.enabledNodes.isNotEmpty) {
      await connect();
    }
  }

  Future<void> _maybeAutoBackup() async {
    try {
      await BackupService.createLocalSnapshot(
        dir: Directory(_repo.backupsDir),
        payload: buildBackupJson(),
        retention: state.settings.backupRetentionCount,
        minInterval: const Duration(hours: 12),
      );
    } catch (_) {}
  }

  void _notify(String message, {bool error = false}) {
    state = state.copyWith(
      notice: message,
      noticeError: error,
      noticeSeq: state.noticeSeq + 1,
    );
  }

  void _persist() {
    final s = state;
    unawaited(
      _repo.save(
        StoreData(
          settings: s.settings,
          subscriptions: s.subscriptions,
          scenes: s.scenes,
          customRules: s.customRules,
          customGroups: s.customGroups,
          customRuleSets: s.customRuleSets,
        ),
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Engine events
  // ---------------------------------------------------------------------------

  void _onEngineStatus(EngineStatusInfo info) {
    final connected = info.status == EngineStatus.connected;
    state = state.copyWith(
      engineStatus: info.status,
      engineError: info.error,
      clearEngineError: info.error == null,
      engineWarning: info.warning,
      clearEngineWarning: info.warning == null,
      corePath: info.corePath ?? state.corePath,
      coreVersion: info.coreVersion ?? state.coreVersion,
      connectedAt: connected ? info.connectedAt : null,
      clearConnectedAt: !connected,
    );
    if (info.status == EngineStatus.connected) {
      _refreshProxies();
      _refreshMemory();
      unawaited(_syncSessionTraffic());
      if (state.exitIp == null) _scheduleExitIpRefresh();
    } else if (info.status == EngineStatus.disconnected ||
        info.status == EngineStatus.error) {
      _exitIpTimer?.cancel();
      _telemetry.disconnectConnections();
      _telemetry.clearMemory();
      state = state.copyWith(groupSelections: const {}, clearExitIp: true);
    }
  }

  void _onTraffic(TrafficSample sample) {
    _telemetry.addTraffic(sample);
  }

  Future<void> _syncSessionTraffic() async {
    if (state.engineStatus != EngineStatus.connected) return;
    try {
      final snapshot = await _engine.clashApi.connectionsSnapshot();
      if (state.engineStatus != EngineStatus.connected) return;
      _telemetry.setSessionTotals(
        up: snapshot.uploadTotal,
        down: snapshot.downloadTotal,
      );
    } catch (_) {}
  }

  void _onConnections(List<ConnectionInfo> connections) {
    _telemetry.setConnections(connections);
  }

  void clearConnectionHistory() {
    _telemetry.clearHistory();
  }

  void setLogLevel(String level) {
    final normalized = level == 'debug' || level == 'info' ? level : 'warn';
    if (state.logLevel == normalized) return;
    state = state.copyWith(logLevel: normalized);
    _engine.setLogLevel(normalized);
  }

  void _onLog(LogEntry entry) {
    _telemetry.addLog(entry);
  }

  // ---------------------------------------------------------------------------
  // Lifecycle / foreground monitoring
  // ---------------------------------------------------------------------------

  void setForeground(bool foreground) {
    if (state.appInForeground == foreground) return;
    state = state.copyWith(appInForeground: foreground);
    _engine.setMonitoringDesired(foreground);
    if (foreground) {
      if (Platform.isAndroid) unawaited(_engine.refreshAndroidStatus());
      _proxyTimer ??= Timer.periodic(
        const Duration(seconds: 5),
        (_) => _refreshProxies(),
      );
      if (state.engineStatus == EngineStatus.connected) {
        _refreshProxies();
        _refreshMemory();
        unawaited(_syncSessionTraffic());
      }
      _memoryTimer ??= Timer.periodic(
        const Duration(seconds: 8),
        (_) => _refreshMemory(),
      );
      _autoUpdateTimer ??= Timer.periodic(const Duration(hours: 6), (_) {
        if (state.appInForeground) unawaited(checkAutoUpdateSubscriptions());
      });
      unawaited(checkAutoUpdateSubscriptions());
    } else {
      _proxyTimer?.cancel();
      _proxyTimer = null;
      _memoryTimer?.cancel();
      _memoryTimer = null;
      _autoUpdateTimer?.cancel();
      _autoUpdateTimer = null;
    }
  }

  // ---------------------------------------------------------------------------
  // Compilation & connection
  // ---------------------------------------------------------------------------

  CompileResult _compile() {
    final s = state;
    final customPaths = <String, String>{
      for (final c in s.customRuleSets)
        if (_ruleSets.isAvailable(c.id)) c.id: _ruleSets.fileFor(c.id).path,
    };
    final paths = s.settings.useRuleSets
        ? <String, String>{..._ruleSets.localPaths, ...customPaths}
        : const <String, String>{};
    return SingboxConfigCompiler.compile(
      settings: s.settings,
      nodes: s.enabledNodes,
      scenes: s.scenes,
      customRules: s.customRules,
      customGroups: s.customGroups,
      finalTarget: s.settings.finalTarget,
      ruleSetPaths: paths,
      cacheFilePath: '${_repo.runtimeDir}${Platform.pathSeparator}cache.db',
      forceTun: Platform.isAndroid,
    );
  }

  String previewConfig() {
    final compiled = _compile();
    final copy = Map<String, dynamic>.from(compiled.config);
    if (compiled.warnings.isNotEmpty) {
      copy['x-routa-warnings'] = compiled.warnings;
    }
    return prettyJson(copy);
  }

  Future<void> redetectCore() async {
    await _engine.detectCore();
    state = state.copyWith(
      corePath: _engine.corePath,
      coreVersion: _engine.coreVersion,
    );
    _notify(
      _engine.corePath == null
          ? _t('仍未找到内核文件', 'Core binary still not found')
          : _ta('已找到内核 {0}', 'Core detected {0}', [_engine.coreVersion ?? '']),
      error: _engine.corePath == null,
    );
  }

  Future<void> toggleConnection() async {
    switch (state.engineStatus) {
      case EngineStatus.connected:
        await disconnect();
      case EngineStatus.connecting:
      case EngineStatus.disconnecting:
        return;
      case EngineStatus.disconnected:
      case EngineStatus.error:
        await connect();
    }
  }

  Future<void> connect() async {
    if (state.engineStatus == EngineStatus.connected ||
        state.engineStatus == EngineStatus.connecting ||
        state.engineStatus == EngineStatus.disconnecting) {
      return;
    }
    if (state.enabledNodes.isEmpty) {
      _notify(
        _t('请先导入并启用订阅', 'Import and enable a subscription first'),
        error: true,
      );
      return;
    }
    final compiled = _compile();
    final json = prettyJson(compiled.config);
    state = state.copyWith(lastConfigJson: json, clearExitIp: true);
    _telemetry.resetSession();
    if (compiled.warnings.isNotEmpty) {
      _engine.appendLog(
        'warning',
        'Compiler warnings: ${compiled.warnings.join('; ')}',
        'app',
      );
    }
    await _engine.start(
      configJson: json,
      settings: state.settings,
      nodeName: state.activeNodeTag,
    );
  }

  Future<void> disconnect() async {
    if (state.engineStatus == EngineStatus.disconnecting) return;
    await _engine.stop();
  }

  Future<void> _applyRuntimeChanges({bool forceRestart = false}) async {
    if (state.engineStatus != EngineStatus.connected) return;
    final compiled = _compile();
    final json = prettyJson(compiled.config);
    try {
      if (forceRestart) {
        await _engine.restart(
          configJson: json,
          settings: state.settings,
          nodeName: state.activeNodeTag,
        );
      } else {
        await _engine.reload(
          configJson: json,
          settings: state.settings,
          nodeName: state.activeNodeTag,
        );
      }
      if (state.engineStatus != EngineStatus.connected) return;
      state = state.copyWith(lastConfigJson: json, clearExitIp: true);
      _scheduleExitIpRefresh(force: true);
    } catch (e) {
      final message = EngineService.humanizeError(e.toString(), isZh: _isZh);
      _engine.appendLog('error', 'Apply config failed: $e', 'app');
      _notify(
        _ta('应用配置失败：{0}', 'Failed to apply config: {0}', [message]),
        error: true,
      );
    }
  }

  void _scheduleRuntimeApply({bool forceRestart = false}) {
    if (state.engineStatus != EngineStatus.connected) return;
    _applyDebounceTimer?.cancel();
    _applyDebounceTimer = Timer(const Duration(milliseconds: 400), () {
      if (state.engineStatus == EngineStatus.connected) {
        unawaited(_applyRuntimeChanges(forceRestart: forceRestart));
      }
    });
  }

  // ---------------------------------------------------------------------------
  // Proxies, delay tests, smart switching
  // ---------------------------------------------------------------------------

  Future<void> _refreshProxies() async {
    if (state.engineStatus != EngineStatus.connected) return;
    try {
      final proxies = await _engine.clashApi.proxies();
      final selections = <String, String>{};
      proxies.forEach((tag, raw) {
        if (raw is Map && raw['now'] is String) {
          selections[tag] = raw['now'] as String;
        }
      });
      if (!mapEquals(selections, state.groupSelections)) {
        state = state.copyWith(groupSelections: selections);
      }
    } catch (_) {
      // Local API might be briefly unavailable during reconnect.
    }
  }

  bool _selectableProxyTag(String tag) {
    return state.findNode(tag) != null ||
        tag == SingboxConfigCompiler.autoTag ||
        tag.startsWith('region-') ||
        tag.startsWith('group-');
  }

  String _proxyTargetLabel(String tag) {
    if (tag == SingboxConfigCompiler.autoTag) return _t('自动优选', 'Auto select');
    if (tag.startsWith('group-')) {
      return state.groupById(tag.substring('group-'.length))?.name ?? tag;
    }
    if (tag.startsWith('region-')) {
      return Regions.byCode(tag.substring('region-'.length)).label(_isZh);
    }
    return tag;
  }

  Future<void> selectTarget(String targetTag, {String group = 'proxy'}) async {
    final isProxyGroup = group == SingboxConfigCompiler.proxyTag;
    if (isProxyGroup && _selectableProxyTag(targetTag)) {
      final nextSettings = state.settings.copyWith(selectedNodeTag: targetTag);
      if (nextSettings.selectedNodeTag != state.settings.selectedNodeTag) {
        // Only persist the preference for the next launch. Switching a selector
        // is applied live via the Clash API below; reloading the whole config
        // here would reset other groups' runtime selections.
        state = state.copyWith(settings: nextSettings);
        _persist();
      }
    }
    if (state.engineStatus != EngineStatus.connected) {
      if (!isProxyGroup) {
        _notify(
          _t('连接后才能切换该分组', 'Connect first to switch this group'),
          error: true,
        );
      } else {
        _notify(
          _ta('已选择出口：{0}', 'Exit set: {0}', [_proxyTargetLabel(targetTag)]),
        );
      }
      return;
    }
    try {
      await _engine.clashApi.selectProxy(group, targetTag);
      state = state.copyWith(
        groupSelections: {...state.groupSelections, group: targetTag},
      );
      if (isProxyGroup) {
        unawaited(
          _engine.updateNotificationDisplay(
            nodeName: state.activeNodeTag ?? targetTag,
            settings: state.settings,
          ),
        );
        _notify(
          _ta('已切换到 {0}', 'Switched to {0}', [_proxyTargetLabel(targetTag)]),
        );
      }
      await _refreshProxies();
      if (isProxyGroup) _scheduleExitIpRefresh(force: true);
    } catch (e) {
      _notify(_ta('切换失败：{0}', 'Switch failed: {0}', [e]), error: true);
    }
  }

  void _scheduleExitIpRefresh({bool force = false}) {
    _exitIpTimer?.cancel();
    _exitIpTimer = Timer(const Duration(milliseconds: 1500), () {
      if (state.engineStatus != EngineStatus.connected) return;
      if (!force && state.exitIp != null) return;
      unawaited(detectExitIp(silent: true));
    });
  }

  void _recordLatency(String tag, int? latencyMs) {
    final latencies = Map<String, int?>.of(state.latencies)..[tag] = latencyMs;
    final health = Map<String, List<bool>>.of(state.health);
    final next = List<bool>.of(health[tag] ?? const [])..add(latencyMs != null);
    if (next.length > 5) next.removeRange(0, next.length - 5);
    health[tag] = next;
    state = state.copyWith(latencies: latencies, health: health);
  }

  Future<int?> testNodeDelay(String tag) async {
    if (state.engineStatus != EngineStatus.connected) {
      _notify(_t('连接后才能测速', 'Connect first to test latency'), error: true);
      return null;
    }
    final latency = await _engine.clashApi.delay(
      tag,
      state.settings.delayTestUrl,
      5000,
    );
    _recordLatency(tag, latency);
    return latency;
  }

  static const int _bulkDelayTimeoutMs = 3500;
  static const int _bulkDelayConcurrency = 12;

  Future<void> testGroupDelay(String groupTag) async {
    if (state.engineStatus != EngineStatus.connected) {
      _notify(_t('连接后才能测速', 'Connect first to test latency'), error: true);
      return;
    }
    if (state.testingDelays) return;
    state = state.copyWith(testingDelays: true);
    try {
      final url = state.settings.delayTestUrl;
      final api = _engine.clashApi;
      List<ProxyNode> targets;
      if (groupTag == SingboxConfigCompiler.autoTag ||
          groupTag == SingboxConfigCompiler.proxyTag) {
        targets = state.enabledNodes;
      } else if (groupTag.startsWith('region-')) {
        final code = groupTag.substring('region-'.length);
        targets = state.enabledNodes
            .where((n) => n.region.code == code)
            .toList();
      } else if (groupTag.startsWith('group-')) {
        final id = groupTag.substring('group-'.length);
        final grp = state.groupById(id);
        final memberTags = grp == null
            ? const <String>[]
            : grp.resolveMembers(state.enabledNodes);
        final set = memberTags.toSet();
        targets = state.enabledNodes.where((n) => set.contains(n.tag)).toList();
      } else {
        targets = state.enabledNodes.where((n) => n.tag == groupTag).toList();
      }
      if (targets.isEmpty) return;
      final results = await api.groupDelay(groupTag, url, 5000);
      if (results.isNotEmpty) {
        for (final node in targets) {
          _recordLatency(node.tag, results[node.tag]);
        }
      } else {
        // Selector groups may not support group delay on every fork build; fall back
        // to bounded per-node concurrency.
        var cursor = 0;
        Future<void> worker() async {
          while (cursor < targets.length) {
            final node = targets[cursor++];
            final latency = await api.delay(
              node.tag,
              url,
              _bulkDelayTimeoutMs,
            );
            _recordLatency(node.tag, latency);
          }
        }

        await Future.wait(
          List.generate(
            targets.length < _bulkDelayConcurrency
                ? targets.length
                : _bulkDelayConcurrency,
            (_) => worker(),
          ),
        );
      }
    } finally {
      state = state.copyWith(testingDelays: false);
    }
  }

  /// Tests latency for an arbitrary list of nodes with bounded concurrency (6)
  /// so a single subscription or custom node group can be tested independently.
  Future<void> testNodesDelay(List<ProxyNode> targets) async {
    if (state.engineStatus != EngineStatus.connected || targets.isEmpty) return;
    final url = state.settings.delayTestUrl;
    final api = _engine.clashApi;
    final enabledSet = state.enabledNodes.map((n) => n.tag).toSet();
    final runnable = targets.where((n) => enabledSet.contains(n.tag)).toList();
    if (runnable.isEmpty) return;
    var cursor = 0;
    Future<void> worker() async {
      while (cursor < runnable.length) {
        final node = runnable[cursor++];
        final latency = await api.delay(
          node.tag,
          url,
          _bulkDelayTimeoutMs,
        );
        _recordLatency(node.tag, latency);
      }
    }

    await Future.wait(
      List.generate(
        runnable.length < _bulkDelayConcurrency
            ? runnable.length
            : _bulkDelayConcurrency,
        (_) => worker(),
      ),
    );
  }

  /// "Switch to a steadier line": test a handful of candidates (same region
  /// first) and switch to the fastest responsive one without leaving the page.
  Future<void> smartSwitch() async {
    if (state.engineStatus != EngineStatus.connected) {
      _notify(_t('连接后才能换线', 'Connect first to switch lines'), error: true);
      return;
    }
    if (state.switching) return;
    final nodes = state.enabledNodes;
    if (nodes.length < 2) {
      _notify(_t('至少需要两个节点', 'At least two nodes are required'), error: true);
      return;
    }
    state = state.copyWith(switching: true);
    try {
      final current = state.activeNode;
      final currentRegion = current?.region.code;
      final sameRegion = nodes
          .where((n) => n.tag != current?.tag && n.region.code == currentRegion)
          .toList();
      final others = nodes
          .where((n) => n.tag != current?.tag && n.region.code != currentRegion)
          .toList();
      final candidates = <ProxyNode>[...sameRegion, ...others].take(8).toList();
      final api = _engine.clashApi;
      final url = state.settings.delayTestUrl;
      final measured = <String, int>{};
      var cursor = 0;
      Future<void> worker() async {
        while (cursor < candidates.length) {
          final node = candidates[cursor++];
          final latency = await api.delay(node.tag, url, 3500);
          _recordLatency(node.tag, latency);
          if (latency != null) measured[node.tag] = latency;
        }
      }

      await Future.wait(
        List.generate(
          candidates.length < 4 ? candidates.length : 4,
          (_) => worker(),
        ),
      );
      if (measured.isEmpty) {
        _notify(
          _t('没有找到响应正常的备用节点', 'No responsive fallback node found'),
          error: true,
        );
        return;
      }
      String? bestTag;
      int? bestLatency;
      // Prefer same-region candidates if they are reasonably fast.
      final sameRegionBest =
          measured.entries
              .where(
                (e) => candidates.any(
                  (n) => n.tag == e.key && n.region.code == currentRegion,
                ),
              )
              .toList()
            ..sort((a, b) => a.value.compareTo(b.value));
      final allBest = measured.entries.toList()
        ..sort((a, b) => a.value.compareTo(b.value));
      if (sameRegionBest.isNotEmpty &&
          sameRegionBest.first.value <= allBest.first.value * 1.6) {
        bestTag = sameRegionBest.first.key;
        bestLatency = sameRegionBest.first.value;
      } else {
        bestTag = allBest.first.key;
        bestLatency = allBest.first.value;
      }
      await api.selectProxy(SingboxConfigCompiler.proxyTag, bestTag);
      final nextSettings = state.settings.copyWith(selectedNodeTag: bestTag);
      state = state.copyWith(
        settings: nextSettings,
        groupSelections: {...state.groupSelections, 'proxy': bestTag},
      );
      _persist();
      unawaited(
        _engine.updateNotificationDisplay(
          nodeName: state.activeNodeTag ?? bestTag,
          settings: state.settings,
        ),
      );
      await _refreshProxies();
      _scheduleExitIpRefresh(force: true);
      _notify(
        _ta('已切换到更稳线路：{0}（{1} ms）', 'Switched to a steadier line: {0} ({1} ms)', [bestTag, bestLatency]),
      );
    } catch (e) {
      _notify(_ta('换线失败：{0}', 'Smart switch failed: {0}', [e]), error: true);
    } finally {
      state = state.copyWith(switching: false);
    }
  }

  Future<void> closeConnection(String id) async {
    try {
      await _engine.clashApi.closeConnection(id);
      _telemetry.removeConnection(id);
    } catch (_) {}
  }

  Future<void> closeAllConnections() async {
    try {
      await _engine.clashApi.closeAllConnections();
      _telemetry.closeAllConnections();
    } catch (_) {}
  }

  Future<void> _refreshMemory() async {
    if (state.engineStatus != EngineStatus.connected) return;
    final core = await _engine.coreMemoryBytes();
    final memory = await _engine.processMemoryBreakdown();
    _telemetry.setMemory(
      core: core,
      rss: memory.total,
      ui: memory.ui,
      vpn: memory.vpn,
    );
  }

  // ---------------------------------------------------------------------------
  // Settings
  // ---------------------------------------------------------------------------

  static bool _runtimeAffecting(AppSettings a, AppSettings b) {
    return a.proxyMode != b.proxyMode ||
        a.mixedPort != b.mixedPort ||
        a.allowLan != b.allowLan ||
        a.clashApiPort != b.clashApiPort ||
        a.fakeIp != b.fakeIp ||
        a.ipv6 != b.ipv6 ||
        a.tunEnabled != b.tunEnabled ||
        a.tunMtu != b.tunMtu ||
        a.tunStrictRoute != b.tunStrictRoute ||
        a.systemProxy != b.systemProxy ||
        a.remoteDnsId != b.remoteDnsId ||
        a.directDnsId != b.directDnsId ||
        a.remoteDnsCustom != b.remoteDnsCustom ||
        a.directDnsCustom != b.directDnsCustom ||
        a.delayTestUrl != b.delayTestUrl ||
        a.useRuleSets != b.useRuleSets ||
        a.perAppMode != b.perAppMode ||
        !listEquals(a.perAppList, b.perAppList) ||
        a.tailscaleEnabled != b.tailscaleEnabled ||
        a.tailscaleAuthKey != b.tailscaleAuthKey ||
        a.tailscaleControlUrl != b.tailscaleControlUrl ||
        a.tailscaleHostname != b.tailscaleHostname ||
        a.tailscaleExitNode != b.tailscaleExitNode ||
        a.tailscaleAcceptRoutes != b.tailscaleAcceptRoutes;
  }

  void updateSettings(AppSettings next) {
    final prev = state.settings;
    if (mapEquals(prev.toJson(), next.toJson())) return;
    state = state.copyWith(settings: next);
    _persist();
    if (!prev.useRuleSets && next.useRuleSets) {
      unawaited(_prefetchMissingRuleSets());
    }
    final displayChanged =
        prev.language != next.language ||
        prev.proxyMode != next.proxyMode ||
        prev.notifyShowSpeed != next.notifyShowSpeed ||
        prev.notifyShowNode != next.notifyShowNode ||
        prev.clashApiPort != next.clashApiPort;
    if (Platform.isAndroid &&
        displayChanged &&
        state.engineStatus == EngineStatus.connected) {
      unawaited(
        _engine.updateNotificationDisplay(
          nodeName: state.activeNodeTag ?? '',
          settings: next,
        ),
      );
    }
    if (_runtimeAffecting(prev, next) &&
        state.engineStatus == EngineStatus.connected) {
      final forceRestart =
          prev.mixedPort != next.mixedPort ||
          prev.allowLan != next.allowLan ||
          prev.clashApiPort != next.clashApiPort ||
          prev.tunEnabled != next.tunEnabled ||
          prev.tunMtu != next.tunMtu ||
          prev.tunStrictRoute != next.tunStrictRoute ||
          prev.systemProxy != next.systemProxy ||
          prev.perAppMode != next.perAppMode ||
          !listEquals(prev.perAppList, next.perAppList);
      _scheduleRuntimeApply(forceRestart: forceRestart);
    }
  }

  void setProxyMode(ProxyMode mode) {
    if (state.settings.proxyMode == mode) return;
    updateSettings(state.settings.copyWith(proxyMode: mode));
  }

  void cycleProxyMode() {
    final next = switch (state.settings.proxyMode) {
      ProxyMode.rule => ProxyMode.global,
      ProxyMode.global => ProxyMode.direct,
      ProxyMode.direct => ProxyMode.rule,
    };
    setProxyMode(next);
    final label = switch (next) {
      ProxyMode.rule => _t('自动模式', 'Auto mode'),
      ProxyMode.global => _t('全局模式', 'Global mode'),
      ProxyMode.direct => _t('直连模式', 'Direct mode'),
    };
    _notify(_ta('已切换为{0}', 'Switched to {0}', [label]));
  }

  void setLanguage(String language) =>
      updateSettings(state.settings.copyWith(language: language));
  void setAccent(String accent) =>
      updateSettings(state.settings.copyWith(accent: accent));
  void setThemeMode(String mode) =>
      updateSettings(state.settings.copyWith(themeMode: mode));

  // ---------------------------------------------------------------------------
  // Subscriptions
  // ---------------------------------------------------------------------------

  String _uniqueSubscriptionName(String desired) {
    final names = state.subscriptions.map((s) => s.name).toSet();
    if (!names.contains(desired)) return desired;
    var i = 2;
    while (names.contains('$desired ($i)')) {
      i++;
    }
    return '$desired ($i)';
  }

  List<ProxyNode> _dedupeNodeNames(
    List<ProxyNode> incoming, {
    String? excludeSubscriptionId,
  }) {
    final used = <String>{};
    for (final sub in state.subscriptions) {
      if (sub.id == excludeSubscriptionId) continue;
      for (final n in sub.nodes) {
        used.add(n.name);
      }
    }
    final out = <ProxyNode>[];
    for (final node in incoming) {
      var name = node.name.trim().isEmpty
          ? '${node.type}-${node.server}:${node.port}'
          : node.name.trim();
      if (used.contains(name)) {
        var i = 2;
        while (used.contains('$name ($i)')) {
          i++;
        }
        name = '$name ($i)';
      }
      used.add(name);
      out.add(name == node.name ? node : node.withName(name));
    }
    return out;
  }

  String _uniqueGroupName(String desired, Set<String> pending) {
    final used = <String>{
      ...state.customGroups.map((g) => g.name),
      ...pending,
    };
    if (!used.contains(desired)) return desired;
    var i = 2;
    while (used.contains('$desired ($i)')) {
      i++;
    }
    return '$desired ($i)';
  }

  /// Maps an imported Clash profile (proxy-groups + rules) onto Routa custom
  /// groups and rules. Unsupported constructs are skipped and counted.
  ({int groups, int rules, int skipped}) _importClashProfile(
    ClashProfileSpec? profile,
    List<ProxyNode> parsedNodes,
    List<ProxyNode> storedNodes,
  ) {
    if (profile == null) return (groups: 0, rules: 0, skipped: 0);
    var skipped = 0;
    final nodeTagByName = <String, String>{};
    final count = parsedNodes.length < storedNodes.length ? parsedNodes.length : storedNodes.length;
    for (var i = 0; i < count; i++) {
      nodeTagByName[parsedNodes[i].name] = storedNodes[i].tag;
    }

    final specByName = <String, ClashGroupSpec>{};
    final groupIdByName = <String, String>{};
    final pendingNames = <String>{};
    for (final spec in profile.groups.take(50)) {
      if (specByName.containsKey(spec.name)) continue;
      specByName[spec.name] = spec;
      final name = _uniqueGroupName(spec.name, pendingNames);
      pendingNames.add(name);
      groupIdByName[spec.name] = newId('grp');
    }

    final groupMemberCache = <String, List<String>>{};
    final visiting = <String>{};
    List<String> resolveMembers(String groupName) {
      final cached = groupMemberCache[groupName];
      if (cached != null) return cached;
      if (!visiting.add(groupName)) return const [];
      final spec = specByName[groupName];
      if (spec == null) {
        visiting.remove(groupName);
        return const [];
      }
      final out = <String>[];
      for (final member in spec.proxies) {
        final nodeTag = nodeTagByName[member];
        if (nodeTag != null) {
          if (!out.contains(nodeTag)) out.add(nodeTag);
          continue;
        }
        if (specByName.containsKey(member)) {
          for (final tag in resolveMembers(member)) {
            if (!out.contains(tag)) out.add(tag);
          }
          continue;
        }
        skipped++;
      }
      visiting.remove(groupName);
      groupMemberCache[groupName] = out;
      return out;
    }

    final newGroups = <CustomNodeGroup>[];
    pendingNames.clear();
    for (final entry in groupIdByName.entries) {
      final spec = specByName[entry.key]!;
      final members = resolveMembers(entry.key);
      if (members.isEmpty) {
        skipped++;
        continue;
      }
      final displayName = _uniqueGroupName(spec.name, pendingNames);
      pendingNames.add(displayName);
      final kind = switch (spec.type) {
        'url-test' => NodeGroupKind.urltest,
        'fallback' => NodeGroupKind.fallback,
        'select' => NodeGroupKind.selector,
        _ => NodeGroupKind.selector,
      };
      if (spec.type != 'url-test' && spec.type != 'fallback' && spec.type != 'select') {
        skipped++;
      }
      newGroups.add(CustomNodeGroup(
        id: entry.value,
        name: displayName,
        kind: kind,
        nodeTags: members,
        interval: (spec.interval == null || spec.interval!.trim().isEmpty) ? '10m' : spec.interval!.trim(),
        tolerance: (spec.tolerance ?? 50) > 0 ? (spec.tolerance ?? 50) : 50,
      ));
    }
    final createdGroupIds = newGroups.map((g) => g.id).toSet();

    RouteTarget? resolveTarget(String raw) {
      final upper = raw.toUpperCase();
      if (upper == 'DIRECT') return RouteTarget.direct;
      if (upper == 'REJECT' || upper == 'REJECT-DROP' || upper == 'REJECT-TINYGIF') return RouteTarget.reject;
      if (upper == 'PASS') return null;
      final gid = groupIdByName[raw];
      if (gid != null && createdGroupIds.contains(gid)) return RouteTarget.group(gid);
      final nodeTag = nodeTagByName[raw];
      if (nodeTag != null) return RouteTarget.node(nodeTag);
      if (raw == 'PROXY' || raw == 'Proxy') return RouteTarget.proxy;
      return null;
    }

    final newRules = <CustomRule>[];
    RouteTarget? finalTarget;
    for (final rule in profile.rules.take(300)) {
      final target = resolveTarget(rule.target);
      if (rule.type == 'MATCH') {
        if (target != null) {
          finalTarget = target;
        } else {
          skipped++;
        }
        continue;
      }
      final MatchKind? kind = switch (rule.type) {
        'DOMAIN' => MatchKind.domain,
        'DOMAIN-SUFFIX' => MatchKind.domainSuffix,
        'DOMAIN-KEYWORD' => MatchKind.domainKeyword,
        'DOMAIN-REGEX' => MatchKind.domainRegex,
        'IP-CIDR' || 'IP-CIDR6' || 'DST-IP' => MatchKind.ipCidr,
        'DST-PORT' => MatchKind.port,
        'PROCESS-NAME' => MatchKind.processName,
        _ => null,
      };
      if (kind == null || target == null || rule.payload.trim().isEmpty) {
        skipped++;
        continue;
      }
      final payload = rule.payload.trim();
      if (RouteInspector.validateMatcher(kind, payload, isZh: true) != null) {
        skipped++;
        continue;
      }
      newRules.add(CustomRule(
        id: newId('rule'),
        enabled: true,
        matcher: RuleMatcher(kind, payload),
        target: target,
        note: 'Clash',
      ));
    }

    if (newGroups.isNotEmpty || newRules.isNotEmpty || finalTarget != null) {
      state = state.copyWith(
        customGroups: [...state.customGroups, ...newGroups],
        customRules: [...state.customRules, ...newRules],
        settings: finalTarget != null ? state.settings.copyWith(finalTarget: finalTarget) : state.settings,
      );
    }
    return (groups: newGroups.length, rules: newRules.length, skipped: skipped);
  }

  void _appendSubscription(Subscription sub) {
    state = state.copyWith(subscriptions: [...state.subscriptions, sub]);
    _persist();
  }

  Future<ParseResult> _parseWithProviders(
    String payload, {
    String? rootUrl,
    Set<String>? visited,
    int depth = 0,
  }) async {
    final result = SubscriptionParser.parse(payload);
    if (!result.hasRemoteProviders || depth >= 2) return result;
    final seen =
        visited ?? <String>{if (rootUrl != null && rootUrl.isNotEmpty) rootUrl};
    final nodes = List<ProxyNode>.of(result.nodes);
    final warnings = List<String>.of(result.warnings);
    const maxProviders = 10;
    var fetchedCount = 0;

    for (final provider in result.providerRefs) {
      if (fetchedCount >= maxProviders) {
        warnings.add('skipped remaining providers (limit $maxProviders)');
        break;
      }
      if (!seen.add(provider.url)) continue;
      fetchedCount++;
      try {
        final remote = await SubscriptionFetcher.fetch(provider.url);
        final nested = await _parseWithProviders(
          remote.payload,
          rootUrl: provider.url,
          visited: seen,
          depth: depth + 1,
        );
        for (final node in nested.nodes) {
          final renamed =
              (provider.prefix.isNotEmpty || provider.suffix.isNotEmpty)
              ? node.withName(
                  '${provider.prefix}${node.name}${provider.suffix}',
                )
              : node;
          nodes.add(renamed);
        }
        warnings.addAll(nested.warnings);
      } catch (e) {
        warnings.add('provider "${provider.name}" failed: $e');
      }
    }
    return ParseResult(
      nodes,
      warnings,
      result.format,
      result.providerRefs,
      result.isBase64,
      result.clashProfile,
    );
  }

  Future<(FetchedSubscription, ParseResult)> _fetchAndParseSubscription(
    String url, {
    String? userAgent,
    Map<String, String>? headers,
  }) async {
    FetchedSubscription? lastFetched;
    ParseResult? lastResult;
    final customUa = userAgent?.trim() ?? '';
    final candidates = customUa.isNotEmpty
        ? [customUa]
        : SubscriptionFetcher.userAgents;
    for (final ua in candidates) {
      try {
        final fetched = await SubscriptionFetcher.fetch(
          url,
          userAgent: ua,
          headers: headers,
        );
        lastFetched = fetched;
        final result = await _parseWithProviders(fetched.payload, rootUrl: url);
        lastResult = result;
        if (result.nodes.isNotEmpty) return (fetched, result);
      } on SubscriptionFetchException catch (e) {
        if (e.message.contains('HTTP 401') || e.message.contains('HTTP 404')) {
          rethrow;
        }
        if (customUa.isNotEmpty) rethrow;
        if (ua == candidates.last && lastFetched == null) {
          rethrow;
        }
      }
    }
    if (lastFetched != null && lastResult != null) {
      return (lastFetched, lastResult);
    }
    throw SubscriptionFetchException('Failed to fetch subscription');
  }

  Future<bool> addSubscriptionFromUrl(
    String rawUrl, {
    String? customName,
    String? userAgent,
    Map<String, String>? headers,
  }) async {
    final url = rawUrl.trim();
    if (url.isEmpty) return false;
    if (state.importing) return false;
    final ua = userAgent?.trim() ?? '';
    final extraHeaders = Map<String, String>.unmodifiable(
      headers ?? const <String, String>{},
    );
    state = state.copyWith(importing: true);
    try {
      final (fetched, result) = await _fetchAndParseSubscription(
        url,
        userAgent: ua,
        headers: extraHeaders,
      );
      if (result.nodes.isEmpty) {
        final detail = result.warnings.take(2).join('; ');
        _notify(
          _ta('订阅解析失败{0}', 'Failed to parse subscription{1}', [detail.isEmpty ? '' : '：$detail', detail.isEmpty ? '' : ': $detail']),
          error: true,
        );
        return false;
      }
      final host = Uri.tryParse(url)?.host ?? url;
      final fetchedTitle = fetched.title?.trim();
      final rawName = (customName != null && customName.trim().isNotEmpty)
          ? customName.trim()
          : ((fetchedTitle != null && fetchedTitle.isNotEmpty)
                ? fetchedTitle
                : host);
      final name = _uniqueSubscriptionName(rawName);
      final storedNodes = _dedupeNodeNames(result.nodes);
      final sub = Subscription(
        id: newId('sub'),
        name: name,
        kind: SubscriptionKind.remote,
        url: url,
        nodes: storedNodes,
        updatedAt: DateTime.now(),
        traffic: fetched.traffic,
        userAgent: ua,
        extraHeaders: extraHeaders,
      );
      final clash = _importClashProfile(result.clashProfile, result.nodes, storedNodes);
      _appendSubscription(sub);
      if (clash.groups > 0 || clash.rules > 0) _scheduleRuntimeApply();
      final fmt = result.format.label(_isZh);
      final clashText = clash.groups > 0 || clash.rules > 0
          ? _ta(' · 导入 {0} 个节点组 / {1} 条规则', ' · imported {0} groups / {1} rules', [clash.groups, clash.rules])
          : '';
      _notify(
        _ta('已添加「{0}」· {1} · {2} 个节点{3}', 'Added "{0}" · {1} · {2} nodes{3}', [name, fmt, sub.nodes.length, clashText]),
      );
      return true;
    } on SubscriptionFetchException catch (e) {
      _notify(
        _ta('订阅下载失败：{0}', 'Download failed: {0}', [e.message]),
        error: true,
      );
      return false;
    } catch (e) {
      _notify(_ta('订阅导入失败：{0}', 'Import failed: {0}', [e]), error: true);
      return false;
    } finally {
      state = state.copyWith(importing: false);
    }
  }

  Future<bool> importPayload(String payload, {String? customName}) async {
    if (payload.trim().isEmpty) {
      _notify(_t('内容为空', 'Payload is empty'), error: true);
      return false;
    }
    if (state.importing) return false;
    state = state.copyWith(importing: true);
    try {
      final result = await _parseWithProviders(payload);
      if (result.nodes.isEmpty) {
        final detail = result.warnings.take(2).join('; ');
        _notify(
          _ta('未识别到可用节点{0}', 'No supported nodes found{1}', [detail.isEmpty ? '' : '：$detail', detail.isEmpty ? '' : ': $detail']),
          error: true,
        );
        return false;
      }
      final now = DateTime.now();
      final stamp =
          '${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
      final rawName = (customName != null && customName.trim().isNotEmpty)
          ? customName.trim()
          : _ta('导入 {0}', 'Imported {0}', [stamp]);
      final name = _uniqueSubscriptionName(rawName);
      final storedNodes = _dedupeNodeNames(result.nodes);
      final sub = Subscription(
        id: newId('sub'),
        name: name,
        kind: SubscriptionKind.imported,
        nodes: storedNodes,
        updatedAt: now,
      );
      final clash = _importClashProfile(result.clashProfile, result.nodes, storedNodes);
      _appendSubscription(sub);
      if (clash.groups > 0 || clash.rules > 0) _scheduleRuntimeApply();
      final fmt = result.format.label(_isZh);
      final skipped = result.warnings.length + clash.skipped;
      final warnText = skipped == 0
          ? ''
          : _ta('（跳过 {0} 项）', ' ({0} skipped)', [skipped]);
      final clashText = clash.groups > 0 || clash.rules > 0
          ? _ta(' · 导入 {0} 个节点组 / {1} 条规则', ' · imported {0} groups / {1} rules', [clash.groups, clash.rules])
          : '';
      _notify(
        _ta('已导入「{0}」· {1} · {2} 个节点{3}{4}', 'Imported "{0}" · {1} · {2} nodes{3}{4}', [name, fmt, sub.nodes.length, clashText, warnText]),
      );
      return true;
    } finally {
      state = state.copyWith(importing: false);
    }
  }

  /// Loads a small offline demo subscription so the UI and routing engine can be
  /// explored without real credentials. Demo nodes are clearly labelled and will
  /// not connect to anything.
  void loadDemoData() {
    final existing = state.subscriptions.any(
      (s) => s.kind == SubscriptionKind.demo,
    );
    if (existing) {
      _notify(_t('示例订阅已存在', 'Demo subscription already exists'));
      return;
    }
    final links = <String>[
      'vless://11111111-2222-3333-4444-555555555555@demo-hk.example.com:443?encryption=none&security=reality&sni=www.example.com&fp=chrome&pbk=Z84nExamplePublicKeyPlaceholder000000000000000000000&sid=ab12&type=xhttp&host=cdn.example.com&path=%2Fxhttp&mode=auto#%F0%9F%87%AD%F0%9F%87%B0%20%E9%A6%99%E6%B8%AF%20Demo%20XHTTP',
      'vless://11111111-2222-3333-4444-555555555555@demo-jp.example.com:443?encryption=none&security=tls&sni=jp.example.com&type=ws&host=jp.example.com&path=%2Fws&fp=chrome#%F0%9F%87%AF%F0%9F%87%B5%20%E6%97%A5%E6%9C%AC%20Demo%20WS',
      'trojan://demo-password@demo-sg.example.com:443?sni=sg.example.com&type=grpc&serviceName=grpc#%F0%9F%87%B8%F0%9F%87%AC%20%E6%96%B0%E5%8A%A0%E5%9D%A1%20Demo%20GRPC',
      'hy2://demo-password@demo-us.example.com:8443?sni=us.example.com&insecure=1&obfs=salamander&obfs-password=demo#%F0%9F%87%BA%F0%9F%87%B8%20%E7%BE%8E%E5%9B%BD%20Demo%20HY2',
    ];
    final result = SubscriptionParser.parse(links.join('\n'));
    final nodes = _dedupeNodeNames(result.nodes)
        .map((n) => n.withName('${n.name} · Offline'))
        .toList();
    final sub = Subscription(
      id: newId('sub'),
      name: _uniqueSubscriptionName(_t('示例节点（离线）', 'Demo nodes (offline)')),
      kind: SubscriptionKind.demo,
      nodes: nodes,
      updatedAt: DateTime.now(),
    );
    _appendSubscription(sub);
    _notify(
      _t(
        '已载入示例数据：仅用于预览界面与分流，节点不可连接',
        'Demo data loaded: UI and routing preview only, nodes are not connectable',
      ),
    );
  }

  Future<void> removeSubscription(String id) async {
    final removedSub = state.subscriptions.where((s) => s.id == id).firstOrNull;
    final next = state.subscriptions.where((s) => s.id != id).toList();
    final removedTags = <String>{
      for (final n in removedSub?.nodes ?? const <ProxyNode>[]) n.tag,
    };
    final rewritten = _rewriteNodeReferences(
      subscriptions: next,
      rules: state.customRules,
      scenes: state.scenes,
      groups: state.customGroups,
      settings: state.settings,
      renamed: const {},
      removed: removedTags,
    );
    state = state.copyWith(
      subscriptions: next,
      customRules: rewritten.rules,
      scenes: rewritten.scenes,
      customGroups: rewritten.groups,
      settings: rewritten.settings,
    );
    _persist();
    _scheduleRuntimeApply();
    _notify(_t('已删除订阅', 'Subscription removed'));
  }

  /// Effective node pool for an arbitrary persisted configuration snapshot.
  static List<ProxyNode> _effectiveNodes(
    List<Subscription> subs,
    List<CustomNodeGroup> groups,
  ) {
    final out = <ProxyNode>[];
    final seen = <String>{};
    for (final sub in subs) {
      if (!sub.enabled) continue;
      for (final n in sub.nodes) {
        if (seen.add(n.tag)) out.add(n);
      }
    }
    final explicit = <String>{for (final g in groups) ...g.nodeTags};
    if (explicit.isNotEmpty) {
      for (final sub in subs) {
        if (sub.enabled) continue;
        for (final n in sub.nodes) {
          if (explicit.contains(n.tag) && seen.add(n.tag)) out.add(n);
        }
      }
    }
    return out;
  }

  AppSettings _sanitizeSelectedNode(
    AppSettings settings,
    List<Subscription> subs, [
    List<CustomNodeGroup>? groups,
  ]) {
    final tag = settings.selectedNodeTag;
    if (tag == null) return settings;
    final groupList = groups ?? state.customGroups;
    final nodes = _effectiveNodes(subs, groupList);
    if (tag == SingboxConfigCompiler.autoTag) {
      return nodes.isEmpty
          ? settings.copyWith(clearSelectedNode: true)
          : settings;
    }
    if (tag.startsWith('region-')) {
      final code = tag.substring('region-'.length);
      return nodes.any((n) => n.region.code == code)
          ? settings
          : settings.copyWith(clearSelectedNode: true);
    }
    if (tag.startsWith('group-')) {
      final id = tag.substring('group-'.length);
      final grp = groupList.where((g) => g.id == id).firstOrNull;
      final hasMembers = grp != null && grp.resolveMembers(nodes).isNotEmpty;
      return hasMembers ? settings : settings.copyWith(clearSelectedNode: true);
    }
    final exists = nodes.any((n) => n.tag == tag);
    return exists ? settings : settings.copyWith(clearSelectedNode: true);
  }

  static RouteTarget _rewriteTarget(
    RouteTarget target,
    Map<String, String> renamed,
    Set<String> removed,
  ) {
    if (target.kind != TargetKind.node) return target;
    final value = target.value;
    if (value == null) return target;
    final mapped = renamed[value];
    if (mapped != null) return RouteTarget.node(mapped);
    if (removed.contains(value)) return RouteTarget.proxy;
    return target;
  }

  ({
    List<CustomRule> rules,
    List<SceneCard> scenes,
    List<CustomNodeGroup> groups,
    AppSettings settings,
  })
  _rewriteNodeReferences({
    required List<Subscription> subscriptions,
    required List<CustomRule> rules,
    required List<SceneCard> scenes,
    required List<CustomNodeGroup> groups,
    required AppSettings settings,
    required Map<String, String> renamed,
    required Set<String> removed,
  }) {
    final nextRules = rules.map((r) {
      final t = _rewriteTarget(r.target, renamed, removed);
      return t == r.target ? r : r.copyWith(target: t);
    }).toList();
    final nextScenes = scenes.map((s) {
      final t = _rewriteTarget(s.target, renamed, removed);
      return t == s.target ? s : s.copyWith(target: t);
    }).toList();
    final nextGroups = groups.map((g) {
      final mapped = <String>[];
      final seen = <String>{};
      for (final tag in g.nodeTags) {
        if (removed.contains(tag)) continue;
        final next = renamed[tag] ?? tag;
        if (seen.add(next)) mapped.add(next);
      }
      final unchanged =
          mapped.length == g.nodeTags.length &&
          List.generate(
            mapped.length,
            (i) => mapped[i] == g.nodeTags[i],
          ).every((e) => e);
      return unchanged ? g : g.copyWith(nodeTags: mapped);
    }).toList();
    var nextSettings = settings;
    final selected = settings.selectedNodeTag;
    if (selected != null) {
      if (renamed.containsKey(selected)) {
        nextSettings = nextSettings.copyWith(
          selectedNodeTag: renamed[selected],
        );
      } else if (removed.contains(selected)) {
        nextSettings = nextSettings.copyWith(clearSelectedNode: true);
      }
    }
    final finalTarget = _rewriteTarget(settings.finalTarget, renamed, removed);
    if (finalTarget != settings.finalTarget) {
      nextSettings = nextSettings.copyWith(finalTarget: finalTarget);
    }
    nextSettings = _sanitizeSelectedNode(
      nextSettings,
      subscriptions,
      nextGroups,
    );
    return (
      rules: nextRules,
      scenes: nextScenes,
      groups: nextGroups,
      settings: nextSettings,
    );
  }

  Future<void> renameSubscription(String id, String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final next = state.subscriptions
        .map((s) => s.id == id ? s.copyWith(name: trimmed) : s)
        .toList();
    state = state.copyWith(subscriptions: next);
    _persist();
  }

  Future<void> toggleSubscription(String id, bool enabled) async {
    final next = state.subscriptions
        .map((s) => s.id == id ? s.copyWith(enabled: enabled) : s)
        .toList();
    final nextSettings = _sanitizeSelectedNode(state.settings, next);
    state = state.copyWith(subscriptions: next, settings: nextSettings);
    _persist();
    _scheduleRuntimeApply();
  }

  Future<bool> updateSubscription(
    String id, {
    bool silent = false,
    bool apply = true,
  }) async {
    final sub = state.subscriptions.where((s) => s.id == id).firstOrNull;
    if (sub == null) return false;
    if (sub.url == null) {
      if (!silent) {
        _notify(
          _t(
            '本地导入的订阅无法在线更新',
            'Locally imported subscriptions cannot be refreshed',
          ),
          error: true,
        );
      }
      return false;
    }
    try {
      final (fetched, result) = await _fetchAndParseSubscription(
        sub.url!,
        userAgent: sub.userAgent,
        headers: sub.extraHeaders,
      );
      if (result.nodes.isEmpty) {
        const detail = 'no supported nodes';
        _markSubscriptionUpdateFailure(id, detail);
        if (!silent) {
          _notify(
            _t('更新失败：订阅中没有可用节点', 'Update failed: no supported nodes'),
            error: true,
          );
        }
        return false;
      }
      if (!state.subscriptions.any((s) => s.id == id)) return false;
      final nodes = _dedupeNodeNames(result.nodes, excludeSubscriptionId: id);
      // Match old nodes to refreshed nodes by stable connection parameters so
      // renamed nodes keep their group / rule / scene / exit references.
      final oldNodes = sub.nodes;
      final oldByKey = <String, List<String>>{};
      for (final old in oldNodes) {
        oldByKey.putIfAbsent(_nodeIdentity(old), () => []).add(old.tag);
      }
      final usedOld = <String>{};
      final renamed = <String, String>{};
      for (final node in nodes) {
        final candidates = oldByKey[_nodeIdentity(node)];
        if (candidates == null) continue;
        String? matched;
        for (final candidate in candidates) {
          if (usedOld.add(candidate)) {
            matched = candidate;
            break;
          }
        }
        if (matched != null && matched != node.tag) renamed[matched] = node.tag;
      }
      final removed = <String>{
        for (final old in oldNodes)
          if (!usedOld.contains(old.tag)) old.tag,
      };
      final next = state.subscriptions
          .map(
            (s) => s.id == id
                ? s.copyWith(
                    nodes: nodes,
                    updatedAt: DateTime.now(),
                    traffic: fetched.traffic ?? s.traffic,
                    clearUpdateError: true,
                  )
                : s,
          )
          .toList();
      final rewritten = _rewriteNodeReferences(
        subscriptions: next,
        rules: state.customRules,
        scenes: state.scenes,
        groups: state.customGroups,
        settings: state.settings,
        renamed: renamed,
        removed: removed,
      );
      state = state.copyWith(
        subscriptions: next,
        customRules: rewritten.rules,
        scenes: rewritten.scenes,
        customGroups: rewritten.groups,
        settings: rewritten.settings,
      );
      _persist();
      if (!silent) {
        _notify(
          _ta('已更新「{0}」· {1} 个节点', 'Updated "{0}" · {1} nodes', [sub.name, nodes.length]),
        );
      }
      if (apply) _scheduleRuntimeApply();
      return true;
    } catch (e) {
      final message = e.toString();
      _markSubscriptionUpdateFailure(id, message);
      if (!silent) {
        _notify(_ta('更新失败：{0}', 'Update failed: {0}', [e]), error: true);
      } else {
        _engine.appendLog(
          'warning',
          'Auto-update failed for "${sub.name}": $e',
          'app',
        );
      }
      return false;
    }
  }

  /// Keeps the existing nodes of a subscription when a refresh fails, but
  /// records why so the UI can flag it until the next success.
  void _markSubscriptionUpdateFailure(String id, String message) {
    if (!state.subscriptions.any((s) => s.id == id)) return;
    final trimmed = message.length > 200 ? message.substring(0, 200) : message;
    final next = state.subscriptions
        .map((s) => s.id == id ? s.copyWith(lastUpdateError: trimmed) : s)
        .toList();
    state = state.copyWith(subscriptions: next);
    _persist();
  }

  /// Edits a subscription's display name, URL or fetch behaviour.
  void editSubscription(
    String id, {
    String? name,
    String? url,
    String? userAgent,
    Map<String, String>? extraHeaders,
    int? autoUpdateMinutes,
  }) {
    final sub = state.subscriptions.where((s) => s.id == id).firstOrNull;
    if (sub == null) return;
    final trimmedName = name?.trim();
    final trimmedUrl = url?.trim();
    final next = state.subscriptions
        .map(
          (s) => s.id == id
              ? s.copyWith(
                  name: (trimmedName != null && trimmedName.isNotEmpty)
                      ? trimmedName
                      : s.name,
                  url: (trimmedUrl != null && trimmedUrl.isNotEmpty)
                      ? trimmedUrl
                      : s.url,
                  userAgent: userAgent?.trim(),
                  extraHeaders: extraHeaders == null
                      ? null
                      : Map<String, String>.unmodifiable(extraHeaders),
                  autoUpdateMinutes: autoUpdateMinutes == null
                      ? null
                      : (autoUpdateMinutes < 0 ? 0 : autoUpdateMinutes),
                  clearUpdateError: true,
                )
              : s,
        )
        .toList();
    state = state.copyWith(subscriptions: next);
    _persist();
  }

  String _uniqueNodeName(String desired, {String? excludeTag}) {
    final used = <String>{};
    for (final sub in state.subscriptions) {
      for (final n in sub.nodes) {
        if (excludeTag != null && n.tag == excludeTag) continue;
        used.add(n.tag);
      }
    }
    var name = desired.trim();
    if (name.isEmpty) name = 'node';
    if (!used.contains(name)) return name;
    var i = 2;
    while (used.contains('$name ($i)')) {
      i++;
    }
    return '$name ($i)';
  }

  /// Adds a manually-created or edited node into the dedicated manual subscription.
  void addManualNode(ProxyNode node) {
    final desired = node.name.trim().isEmpty
        ? '${node.type}-${node.server}:${node.port}'
        : node.name.trim();
    final name = _uniqueNodeName(desired);
    final prepared = name == node.name ? node : node.withName(name);
    final subs = List<Subscription>.of(state.subscriptions);
    final idx = subs.indexWhere((s) => s.kind == SubscriptionKind.manual);
    if (idx < 0) {
      subs.add(
        Subscription(
          id: newId('sub'),
          name: _uniqueSubscriptionName(_t('手动节点', 'Manual nodes')),
          kind: SubscriptionKind.manual,
          nodes: [prepared],
          updatedAt: DateTime.now(),
        ),
      );
    } else {
      subs[idx] = subs[idx].copyWith(
        nodes: [...subs[idx].nodes, prepared],
        updatedAt: DateTime.now(),
      );
    }
    state = state.copyWith(subscriptions: subs);
    _persist();
    _scheduleRuntimeApply();
    _notify(_ta('已添加节点 {0}', 'Node {0} added', [name]));
  }

  /// Replaces an existing node (by tag) while keeping its subscription slot and
  /// rewriting any routing/group references when the node gets renamed.
  void updateNode(String originalTag, ProxyNode updated) {
    var replaced = false;
    var renamedTo = originalTag;
    final subs = state.subscriptions.map((s) {
      final i = s.nodes.indexWhere((n) => n.tag == originalTag);
      if (i < 0) return s;
      replaced = true;
      final desired = updated.name.trim().isEmpty
          ? originalTag
          : updated.name.trim();
      final name = _uniqueNodeName(desired, excludeTag: originalTag);
      final prepared = name == updated.name ? updated : updated.withName(name);
      renamedTo = prepared.tag;
      final nodes = List<ProxyNode>.of(s.nodes)..[i] = prepared;
      return s.copyWith(nodes: nodes, updatedAt: DateTime.now());
    }).toList();
    if (!replaced) {
      addManualNode(updated);
      return;
    }
    final renamed = renamedTo != originalTag;
    final rewritten = _rewriteNodeReferences(
      subscriptions: subs,
      rules: state.customRules,
      scenes: state.scenes,
      groups: state.customGroups,
      settings: state.settings,
      renamed: renamed ? {originalTag: renamedTo} : const {},
      removed: const {},
    );
    final latencies = Map<String, int?>.of(state.latencies)
      ..remove(originalTag)
      ..remove(renamedTo);
    final health = Map<String, List<bool>>.of(state.health)
      ..remove(originalTag)
      ..remove(renamedTo);
    final selections = renamed
        ? {
            for (final entry in state.groupSelections.entries)
              entry.key: entry.value == originalTag ? renamedTo : entry.value,
          }
        : state.groupSelections;
    state = state.copyWith(
      subscriptions: subs,
      customRules: rewritten.rules,
      scenes: rewritten.scenes,
      customGroups: rewritten.groups,
      settings: rewritten.settings,
      latencies: latencies,
      health: health,
      groupSelections: selections,
    );
    _persist();
    _scheduleRuntimeApply();
    _notify(_ta('已更新节点 {0}', 'Node {0} updated', [renamedTo]));
  }

  /// Removes a single node from its subscription. Empty manual subscriptions
  /// are removed together with the node; references are rewritten safely.
  void removeNode(String tag) {
    final sub = state.subscriptions
        .where((s) => s.nodes.any((n) => n.tag == tag))
        .firstOrNull;
    if (sub == null) return;
    final remaining = sub.nodes.where((n) => n.tag != tag).toList();
    final nextSubs = <Subscription>[];
    for (final s in state.subscriptions) {
      if (s.id != sub.id) {
        nextSubs.add(s);
      } else if (s.kind == SubscriptionKind.manual && remaining.isEmpty) {
        // Drop an empty manual subscription entirely.
      } else {
        nextSubs.add(s.copyWith(nodes: remaining, updatedAt: DateTime.now()));
      }
    }
    final rewritten = _rewriteNodeReferences(
      subscriptions: nextSubs,
      rules: state.customRules,
      scenes: state.scenes,
      groups: state.customGroups,
      settings: state.settings,
      renamed: const {},
      removed: {tag},
    );
    state = state.copyWith(
      subscriptions: nextSubs,
      customRules: rewritten.rules,
      scenes: rewritten.scenes,
      customGroups: rewritten.groups,
      settings: rewritten.settings,
      latencies: Map<String, int?>.of(state.latencies)..remove(tag),
      health: Map<String, List<bool>>.of(state.health)..remove(tag),
      groupSelections: {
        for (final entry in state.groupSelections.entries)
          if (entry.value != tag) entry.key: entry.value,
      },
    );
    _persist();
    _scheduleRuntimeApply();
    _notify(_ta('已删除节点 {0}', 'Node {0} removed', [tag]));
  }

  Future<void> updateAllSubscriptions() async {
    if (_updatingAllSubs) return;
    final remote = state.subscriptions.where((s) => s.url != null).toList();
    if (remote.isEmpty) {
      _notify(
        _t('没有可更新的远程订阅', 'No remote subscriptions to update'),
        error: true,
      );
      return;
    }
    _updatingAllSubs = true;
    var ok = 0;
    var failed = 0;
    try {
      for (final sub in remote) {
        final updated = await updateSubscription(
          sub.id,
          silent: true,
          apply: false,
        );
        if (updated) {
          ok++;
        } else {
          failed++;
        }
      }
    } finally {
      _updatingAllSubs = false;
    }
    _scheduleRuntimeApply();
    _notify(
      failed == 0
          ? _ta('已更新 {0} 个订阅', 'Updated {0} subscriptions', [ok])
          : _ta('更新完成：成功 {0}，失败 {1}', 'Updated {0}, failed {1}', [ok, failed]),
      error: ok == 0,
    );
  }

  Future<void> checkAutoUpdateSubscriptions() async {
    if (_autoUpdatingSubs || !state.settings.subAutoUpdate) return;
    final now = DateTime.now();
    final stale = state.subscriptions.where((s) {
      if (s.url == null || !s.enabled) return false;
      final minutes = s.autoUpdateMinutes;
      if (minutes <= 0) return false;
      return now.difference(s.updatedAt) > Duration(minutes: minutes);
    }).toList();
    if (stale.isEmpty) return;
    _autoUpdatingSubs = true;
    var changed = false;
    try {
      for (final sub in stale) {
        final before = state.subscriptions
            .where((s) => s.id == sub.id)
            .firstOrNull;
        if (before == null) continue;
        final beforeStamp = before.updatedAt;
        await updateSubscription(sub.id, silent: true, apply: false);
        final after = state.subscriptions
            .where((s) => s.id == sub.id)
            .firstOrNull;
        if (after != null && after.updatedAt != beforeStamp) changed = true;
      }
      if (changed) {
        _engine.appendLog('info', 'Subscriptions auto-updated', 'app');
        _scheduleRuntimeApply();
      }
    } finally {
      _autoUpdatingSubs = false;
    }
  }

  // ---------------------------------------------------------------------------
  // Rule sets
  // ---------------------------------------------------------------------------

  void _refreshRuleSetAvailability() {
    final map = <String, String>{
      for (final entry in RuleSetCatalog.entries)
        entry.id: _ruleSets.isAvailable(entry.id) ? 'ok' : 'idle',
      for (final c in state.customRuleSets)
        c.id: _ruleSets.isAvailable(c.id) ? 'ok' : 'idle',
    };
    state = state.copyWith(ruleSetStatus: map);
  }

  Future<void> _prefetchMissingRuleSets() async {
    if (!state.settings.useRuleSets) return;
    final missing = <String>{
      for (final e in RuleSetCatalog.entries)
        if (!_ruleSets.isAvailable(e.id)) e.id,
      for (final c in state.customRuleSets)
        if (c.url.trim().isNotEmpty && !_ruleSets.isAvailable(c.id)) c.id,
    };
    if (missing.isEmpty) return;
    await updateRuleSets(only: missing, notify: false);
  }

  Future<void> updateRuleSets({Set<String>? only, bool notify = true}) async {
    if (_updatingRuleSets) {
      if (only != null) _pendingRuleSetUpdates.addAll(only);
      if (notify) _notify(_t('规则集正在更新中…', 'Rule-sets are already updating…'));
      return;
    }
    _updatingRuleSets = true;
    _refreshRuleSetAvailability();
    try {
      final result = await _ruleSets.updateAll(
        only: only,
        customRuleSets: state.customRuleSets,
        onProgress: (id, status) {
          state = state.copyWith(
            ruleSetStatus: {...state.ruleSetStatus, id: status},
          );
        },
      );
      state = state.copyWith(lastRuleSetUpdate: DateTime.now());
      _refreshRuleSetAvailability();
      if (notify) {
        _notify(
          result.failed.isEmpty
              ? _ta('规则集更新完成：{0} 个', 'Rule-sets updated: {0}', [result.downloaded.length])
              : _ta('规则集更新完成：成功 {0}，失败 {1}', 'Rule-sets updated: {0} ok, {1} failed', [result.downloaded.length, result.failed.length]),
          error: result.downloaded.isEmpty && result.failed.isNotEmpty,
        );
      }
      if (result.downloaded.isNotEmpty) {
        await _applyRuntimeChanges();
      }
    } finally {
      _updatingRuleSets = false;
      if (_pendingRuleSetUpdates.isNotEmpty) {
        final pending = Set<String>.of(_pendingRuleSetUpdates);
        _pendingRuleSetUpdates.clear();
        unawaited(updateRuleSets(only: pending, notify: true));
      }
    }
  }

  Future<void> addCustomRuleSet({
    required String name,
    required String url,
  }) async {
    final trimmedUrl = url.trim();
    final uri = Uri.tryParse(trimmedUrl);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      _notify(
        _t('请输入有效的 http(s) 规则集链接', 'Enter a valid http(s) rule-set URL'),
        error: true,
      );
      return;
    }
    final trimmedName = name.trim();
    final rs = CustomRuleSet(
      id: newId('rs'),
      name: trimmedName.isEmpty ? (uri.host) : trimmedName,
      url: trimmedUrl,
    );
    state = state.copyWith(customRuleSets: [...state.customRuleSets, rs]);
    _persist();
    _refreshRuleSetAvailability();
    await updateRuleSets(only: {rs.id}, notify: true);
  }

  void removeCustomRuleSet(String id) {
    _ruleSets.remove(id);
    final nextScenes = state.scenes
        .map(
          (s) => s.ruleSetIds.contains(id)
              ? s.copyWith(
                  ruleSetIds: s.ruleSetIds.where((e) => e != id).toList(),
                )
              : s,
        )
        .toList();
    state = state.copyWith(
      customRuleSets: state.customRuleSets.where((c) => c.id != id).toList(),
      scenes: nextScenes,
    );
    _persist();
    _refreshRuleSetAvailability();
    _scheduleRuntimeApply();
    _notify(_t('已删除自定义规则集', 'Custom rule-set removed'));
  }

  // ---------------------------------------------------------------------------
  // Scenes, custom rules, final policy
  // ---------------------------------------------------------------------------

  void updateScene(SceneCard scene) {
    state = state.copyWith(
      scenes: state.scenes.map((s) => s.id == scene.id ? scene : s).toList(),
    );
    _persist();
    _scheduleRuntimeApply();
  }

  void toggleScene(String id) {
    final scene = state.sceneById(id);
    if (scene == null) return;
    updateScene(scene.copyWith(enabled: !scene.enabled));
  }

  void addScene(SceneCard scene) {
    state = state.copyWith(scenes: [...state.scenes, scene]);
    _persist();
    _scheduleRuntimeApply();
  }

  void deleteScene(String id) {
    final scene = state.sceneById(id);
    if (scene == null || scene.builtin) return;
    state = state.copyWith(
      scenes: state.scenes.where((s) => s.id != id).toList(),
    );
    _persist();
    _scheduleRuntimeApply();
  }

  void setFinalTarget(RouteTarget target) {
    if (state.settings.finalTarget == target) return;
    state = state.copyWith(
      settings: state.settings.copyWith(finalTarget: target),
    );
    _persist();
    _scheduleRuntimeApply();
  }

  void addCustomRule(CustomRule rule) {
    state = state.copyWith(customRules: [...state.customRules, rule]);
    _persist();
    _scheduleRuntimeApply();
  }

  void updateCustomRule(CustomRule rule) {
    state = state.copyWith(
      customRules: state.customRules
          .map((r) => r.id == rule.id ? rule : r)
          .toList(),
    );
    _persist();
    _scheduleRuntimeApply();
  }

  void toggleCustomRule(String id) {
    final rule = state.customRules.where((r) => r.id == id).firstOrNull;
    if (rule == null) return;
    updateCustomRule(rule.copyWith(enabled: !rule.enabled));
  }

  void deleteCustomRule(String id) {
    state = state.copyWith(
      customRules: state.customRules.where((r) => r.id != id).toList(),
    );
    _persist();
    _scheduleRuntimeApply();
  }

  /// [newIndex] follows the modern `onReorderItem` contract: it is already
  /// adjusted for the removed item.
  void reorderCustomRules(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= state.customRules.length) return;
    final next = List<CustomRule>.of(state.customRules);
    final item = next.removeAt(oldIndex);
    final target = newIndex.clamp(0, next.length);
    next.insert(target, item);
    state = state.copyWith(customRules: next);
    _persist();
    _scheduleRuntimeApply();
  }

  void setCustomRuleOrder(List<CustomRule> ordered) {
    state = state.copyWith(customRules: ordered);
    _persist();
    _scheduleRuntimeApply();
  }

  // ---------------------------------------------------------------------------
  // One-tap routing from live connections
  // ---------------------------------------------------------------------------

  RuleMatcher? _matcherForConnection(ConnectionInfo c) {
    final host = (c.host.isNotEmpty ? c.host : c.destinationIp)
        .trim()
        .toLowerCase();
    if (host.isEmpty) return null;
    if (RouteInspector.isIpLiteral(host)) {
      return RuleMatcher(
        MatchKind.ipCidr,
        host.contains(':') ? '$host/128' : '$host/32',
      );
    }
    return RuleMatcher(MatchKind.domainSuffix, host);
  }

  void addRuleForConnection(ConnectionInfo c, RouteTarget target) {
    final matcher = _matcherForConnection(c);
    if (matcher == null) {
      _notify(
        _t('该连接没有可用的域名或 IP', 'This connection has no domain or IP'),
        error: true,
      );
      return;
    }
    final dup = state.customRules.any(
      (r) => r.matcher == matcher && r.target == target,
    );
    if (dup) {
      _notify(_t('相同规则已存在', 'An identical rule already exists'));
      return;
    }
    final rule = CustomRule(
      id: newId('rule'),
      enabled: true,
      matcher: matcher,
      target: target,
      note: c.processLabel,
    );
    // Newest "always" rule goes to the top so it takes precedence immediately.
    state = state.copyWith(customRules: [rule, ...state.customRules]);
    _persist();
    _scheduleRuntimeApply();
    final targetLabel = MatchKindLabels.targetLabel(
      target,
      isZh: _isZh,
      regionLabel: (code) => Regions.byCode(code).label(_isZh),
      groupLabel: (id) => state.groupById(id)?.name ?? id,
    );
    _notify(
      _ta('已添加规则：{0} → {1}', 'Rule added: {0} → {1}', [matcher.value, targetLabel]),
    );
  }

  // ---------------------------------------------------------------------------
  // Custom node groups & per-app routing helpers
  // ---------------------------------------------------------------------------

  void addCustomGroup(CustomNodeGroup group) {
    state = state.copyWith(customGroups: [...state.customGroups, group]);
    _persist();
    _scheduleRuntimeApply();
    _notify(_ta('已新建节点组「{0}」', 'Created group "{0}"', [group.name]));
  }

  void updateCustomGroup(CustomNodeGroup group) {
    final next = state.customGroups
        .map((g) => g.id == group.id ? group : g)
        .toList();
    final effective = _effectiveNodes(state.subscriptions, next);
    final edited = next.where((g) => g.id == group.id).firstOrNull;
    final hasMembers =
        edited != null && edited.resolveMembers(effective).isNotEmpty;
    var nextSettings = state.settings;
    if (!hasMembers &&
        nextSettings.finalTarget.kind == TargetKind.group &&
        nextSettings.finalTarget.value == group.id) {
      nextSettings = nextSettings.copyWith(finalTarget: RouteTarget.proxy);
    }
    nextSettings = _sanitizeSelectedNode(
      nextSettings,
      state.subscriptions,
      next,
    );
    state = state.copyWith(customGroups: next, settings: nextSettings);
    _persist();
    _scheduleRuntimeApply();
    _notify(_ta('已更新节点组「{0}」', 'Updated group "{0}"', [group.name]));
  }

  void deleteCustomGroup(String id) {
    final nextGroups = state.customGroups.where((g) => g.id != id).toList();
    // Clean up any scene/rule/finalTarget that referenced this group so nothing dangles.
    final nextScenes = state.scenes
        .map(
          (s) => (s.target.kind == TargetKind.group && s.target.value == id)
              ? s.copyWith(target: RouteTarget.proxy)
              : s,
        )
        .toList();
    final nextRules = state.customRules
        .map(
          (r) => (r.target.kind == TargetKind.group && r.target.value == id)
              ? r.copyWith(target: RouteTarget.proxy)
              : r,
        )
        .toList();
    var nextSettings =
        (state.settings.finalTarget.kind == TargetKind.group &&
            state.settings.finalTarget.value == id)
        ? state.settings.copyWith(finalTarget: RouteTarget.proxy)
        : state.settings;
    if (state.settings.selectedNodeTag != null) {
      nextSettings = _sanitizeSelectedNode(
        nextSettings,
        state.subscriptions,
        nextGroups,
      );
    }
    state = state.copyWith(
      customGroups: nextGroups,
      scenes: nextScenes,
      customRules: nextRules,
      settings: nextSettings,
    );
    _persist();
    _scheduleRuntimeApply();
    _notify(_t('已删除节点组', 'Group deleted'));
  }

  /// Adds or updates a per-app routing rule (Android `package_name` / Windows
  /// `process_name`) targeting a node, custom node group, region, direct, or reject.
  void upsertAppRule({
    required String identifier,
    required RouteTarget target,
    required MatchKind kind,
    String note = '',
  }) {
    final trimmed = identifier.trim();
    if (trimmed.isEmpty) return;
    final invalid = RouteInspector.validateMatcher(kind, trimmed, isZh: _isZh);
    if (invalid != null) {
      _notify(invalid, error: true);
      return;
    }
    final idx = state.customRules.indexWhere(
      (r) =>
          r.matcher.kind == kind &&
          r.matcher.value.toLowerCase() == trimmed.toLowerCase(),
    );
    if (idx >= 0) {
      final updated = state.customRules[idx].copyWith(
        enabled: true,
        target: target,
        note: note.isNotEmpty ? note : state.customRules[idx].note,
      );
      final next = List<CustomRule>.of(state.customRules)..[idx] = updated;
      state = state.copyWith(customRules: next);
    } else {
      final rule = CustomRule(
        id: newId('rule'),
        enabled: true,
        matcher: RuleMatcher(kind, trimmed),
        target: target,
        note: note,
      );
      // Place per-app routes at the top so they take effect immediately.
      state = state.copyWith(customRules: [rule, ...state.customRules]);
    }
    _persist();
    _scheduleRuntimeApply();
    final label = MatchKindLabels.targetLabel(
      target,
      isZh: _isZh,
      regionLabel: (code) => Regions.byCode(code).label(_isZh),
      groupLabel: (id) => state.groupById(id)?.name ?? id,
    );
    _notify(
      _ta('已设置应用分流：{0} → {1}', 'App rule set: {0} → {1}', [note.isNotEmpty ? note : trimmed, label]),
    );
  }

  void addMatcherToScene(String sceneId, ConnectionInfo c) {
    final scene = state.sceneById(sceneId);
    if (scene == null) return;
    final matcher = _matcherForConnection(c);
    if (matcher == null) {
      _notify(
        _t('该连接没有可用的域名或 IP', 'This connection has no domain or IP'),
        error: true,
      );
      return;
    }
    if (scene.matchers.contains(matcher)) {
      _notify(
        _ta('该域名已在场景「{0}」中', 'Domain already exists in "{0}"', [scene.title(_isZh)]),
      );
      return;
    }
    updateScene(scene.copyWith(matchers: [...scene.matchers, matcher]));
    _notify(
      _ta('已将 {0} 归入「{1}」', 'Added {0} to "{1}"', [matcher.value, scene.title(_isZh)]),
    );
  }

  // ---------------------------------------------------------------------------
  // Diagnostics, backup, exit IP
  // ---------------------------------------------------------------------------

  void clearLogs() {
    _telemetry.clearLogs();
  }

  Future<ValidationOutcome> validateConfig() async {
    final compiled = _compile();
    final json = prettyJson(compiled.config);
    final path = '${_repo.runtimeDir}${Platform.pathSeparator}validate.json';
    final file = File(path);
    await file.writeAsString(json, flush: true);
    final check = await _engine.checkConfig(path);
    return ValidationOutcome(
      ok: check.ok,
      output: check.output,
      warnings: compiled.warnings,
      configJson: json,
    );
  }

  /// Serializes the current store as a portable backup payload.
  ///
  /// Credentials that are device-local (Tailscale auth key, WebDAV password)
  /// are stripped so backups can be safely uploaded or shared. Writing files is
  /// left to the system save dialog so exports don't accumulate hidden copies.
  String buildBackupJson() {
    final now = DateTime.now();
    final safeSettings = state.settings.copyWith(
      tailscaleAuthKey: '',
      webDavPassword: '',
    );
    final data = StoreData(
      settings: safeSettings,
      subscriptions: state.subscriptions,
      scenes: state.scenes,
      customRules: state.customRules,
      customGroups: state.customGroups,
      customRuleSets: state.customRuleSets,
    ).toJson();
    return prettyJson(<String, dynamic>{
      'app': 'routa',
      'exportedAt': now.toIso8601String(),
      ...data,
    });
  }

  Future<bool> importBackup(String text) async {
    try {
      final parsed = AppRepository.parseStoreJson(text);
      // Keep a reversible snapshot of the current state before replacing it.
      try {
        await BackupService.createLocalSnapshot(
          dir: Directory(_repo.backupsDir),
          payload: buildBackupJson(),
          retention: state.settings.backupRetentionCount,
        );
      } catch (_) {}
      if (state.engineStatus == EngineStatus.connected) {
        await _engine.stop();
      }
      // Backups strip device-local secrets; keep the existing values when the
      // imported payload leaves them empty.
      final mergedSettings = parsed.settings.copyWith(
        tailscaleAuthKey: parsed.settings.tailscaleAuthKey.isEmpty
            ? state.settings.tailscaleAuthKey
            : parsed.settings.tailscaleAuthKey,
        webDavPassword: parsed.settings.webDavPassword.isEmpty
            ? state.settings.webDavPassword
            : parsed.settings.webDavPassword,
      );
      final sanitized = _sanitizeSelectedNode(
        mergedSettings,
        parsed.subscriptions,
        parsed.customGroups,
      );
      state = state.copyWith(
        settings: sanitized,
        subscriptions: parsed.subscriptions,
        scenes: parsed.scenes,
        customRules: parsed.customRules,
        customGroups: parsed.customGroups,
        customRuleSets: parsed.customRuleSets,
        clearEngineError: true,
        clearEngineWarning: true,
        clearConfig: true,
        clearExitIp: true,
      );
      _refreshRuleSetAvailability();
      _persist();
      _notify(_t('已从备份恢复配置', 'Configuration restored from backup'));
      unawaited(_prefetchMissingRuleSets());
      return true;
    } catch (e) {
      _notify(_ta('备份解析失败：{0}', 'Invalid backup: {0}', [e]), error: true);
      return false;
    }
  }

  Future<List<NetworkCheckItem>> runNetworkCheck() async {
    final items = <NetworkCheckItem>[];
    final connected = state.engineStatus == EngineStatus.connected;
    items.add(NetworkCheckItem(
      zh: '内核状态',
      en: 'Core status',
      ok: connected,
      detail: connected
          ? '${state.coreVersion ?? 'core'} · ${state.settings.proxyMode.name}'
          : (state.engineError ?? state.engineStatus.name),
    ));

    final delayUrl = state.settings.delayTestUrl;
    final host = Uri.tryParse(delayUrl)?.host ?? 'www.gstatic.com';
    final sw = Stopwatch()..start();
    try {
      final addrs = await InternetAddress.lookup(host).timeout(const Duration(seconds: 5));
      sw.stop();
      items.add(NetworkCheckItem(
        zh: 'DNS 解析',
        en: 'DNS lookup',
        ok: addrs.isNotEmpty,
        detail: addrs.isEmpty ? host : '${addrs.first.address} · ${sw.elapsedMilliseconds} ms',
      ));
    } catch (e) {
      items.add(NetworkCheckItem(zh: 'DNS 解析', en: 'DNS lookup', ok: false, detail: e.toString()));
    }

    final (httpOk, status, httpDetail) = await NetProbe.httpStatus(delayUrl);
    items.add(NetworkCheckItem(
      zh: '网络连通性',
      en: 'Connectivity',
      ok: httpOk,
      detail: status > 0 ? 'HTTP $status · $httpDetail' : httpDetail,
    ));

    if (connected) {
      final map = await detectExitIp(silent: true);
      if (map == null) {
        items.add(const NetworkCheckItem(zh: '出口 IP', en: 'Exit IP', ok: false, detail: 'timeout / blocked'));
      } else {
        final q = map['query']?.toString() ?? '';
        final country = map['country']?.toString() ?? '';
        final city = map['city']?.toString() ?? '';
        items.add(NetworkCheckItem(
          zh: '出口 IP',
          en: 'Exit IP',
          ok: q.isNotEmpty,
          detail: [q, if (country.isNotEmpty) country, if (city.isNotEmpty) city].join(' · '),
        ));
      }
      final node = state.activeNodeTag;
      if (node != null) {
        try {
          final latency = await _engine.clashApi.delay(node, delayUrl, 5000);
          items.add(NetworkCheckItem(
            zh: '当前节点延迟',
            en: 'Active node latency',
            ok: latency != null,
            detail: latency != null ? '$latency ms · $node' : 'timeout · $node',
          ));
        } catch (e) {
          items.add(NetworkCheckItem(zh: '当前节点延迟', en: 'Active node latency', ok: false, detail: e.toString()));
        }
      }
    }
    return items;
  }

  /// Sanitized diagnostic text (no keys, passwords, node credentials or config JSON).
  String buildDiagnosticsReport() {
    final logs = ref.read(telemetryProvider).logs;
    final s = state.settings;
    final lines = <String>[
      'Routa diagnostics',
      'time: ${DateTime.now().toIso8601String()}',
      'platform: ${Platform.operatingSystem} ${Platform.operatingSystemVersion}',
      'engine: ${state.engineStatus.name}${state.engineError == null ? '' : ' (${state.engineError})'}',
      'core: ${state.coreVersion ?? '-'}',
      'mode: ${s.proxyMode.name} | mixed=${s.mixedPort} clash=${s.clashApiPort} allowLan=${s.allowLan}',
      'tun: mtu=${s.tunMtu} strict=${s.tunStrictRoute}',
      'dns: remote=${s.remoteDnsId} direct=${s.directDnsId} fakeIp=${s.fakeIp} ipv6=${s.ipv6}',
      'tailscale: ${s.tailscaleEnabled ? 'on' : 'off'}',
      'subscriptions: ${state.subscriptions.length} (enabled ${state.subscriptions.where((e) => e.enabled).length})',
      ...state.subscriptions.map((sub) => '- ${sub.name}: kind=${sub.kind.name} nodes=${sub.nodes.length} enabled=${sub.enabled}${sub.lastUpdateError == null ? '' : ' lastError=${sub.lastUpdateError}'}'),
      'scenes: ${state.scenes.length} | rules: ${state.customRules.length} | groups: ${state.customGroups.length} | ruleSets: ${state.customRuleSets.length}',
      'memory: core=${ref.read(telemetryProvider).coreMemoryBytes ?? '-'} app=${ref.read(telemetryProvider).processRssBytes ?? '-'}',
      'logs (${logs.length}):',
      ...logs.map((log) => '[${log.time.toIso8601String()}] [${log.level}] [${log.source}] ${log.message}'),
    ];
    return lines.join('\n');
  }

  Future<Map<String, dynamic>?> detectExitIp({bool silent = false}) async {
    if (state.checkingExitIp) return null;
    state = state.copyWith(checkingExitIp: true);
    final client = HttpClient();
    client.connectionTimeout = const Duration(seconds: 8);
    client.findProxy = (_) => 'PROXY 127.0.0.1:${state.settings.mixedPort}';
    try {
      final lang = tr('zh-CN', 'en');
      final req = await client
          .getUrl(
            Uri.parse(
              'http://ip-api.com/json/?fields=status,country,countryCode,regionName,city,query,isp&lang=$lang',
            ),
          )
          .timeout(const Duration(seconds: 8));
      final resp = await req.close().timeout(const Duration(seconds: 10));
      final body = await resp.transform(utf8.decoder).join();
      final json = jsonDecode(body);
      if (json is Map && json['query'] != null) {
        final map = Map<String, dynamic>.from(json);
        if (state.engineStatus == EngineStatus.connected) {
          state = state.copyWith(exitIp: map);
        }
        return map;
      }
      if (!silent) _notify(_t('出口检测失败', 'Exit IP check failed'), error: true);
      return null;
    } catch (e) {
      if (!silent) {
        _notify(
          _t(
            '出口检测失败：连接可能未建立',
            'Exit IP check failed: connection may not be established',
          ),
          error: true,
        );
      }
      return null;
    } finally {
      client.close(force: true);
      state = state.copyWith(checkingExitIp: false);
    }
  }
}
