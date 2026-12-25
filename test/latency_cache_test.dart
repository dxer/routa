import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:routa/app/state/app_controller.dart';
import 'package:routa/core/engine/clash_api.dart';
import 'package:routa/core/engine/engine_service.dart';
import 'package:routa/core/models/app_settings.dart';
import 'package:routa/core/models/proxy_node.dart';
import 'package:routa/core/models/subscription.dart';
import 'package:routa/core/routing/rule_set_manager.dart';
import 'package:routa/core/storage/app_repository.dart';

class _FakeClashApi extends ClashApi {
  _FakeClashApi(this.results, {this.onDelay}) : super(port: 1);

  final Map<String, int?> results;
  final Future<int?> Function(String proxy, String url, int timeoutMs)? onDelay;
  final List<String> delayCalls = [];

  @override
  Future<int?> delay(String proxy, String url, int timeoutMs) async {
    delayCalls.add(proxy);
    final handler = onDelay;
    if (handler != null) return handler(proxy, url, timeoutMs);
    return results[proxy];
  }
}

class _FakeEngineService extends EngineService {
  _FakeEngineService({
    required super.repo,
    required super.ruleSets,
    required this.api,
  });

  final _FakeClashApi api;

  @override
  ClashApi get clashApi => api;
}

ProxyNode _node(String tag) => ProxyNode.fromOutbound({
  'type': 'trojan',
  'tag': tag,
  'server': '$tag.example.com',
  'server_port': 443,
  'password': 'pw',
});

Future<({Directory dir, AppRepository repo, String subId})> _repoWithNodes(
  List<ProxyNode> nodes, {
  String? url,
}) async {
  final dir = Directory.systemTemp.createTempSync('routa_latency_cache_test_');
  final repo = await AppRepository.load(overrideDataDir: dir.path);
  const subId = 's1';
  await repo.save(
    StoreData(
      settings: const AppSettings(),
      subscriptions: [
        Subscription(
          id: subId,
          name: 'Test Sub',
          kind: url == null ? SubscriptionKind.imported : SubscriptionKind.remote,
          url: url,
          nodes: nodes,
          updatedAt: DateTime.now(),
        ),
      ],
      scenes: const [],
      customRules: const [],
    ),
  );
  return (dir: dir, repo: repo, subId: subId);
}

Future<void> _cleanup(Directory dir) async {
  for (var i = 0; i < 4; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
    try {
      if (dir.existsSync()) dir.deleteSync(recursive: true);
      return;
    } catch (_) {}
  }
}

