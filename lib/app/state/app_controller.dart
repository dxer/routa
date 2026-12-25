import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/backup/backup_service.dart';
import '../../core/compiler/singbox_config_compiler.dart';
import '../../core/l10n.dart';
import '../../core/engine/android_vpn_channel.dart';
import '../../core/engine/clash_api.dart';
import '../../core/engine/engine_service.dart';
import '../../core/engine/latency_test_coordinator.dart';
import '../../core/models/app_settings.dart';
import '../../core/models/proxy_node.dart';
import '../../core/models/routing.dart';
import '../../core/models/subscription.dart';
import '../../core/parser/subscription_fetcher.dart';
import '../../core/parser/subscription_parser.dart';
import '../../core/routing/catalogs.dart';
import '../../core/routing/route_inspector.dart';
import '../../core/routing/rule_set_manager.dart';
import '../../core/utils/crash_log.dart';
import '../../core/utils/net_probe.dart';
import '../../core/utils/proxy_http.dart';
import '../../core/storage/app_repository.dart';

part 'app_controller_subscriptions.dart';
part 'app_controller_routing.dart';
part 'app_controller_diagnostics.dart';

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

enum NetworkCheckKind {
  coreStatus,
  dnsLookup,
  connectivity,
  exitIp,
  activeLatency,
}

class NetworkCheckItem {
  const NetworkCheckItem({
    required this.kind,
    required this.ok,
    this.detail,
  });
  final NetworkCheckKind kind;
  final bool ok;
  final String? detail;

