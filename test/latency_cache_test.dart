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
  _FakeClashApi(this.results) : super(port: 1);

  final Map<String, int?> results;

  @override
  Future<int?> delay(String proxy, String url, int timeoutMs) async =>
      results[proxy];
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

Future<({Directory dir, AppRepository repo})> _repoWithNodes(
  List<ProxyNode> nodes,
) async {
  final dir = Directory.systemTemp.createTempSync('routa_latency_cache_test_');
  final repo = await AppRepository.load(overrideDataDir: dir.path);
  await repo.save(
    StoreData(
      settings: const AppSettings(),
      subscriptions: [
        Subscription(
          id: 's1',
          name: 'Test Sub',
          kind: SubscriptionKind.imported,
          nodes: nodes,
          updatedAt: DateTime.now(),
        ),
      ],
      scenes: const [],
      customRules: const [],
    ),
  );
  return (dir: dir, repo: repo);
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
}