void main() {
  test('latency cache round-trips and tolerates malformed files', () async {
    final dir = Directory.systemTemp.createTempSync('routa_latency_repo_test_');
    addTearDown(() => _cleanup(dir));
    final repo = await AppRepository.load(overrideDataDir: dir.path);
    final now = DateTime.now().millisecondsSinceEpoch;

    await repo.saveLatencyCache({
      'HK': LatencyCacheEntry(latencyMs: 123, measuredAtMs: now),
    });
    final loaded = repo.loadLatencyCache();
    expect(loaded['HK']?.latencyMs, 123);
    expect(loaded['HK']?.measuredAtMs, now);

    File(repo.latencyCachePath).writeAsStringSync('{not-json');
    expect(repo.loadLatencyCache(), isEmpty);
  });

  test('latency cache restores fresh entries and drops expired or orphan tags', () async {
    final hk = _node('HK');
    final jp = _node('JP');
    final setup = await _repoWithNodes([hk, jp]);
    addTearDown(() => _cleanup(setup.dir));
    final repo = setup.repo;
    final now = DateTime.now().millisecondsSinceEpoch;
    await repo.saveLatencyCache({
      hk.tag: LatencyCacheEntry(latencyMs: 120, measuredAtMs: now),
      jp.tag: LatencyCacheEntry(
        latencyMs: 240,
        measuredAtMs: now - const Duration(hours: 25).inMilliseconds,
      ),
      'orphan-tag': LatencyCacheEntry(latencyMs: 99, measuredAtMs: now),
    });

    final ruleSets = RuleSetManager(setup.dir);
    final engine = _FakeEngineService(
      repo: repo,
      ruleSets: ruleSets,
      api: _FakeClashApi(const {}),
    );
    final container = ProviderContainer(
      overrides: [
        repositoryProvider.overrideWithValue(repo),
        ruleSetManagerProvider.overrideWithValue(ruleSets),
        engineProvider.overrideWithValue(engine),
      ],
    );
    addTearDown(() async {
      container.dispose();
      await engine.dispose();
    });

    final state = container.read(appControllerProvider);
    expect(state.latencies[hk.tag], 120);
    expect(state.latencies.containsKey(jp.tag), isFalse);
    expect(state.latencies.containsKey('orphan-tag'), isFalse);
  });

  test('line-page batch tests persist successes and omit timeouts', () async {
    final hk = _node('HK');
    final jp = _node('JP');
    final us = _node('US');
    final setup = await _repoWithNodes([hk, jp, us]);
    addTearDown(() => _cleanup(setup.dir));
    final repo = setup.repo;
    final ruleSets = RuleSetManager(setup.dir);
    final engine = _FakeEngineService(
      repo: repo,
      ruleSets: ruleSets,
      api: _FakeClashApi({hk.tag: 180, jp.tag: null, us.tag: 95}),
    );
    final container = ProviderContainer(
      overrides: [
        repositoryProvider.overrideWithValue(repo),
        ruleSetManagerProvider.overrideWithValue(ruleSets),
        engineProvider.overrideWithValue(engine),
      ],
    );
    addTearDown(() async {
      container.dispose();
      await engine.dispose();
    });
    final ctrl = container.read(appControllerProvider.notifier);
    ctrl.debugSetConnected(connectedAt: DateTime.now());

    await ctrl.testNodesDelay([hk, jp, us]);

    final state = container.read(appControllerProvider);
    expect(state.latencies[hk.tag], 180);
    expect(state.latencies.containsKey(jp.tag), isTrue);
    expect(state.latencies[jp.tag], isNull);
    expect(state.latencies[us.tag], 95);

    final persisted = repo.loadLatencyCache();
    expect(persisted[hk.tag]?.latencyMs, 180);
    expect(persisted[us.tag]?.latencyMs, 95);
    // Timeouts are current-session UI state only; they must not turn into a
    // permanent cached result after restart.
    expect(persisted.containsKey(jp.tag), isFalse);
  });

  test('automatic probe failure preserves cached latency; manual timeout clears it', () async {
    final hk = _node('HK');
    final setup = await _repoWithNodes([hk]);
    addTearDown(() => _cleanup(setup.dir));
    final repo = setup.repo;
    final now = DateTime.now().millisecondsSinceEpoch;
    await repo.saveLatencyCache({
      hk.tag: LatencyCacheEntry(latencyMs: 120, measuredAtMs: now),
    });
    final ruleSets = RuleSetManager(setup.dir);
    final engine = _FakeEngineService(
      repo: repo,
      ruleSets: ruleSets,
      api: _FakeClashApi({hk.tag: null}),
    );
    final container = ProviderContainer(
      overrides: [
        repositoryProvider.overrideWithValue(repo),
        ruleSetManagerProvider.overrideWithValue(ruleSets),
        engineProvider.overrideWithValue(engine),
      ],
    );
    addTearDown(() async {
      container.dispose();
      await engine.dispose();
    });
    final ctrl = container.read(appControllerProvider.notifier);
    ctrl.debugSetConnected(connectedAt: DateTime.now());

    await ctrl.testNodeDelay(hk.tag, automatic: true);
    var state = container.read(appControllerProvider);
    expect(state.latencies[hk.tag], 120);
    expect(repo.loadLatencyCache()[hk.tag]?.latencyMs, 120);

    await ctrl.testNodeDelay(hk.tag);
    state = container.read(appControllerProvider);
    expect(state.latencies.containsKey(hk.tag), isTrue);
    expect(state.latencies[hk.tag], isNull);
    expect(repo.loadLatencyCache().containsKey(hk.tag), isFalse);
  });
  test('concurrent manual and batch probes share one in-flight request', () async {
    final hk = _node('HK');
    final setup = await _repoWithNodes([hk]);
    addTearDown(() => _cleanup(setup.dir));
    final repo = setup.repo;
    final completer = Completer<int?>();
    var calls = 0;
    final api = _FakeClashApi(
      {},
      onDelay: (proxy, url, timeoutMs) {
        calls++;
        return completer.future;
      },
    );
    final ruleSets = RuleSetManager(setup.dir);
    final engine = _FakeEngineService(
      repo: repo,
      ruleSets: ruleSets,
      api: api,
    );
    final container = ProviderContainer(
      overrides: [
        repositoryProvider.overrideWithValue(repo),
        ruleSetManagerProvider.overrideWithValue(ruleSets),
        engineProvider.overrideWithValue(engine),
      ],
    );
    addTearDown(() async {
      container.dispose();
      await engine.dispose();
    });
    final ctrl = container.read(appControllerProvider.notifier);
    ctrl.debugSetConnected(connectedAt: DateTime.now());

    final single = ctrl.testNodeDelay(hk.tag);
    final batch = ctrl.testNodesDelay([hk]);
    await Future<void>.delayed(Duration.zero);
    expect(calls, 1);

    completer.complete(77);
    await Future.wait([single, batch]);
    expect(calls, 1);
    expect(container.read(appControllerProvider).latencies[hk.tag], 77);
    expect(repo.loadLatencyCache()[hk.tag]?.latencyMs, 77);
  });

  test('cancelled latency probes ignore stale completions', () async {
    final hk = _node('HK');
    final setup = await _repoWithNodes([hk]);
    addTearDown(() => _cleanup(setup.dir));
    final repo = setup.repo;
    final gates = <Completer<int?>>[];
    final api = _FakeClashApi(
      {},
      onDelay: (proxy, url, timeoutMs) {
        final gate = Completer<int?>();
        gates.add(gate);
        return gate.future;
      },
    );
    final ruleSets = RuleSetManager(setup.dir);
    final engine = _FakeEngineService(
      repo: repo,
      ruleSets: ruleSets,
      api: api,
    );
    final container = ProviderContainer(
      overrides: [
        repositoryProvider.overrideWithValue(repo),
        ruleSetManagerProvider.overrideWithValue(ruleSets),
        engineProvider.overrideWithValue(engine),
      ],
    );
    addTearDown(() async {
      container.dispose();
      await engine.dispose();
    });
    final ctrl = container.read(appControllerProvider.notifier);
    ctrl.debugSetConnected(connectedAt: DateTime.now());

    final first = ctrl.testNodeDelay(hk.tag);
    await Future<void>.delayed(Duration.zero);
    expect(gates, hasLength(1));

    ctrl.debugCancelLatencyTests();
    final second = ctrl.testNodeDelay(hk.tag);
    await Future<void>.delayed(Duration.zero);
    expect(gates, hasLength(2));

    gates[1].complete(70);
    expect(await second, 70);
    expect(container.read(appControllerProvider).latencies[hk.tag], 70);

    gates[0].complete(500);
    expect(await first, isNull);
    expect(container.read(appControllerProvider).latencies[hk.tag], 70);
    expect(repo.loadLatencyCache()[hk.tag]?.latencyMs, 70);
  });

  test('network-switch grace ignores transient timeout failures', () async {
    final hk = _node('HK');
    final setup = await _repoWithNodes([hk]);
    addTearDown(() => _cleanup(setup.dir));
    final repo = setup.repo;
    final now = DateTime.now().millisecondsSinceEpoch;
    await repo.saveLatencyCache({
      hk.tag: LatencyCacheEntry(latencyMs: 120, measuredAtMs: now),
    });
    final ruleSets = RuleSetManager(setup.dir);
    final engine = _FakeEngineService(
      repo: repo,
      ruleSets: ruleSets,
      api: _FakeClashApi({hk.tag: null}),
    );
    final container = ProviderContainer(
      overrides: [
        repositoryProvider.overrideWithValue(repo),
        ruleSetManagerProvider.overrideWithValue(ruleSets),
        engineProvider.overrideWithValue(engine),
      ],
    );
    addTearDown(() async {
      container.dispose();
      await engine.dispose();
    });
    final ctrl = container.read(appControllerProvider.notifier);
    ctrl.debugSetConnected(connectedAt: DateTime.now());
    ctrl.debugMarkLatencyGrace();

    await ctrl.testNodeDelay(hk.tag);
    expect(container.read(appControllerProvider).latencies[hk.tag], 120);
    expect(repo.loadLatencyCache()[hk.tag]?.latencyMs, 120);
  });
  test('subscription refresh cancels in-flight latency probes for replaced nodes', () async {
    final hk = _node('HK');
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      request.response.headers.contentType = ContentType('text', 'plain', charset: 'utf-8');
      request.response.write(
        'vless://11111111-2222-3333-4444-555555555555@new.example.com:443?encryption=none&security=tls&sni=new.example.com&type=ws&path=%2Fws#NEW-01',
      );
      await request.response.close();
    });
    final setup = await _repoWithNodes(
      [hk],
      url: 'http://127.0.0.1:${server.port}/sub',
    );
    addTearDown(() => _cleanup(setup.dir));
    final repo = setup.repo;
    final gate = Completer<int?>();
    final api = _FakeClashApi(
      {},
      onDelay: (proxy, url, timeoutMs) => gate.future,
    );
    final ruleSets = RuleSetManager(setup.dir);
    final engine = _FakeEngineService(
      repo: repo,
      ruleSets: ruleSets,
      api: api,
    );
    final container = ProviderContainer(
      overrides: [
        repositoryProvider.overrideWithValue(repo),
        ruleSetManagerProvider.overrideWithValue(ruleSets),
        engineProvider.overrideWithValue(engine),
      ],
    );
    addTearDown(() async {
      container.dispose();
      await engine.dispose();
    });
    final ctrl = container.read(appControllerProvider.notifier);
    ctrl.debugSetConnected(connectedAt: DateTime.now());

    final inFlight = ctrl.testNodeDelay(hk.tag);
    await Future<void>.delayed(Duration.zero);
    expect(api.delayCalls, [hk.tag]);

    final updated = await ctrl.updateSubscription(
      setup.subId,
      silent: true,
      apply: false,
    );
    expect(updated, isTrue);
    final stateAfterUpdate = container.read(appControllerProvider);
    expect(stateAfterUpdate.subscriptions.single.nodes.single.tag, 'NEW-01');

    gate.complete(500);
    expect(await inFlight, isNull);
    final stateAfterProbe = container.read(appControllerProvider);
    expect(stateAfterProbe.latencies.containsKey(hk.tag), isFalse);
    expect(stateAfterProbe.latencies.containsKey('NEW-01'), isFalse);
  });
}