  String label(bool isZh) {
    final l = L10n.resolve(isZh);
    return switch (kind) {
      NetworkCheckKind.coreStatus => l.network_core_status,
      NetworkCheckKind.dnsLookup => l.network_dns_lookup,
      NetworkCheckKind.connectivity => l.network_connectivity,
      NetworkCheckKind.exitIp => l.network_exit_ip,
      NetworkCheckKind.activeLatency => l.network_active_latency,
    };
  }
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
      uiMemoryBytes: clearMemory ? null : (uiMemoryBytes ?? this.uiMemoryBytes),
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
    // Home sparkline renders at most 30 samples; cap the buffer to match.
    if (next.length > 30) next.removeRange(0, next.length - 30);
    state = state.copyWith(
      traffic: next,
      sessionUp: state.sessionUp + sample.up,
      sessionDown: state.sessionDown + sample.down,
    );
  }

  void addLog(LogEntry entry) {
    final next = List<LogEntry>.of(state.logs)..add(entry);
    if (next.length > 500) next.removeRange(0, next.length - 500);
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

class AppController extends _AppControllerBase
    with
        _AppControllerSubscriptions,
        _AppControllerRouting,
        _AppControllerDiagnostics {}

abstract class _AppControllerBase extends Notifier<AppState> {
  void _refreshRuleSetAvailability();
  Future<void> _prefetchMissingRuleSets();
  String buildBackupJson();
  Future<void> checkAutoUpdateSubscriptions();
  Future<Map<String, dynamic>?> detectExitIp({bool silent = false});
  void _cancelExitIpCheck();
  Future<void> updateRuleSets({Set<String>? only, bool notify = true});
  Future<void> _ensureRuleSetsOnConnect();
  AppSettings _sanitizeSelectedNode(
    AppSettings settings,
    List<Subscription> subs, [
    List<CustomNodeGroup>? groups,
  ]);

  /// Successful latency values stay useful across restarts for 24h. Timeouts
  /// and failed probes are never persisted (except within the current session).
  static const Duration latencyCacheTtl = Duration(hours: 24);
  static const Duration latencyNetworkGrace = Duration(seconds: 15);

  late AppRepository _repo;
  late EngineService _engine;
  late RuleSetManager _ruleSets;
  late TelemetryNotifier _telemetry;
  final Map<String, int> _latencyMeasuredAt = {};
  final LatencyTestCoordinator _latencyTests = LatencyTestCoordinator();
  DateTime? _latencyGraceUntil;

  /// Exit IP probe generation/client state. Only the latest generation may
  /// mutate [AppState.exitIp] or clear [AppState.checkingExitIp].
  int _exitIpGeneration = 0;
  HttpClient? _exitIpClient;
  bool _exitIpRefreshPending = false;
  @visibleForTesting
  Future<Map<String, dynamic>?> Function(String language)? debugExitIpFetcher;

  final List<StreamSubscription<dynamic>> _subs = [];
  Timer? _prefetchTimer;
  Timer? _autoUpdateTimer;
  Timer? _startupSubCheckTimer;
  Timer? _applyDebounceTimer;
  Timer? _exitIpTimer;
  bool _startupTimersArmed = false;
  bool _prefetchPending = false;
  bool _subCheckPending = false;
  int _activeTabIndex = 0;
  bool _activityPageOpen = false;
  bool _updatingRuleSets = false;
  final Set<String> _pendingRuleSetUpdates = {};
  bool _autoUpdatingSubs = false;
  bool _updatingAllSubs = false;
  bool _coreRuleSetsCheckedOnConnect = false;

  bool get _isZh => state.settings.language == 'zh';

  AppLocalizations get _l10n => L10n.forCode(state.settings.language);

  bool get _inLatencyGrace =>
      _latencyGraceUntil != null &&
      DateTime.now().isBefore(_latencyGraceUntil!);

  void _markLatencyGrace([Duration duration = latencyNetworkGrace]) {
    _latencyGraceUntil = DateTime.now().add(duration);
  }

  @visibleForTesting
  void debugCancelLatencyTests() => _latencyTests.cancel();

  @visibleForTesting
  void debugMarkLatencyGrace({Duration duration = latencyNetworkGrace}) =>
      _markLatencyGrace(duration);

  @visibleForTesting
  bool get debugExitIpRefreshPending => _exitIpRefreshPending;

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
    final initialLatencies = _loadCachedLatencies(repo, store.subscriptions);
    final initialSettings = _sanitizeSelectedNode(
      store.settings,
      store.subscriptions,
      store.customGroups,
    );
    if (!mapEquals(initialSettings.toJson(), store.settings.toJson())) {
      Future<void>.microtask(_persist);
    }
    engine.setPowerSaver(initialSettings.powerSaver);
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
      _prefetchTimer?.cancel();
      _autoUpdateTimer?.cancel();
      _startupSubCheckTimer?.cancel();
      _applyDebounceTimer?.cancel();
      _exitIpTimer?.cancel();
      _latencyTests.cancel();
      _exitIpGeneration++;
      _exitIpClient?.close(force: true);
      _exitIpClient = null;
    });

    Future<void>.microtask(_afterInit);

    return AppState(
      settings: initialSettings,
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
      latencies: initialLatencies,
      ruleSetStatus: statusMap,
      appInForeground: false,
      connectedAt: info.status == EngineStatus.connected
          ? info.connectedAt
          : null,
    );
  }

  Future<void> _afterInit() async {
    _startupTimersArmed = true;
    _prefetchTimer = Timer(const Duration(milliseconds: 1500), () {
      if (state.settings.powerSaver && !state.appInForeground) {
        _prefetchPending = true;
        return;
      }
      unawaited(_prefetchMissingRuleSets());
    });
    _startupSubCheckTimer = Timer(const Duration(seconds: 3), () {
      if (state.settings.powerSaver && !state.appInForeground) {
        _subCheckPending = true;
        return;
      }
      unawaited(checkAutoUpdateSubscriptions());
    });
    if (Platform.isAndroid && state.engineStatus == EngineStatus.connected) {
      // Reconcile proxyMode if the user cycled it from the notification while
      // the UI process was killed.
      final st = await AndroidVpnChannel.getStatus();
      final nativeMode = switch (st.proxyMode) {
        'global' => ProxyMode.global,
        'direct' => ProxyMode.direct,
        'rule' => ProxyMode.rule,
        _ => null,
      };
      if (nativeMode != null && nativeMode != state.settings.proxyMode) {
        applyModeFromNotification(nativeMode, reload: false);
      }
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

  Map<String, int?> _loadCachedLatencies(
    AppRepository repo,
    List<Subscription> subscriptions,
  ) {
    final cached = repo.loadLatencyCache();
    if (cached.isEmpty) return const {};
    final validTags = <String>{
      for (final sub in subscriptions)
        for (final node in sub.nodes) node.tag,
    };
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final ttlMs = latencyCacheTtl.inMilliseconds;
    final out = <String, int?>{};
    for (final entry in cached.entries) {
      if (!validTags.contains(entry.key)) continue;
      final age = nowMs - entry.value.measuredAtMs;
      // Ignore expired entries and entries from a far-future clock.
      if (age > ttlMs || age < -const Duration(minutes: 5).inMilliseconds) {
        continue;
      }
      out[entry.key] = entry.value.latencyMs;
      _latencyMeasuredAt[entry.key] = entry.value.measuredAtMs;
    }
    return out;
  }

  Future<void> _persistLatencyCache() async {
    final validTags = <String>{
      for (final sub in state.subscriptions)
        for (final node in sub.nodes) node.tag,
    };
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final entries = <String, LatencyCacheEntry>{};
    for (final entry in state.latencies.entries) {
      final ms = entry.value;
      if (ms == null || !validTags.contains(entry.key)) continue;
      entries[entry.key] = LatencyCacheEntry(
        latencyMs: ms,
        measuredAtMs: _latencyMeasuredAt[entry.key] ?? nowMs,
      );
    }
    _latencyMeasuredAt.removeWhere(
      (tag, _) =>
          !validTags.contains(tag) ||
          !state.latencies.containsKey(tag) ||
          state.latencies[tag] == null,
    );
    try {
      await _repo.saveLatencyCache(entries);
    } catch (_) {}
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
    if (!connected) _cancelExitIpCheck();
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
      unawaited(_syncSessionTraffic());
      unawaited(_ensureRuleSetsOnConnect());
      if (state.exitIp == null) _requestExitIpRefresh();
      if (state.appInForeground &&
          state.settings.proxyMode != ProxyMode.direct) {
        final activeTag = state.activeNodeTag;
        if (activeTag != null && !state.latencies.containsKey(activeTag)) {
          unawaited(testNodeDelay(activeTag, automatic: true));
        }
      }
    } else if (info.status == EngineStatus.disconnected ||
        info.status == EngineStatus.error) {
      _coreRuleSetsCheckedOnConnect = false;
      _latencyTests.cancel();
      _exitIpRefreshPending = false;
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

  /// Live telemetry (traffic/logs/connections) is only needed on the Connect
  /// tab or while the Activity page is open. Other tabs drop all monitoring
  /// sockets and timers instead of polling in the background of the UI.
  void _syncMonitoringDesired() {
    // Power saver is opt-in: when disabled, live telemetry keeps running in
    // every tab and while backgrounded so returning never loses continuity.
    final desired = !state.settings.powerSaver ||
        (state.appInForeground &&
            (_activeTabIndex == 0 || _activityPageOpen));
    _engine.setMonitoringDesired(desired);
  }

  void setActiveTab(int index) {
    if (_activeTabIndex == index) {
      _syncMonitoringDesired();
      return;
    }
    _activeTabIndex = index;
    _syncMonitoringDesired();
    if (index == 0 &&
        state.appInForeground &&
        state.engineStatus == EngineStatus.connected) {
      unawaited(_syncSessionTraffic());
    }
  }

  void setActivityPageOpen(bool open) {
    if (_activityPageOpen == open) return;
    _activityPageOpen = open;
    _engine.setActivityPolling(open);
    _syncMonitoringDesired();
  }

  void _ensureAutoUpdateTimer() {
    final shouldRun = state.appInForeground || !state.settings.powerSaver;
    if (!shouldRun) {
      _autoUpdateTimer?.cancel();
      _autoUpdateTimer = null;
      return;
    }
    _autoUpdateTimer ??= Timer.periodic(const Duration(hours: 6), (_) {
      if (state.settings.powerSaver && !state.appInForeground) return;
      unawaited(checkAutoUpdateSubscriptions());
    });
  }

  void setForeground(bool foreground) {
    if (state.appInForeground == foreground) return;
    state = state.copyWith(appInForeground: foreground);
    _syncMonitoringDesired();
    if (foreground) {
      if (Platform.isAndroid) unawaited(_engine.refreshAndroidStatus());
      if (_exitIpRefreshPending && state.engineStatus == EngineStatus.connected) {
        _exitIpRefreshPending = false;
        _scheduleExitIpRefresh(force: true);
      }
      if (state.engineStatus == EngineStatus.connected) {
        if (_activeTabIndex == 1) _refreshProxies();
        if (_activeTabIndex == 0 || _activityPageOpen) {
          unawaited(_syncSessionTraffic());
        }
      }
      _ensureAutoUpdateTimer();
      if (_prefetchPending) {
        _prefetchPending = false;
        unawaited(_prefetchMissingRuleSets());
      }
      if (_subCheckPending) {
        _subCheckPending = false;
        unawaited(checkAutoUpdateSubscriptions());
      } else if (_startupTimersArmed &&
          !(_startupSubCheckTimer?.isActive ?? false)) {
        unawaited(checkAutoUpdateSubscriptions());
      }
    } else if (state.settings.powerSaver) {
      _autoUpdateTimer?.cancel();
      _autoUpdateTimer = null;
      if (_exitIpTimer?.isActive ?? false) {
        _exitIpTimer?.cancel();
        _exitIpTimer = null;
        _exitIpRefreshPending = true;
      }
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
      clashApiSecret: _engine.clashApiSecret,
      forceTun: Platform.isAndroid,
    );
  }

  String previewConfig() {
    final compiled = _compile();
    final copy = Map<String, dynamic>.from(compiled.config);
    final exp = copy['experimental'];
    if (exp is Map) {
      final expCopy = Map<String, dynamic>.from(exp);
      final api = expCopy['clash_api'];
      if (api is Map && api.containsKey('secret')) {
        expCopy['clash_api'] = {
          ...Map<String, dynamic>.from(api),
          'secret': '***',
        };
      }
      copy['experimental'] = expCopy;
    }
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
          ? _l10n.core_binary_still_not_found_d9dbf4
          : _l10n.core_detected_arg0_dbf512(l10nArg(_engine.coreVersion ?? '')),
      error: _engine.corePath == null,
    );
  }

  Future<void> toggleConnection() async {
    switch (state.engineStatus) {
      case EngineStatus.connected:
      case EngineStatus.connecting:
        await disconnect();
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
        _l10n.import_and_enable_a_subscription_fir_06937e,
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
      _markLatencyGrace();
      _requestExitIpRefresh(force: true);
    } catch (e) {
      final message = EngineService.humanizeError(e.toString(), isZh: _isZh);
      _engine.appendLog('error', 'Apply config failed: $e', 'app');
      _notify(
        _l10n.failed_to_apply_config_arg0_03e53f(l10nArg(message)),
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
  // Proxies and delay tests
  // ---------------------------------------------------------------------------

  /// Refreshes selector-group runtime selections from the core Clash API.
  /// Called on tab changes/connect instead of a global 5-second poll.
  Future<void> refreshProxies() => _refreshProxies();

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

  bool _selectableProxyTag(String tag) => state.findNode(tag) != null;

  String? _inferScopeForNode(String? tag) {
    if (tag == null || tag.isEmpty) return null;
    for (final sub in state.subscriptions) {
      if (!sub.enabled) continue;
      if (sub.nodes.any((n) => n.tag == tag)) return 'sub:${sub.id}';
    }
    for (final group in state.customGroups) {
      if (group.resolveMembers(state.enabledNodes).contains(tag)) {
        return 'grp:${group.id}';
      }
    }
    return null;
  }

  String? _scopeContainingNode(String? scopeKey, String tag) {
    final key = scopeKey?.trim() ?? '';
    if (key.startsWith('sub:')) {
      final id = key.substring('sub:'.length);
      final sub = state.subscriptions.where((s) => s.id == id).firstOrNull;
      return sub != null &&
              sub.enabled &&
              sub.nodes.any((n) => n.tag == tag)
          ? key
          : null;
    }
    if (key.startsWith('grp:')) {
      final id = key.substring('grp:'.length);
      final group = state.groupById(id);
      if (group == null) return null;
      return group.resolveMembers(state.enabledNodes).contains(tag)
          ? key
          : null;
    }
    return null;
  }

  String _proxyTargetLabel(String tag) {
    return state.findNode(tag)?.name ?? tag;
  }

  Future<void> selectTarget(
    String targetTag, {
    String group = 'proxy',
    String? scope,
  }) async {
    final isProxyGroup = group == SingboxConfigCompiler.proxyTag;
    if (isProxyGroup && _selectableProxyTag(targetTag)) {
      final resolvedScope =
          _scopeContainingNode(scope, targetTag) ??
          _inferScopeForNode(targetTag) ??
          '';
      final nextSettings = state.settings.copyWith(
        selectedNodeTag: targetTag,
        selectedScope: resolvedScope,
      );
      if (nextSettings.selectedNodeTag != state.settings.selectedNodeTag ||
          nextSettings.selectedScope != state.settings.selectedScope) {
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
          _l10n.connect_first_to_switch_this_group_7ef4fb,
          error: true,
        );
      } else {
        _notify(
          _l10n.exit_set_arg0_dd4c2a(l10nArg(_proxyTargetLabel(targetTag))),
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
          _l10n.switched_to_arg0_c1b3ac(l10nArg(_proxyTargetLabel(targetTag))),
        );
      }
      await _refreshProxies();
      if (isProxyGroup) _requestExitIpRefresh(force: true);
    } catch (e) {
      _notify(_l10n.switch_failed_arg0_31cb58(l10nArg(e)), error: true);
    }
  }

  /// Handles a real underlying network switch reported by the Android VPN
  /// process (Wi-Fi <-> cellular, offline -> online). Transient probe failures
  /// during the switch should not overwrite good latency results.
  void onNetworkChanged() {
    _markLatencyGrace();
    _requestExitIpRefresh(force: true);
  }

  /// Schedules an exit-IP probe only when background work is allowed. Power
  /// saver pauses probes in the background; the pending flag defers the
  /// refresh until [setForeground] resumes the UI.
  void _requestExitIpRefresh({bool force = false}) {
    if (state.engineStatus != EngineStatus.connected) return;
    if (state.appInForeground || !state.settings.powerSaver) {
      _exitIpRefreshPending = false;
      _scheduleExitIpRefresh(force: force);
      return;
    }
    _exitIpRefreshPending = true;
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
    if (latencyMs == null && _inLatencyGrace) return;
    final latencies = Map<String, int?>.of(state.latencies)..[tag] = latencyMs;
    final health = Map<String, List<bool>>.of(state.health);
    final next = List<bool>.of(health[tag] ?? const [])..add(latencyMs != null);
    if (next.length > 5) next.removeRange(0, next.length - 5);
    health[tag] = next;
    if (latencyMs != null) {
      _latencyMeasuredAt[tag] = DateTime.now().millisecondsSinceEpoch;
    } else {
      _latencyMeasuredAt.remove(tag);
    }
    state = state.copyWith(latencies: latencies, health: health);
  }

  Future<int?> testNodeDelay(String tag, {bool automatic = false}) async {
    if (state.engineStatus != EngineStatus.connected) {
      _notify(_l10n.connect_first_to_test_latency_2a9c04, error: true);
      return null;
    }
    final url = state.settings.delayTestUrl;
    final epoch = _latencyTests.epoch;
    final latency = await _latencyTests.run(
      tag: tag,
      url: url,
      action: () => _engine.clashApi.delay(tag, url, 5000),
    );
    if (!_latencyTests.isCurrent(epoch)) return null;
    // Silent auto probes during connect can fail transiently; they must not
    // turn an untested/cached node into a red "timeout" on restart.
    if (automatic && latency == null) return null;
    _recordLatency(tag, latency);
    await _persistLatencyCache();
    return latency;
  }

  static const int _bulkDelayTimeoutMs = 3500;
  static const int _bulkDelayConcurrency = 12;

  Future<void> testGroupDelay(String groupTag) async {
    if (state.engineStatus != EngineStatus.connected) {
      _notify(_l10n.connect_first_to_test_latency_2a9c04, error: true);
      return;
    }
    if (state.testingDelays) return;
    state = state.copyWith(testingDelays: true);
    final epoch = _latencyTests.epoch;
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
      if (!_latencyTests.isCurrent(epoch)) return;
      if (results.isNotEmpty) {
        for (final node in targets) {
          final latency = await _latencyTests.run(
            tag: node.tag,
            url: url,
            action: () async => results[node.tag],
          );
          if (!_latencyTests.isCurrent(epoch)) return;
          _recordLatency(node.tag, latency);
        }
      } else {
        // Selector groups may not support group delay on every fork build; fall back
        // to bounded per-node concurrency.
        var cursor = 0;
        Future<void> worker() async {
          while (cursor < targets.length) {
            final node = targets[cursor++];
            final latency = await _latencyTests.run(
              tag: node.tag,
              url: url,
              action: () => api.delay(node.tag, url, _bulkDelayTimeoutMs),
            );
            if (!_latencyTests.isCurrent(epoch)) return;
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
      if (_latencyTests.isCurrent(epoch)) await _persistLatencyCache();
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
    final epoch = _latencyTests.epoch;
    var cursor = 0;
    Future<void> worker() async {
      while (cursor < runnable.length) {
        final node = runnable[cursor++];
        final latency = await _latencyTests.run(
          tag: node.tag,
          url: url,
          action: () => api.delay(node.tag, url, _bulkDelayTimeoutMs),
        );
        if (!_latencyTests.isCurrent(epoch)) return;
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
    await _persistLatencyCache();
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

  /// Refreshes memory diagnostics on demand from the diagnostics page.
  Future<void> refreshMemory() => _refreshMemory();

  Future<void> _refreshMemory() async {
    if (state.engineStatus != EngineStatus.connected) return;
    try {
      final core = await _engine.coreMemoryBytes();
      final memory = await _engine.processMemoryBreakdown();
      _telemetry.setMemory(
        core: core,
        rss: memory.total,
        ui: memory.ui,
        vpn: memory.vpn,
      );
    } catch (_) {
      // Memory telemetry is best-effort; keep the last snapshot on failure.
    }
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
        a.strictDns != b.strictDns ||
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
    if (prev.powerSaver != next.powerSaver) {
      _engine.setPowerSaver(next.powerSaver);
      if (Platform.isAndroid) {
        unawaited(AndroidVpnChannel.setBackgroundRelease(next.powerSaver));
      }
      _syncMonitoringDesired();
      _ensureAutoUpdateTimer();
    }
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
      final onlySystemProxyChanged =
          Platform.isWindows &&
          prev.systemProxy != next.systemProxy &&
          !_runtimeAffecting(
            prev.copyWith(systemProxy: next.systemProxy),
            next,
          );
      if (onlySystemProxyChanged) {
        unawaited(_engine.setSystemProxyEnabled(next.systemProxy));
        return;
      }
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
      ProxyMode.rule => _l10n.auto_mode_c9bc16,
      ProxyMode.global => _l10n.global_mode_e5160a,
      ProxyMode.direct => _l10n.direct_mode_350877,
    };
    _notify(_l10n.switched_to_arg0_f51780(l10nArg(label)));
  }

  /// Syncs a silent mode switch initiated from the Android notification action.
  /// When [reload] is false, `:vpn` already patched the active route so we only
  /// persist `store.json` without triggering a duplicate hot reload.
  void applyModeFromNotification(ProxyMode mode, {bool reload = false}) {
    if (state.settings.proxyMode == mode) return;
    if (reload) {
      updateSettings(state.settings.copyWith(proxyMode: mode));
      return;
    }
    state = state.copyWith(settings: state.settings.copyWith(proxyMode: mode));
    _persist();
  }

  void setLanguage(String language) =>
      updateSettings(state.settings.copyWith(language: language));
  void setAccent(String accent) =>
      updateSettings(state.settings.copyWith(accent: accent));
  void setThemeMode(String mode) =>
      updateSettings(state.settings.copyWith(themeMode: mode));

  /// Test-only: marks the engine as connected without spawning a core, so
  /// widget tests can lock in the connected home layout.
  @visibleForTesting
  void debugSetConnected({
    DateTime? connectedAt,
    int? latency,
    Map<String, dynamic>? exitIp,
    String? corePath,
  }) {
    final node = state.enabledNodes.firstOrNull;
    state = state.copyWith(
      engineStatus: EngineStatus.connected,
      connectedAt: connectedAt ?? DateTime.now(),
      latencies: node == null || latency == null
          ? null
          : {...state.latencies, node.tag: latency},
      exitIp: exitIp,
      corePath: corePath,
    );
  }
}
