import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:routa/app/state/app_controller.dart';
import 'package:routa/core/engine/engine_service.dart';
import 'package:routa/core/models/subscription.dart';
import 'package:routa/core/parser/subscription_fetcher.dart';
import 'package:routa/core/routing/rule_set_manager.dart';
import 'package:routa/core/storage/app_repository.dart';

const _nodeA =
    'vless://11111111-2222-3333-4444-555555555555@hk.example.com:443?encryption=none&security=tls&sni=hk.example.com&type=ws&path=%2Fws#HK-01';
const _nodeB =
    'vless://11111111-2222-3333-4444-555555555555@jp.example.com:443?encryption=none&security=tls&sni=jp.example.com&type=ws&path=%2Fws#JP-01';

Future<({ProviderContainer container, AppController ctrl, Directory dir})> _createController() async {
  final tempDir = Directory.systemTemp.createTempSync('routa_fetch_control_');
  final repo = await AppRepository.load(overrideDataDir: tempDir.path);
  final ruleSets = RuleSetManager(tempDir);
  final engine = EngineService(repo: repo, ruleSets: ruleSets);
  final container = ProviderContainer(
    overrides: [
      repositoryProvider.overrideWithValue(repo),
      ruleSetManagerProvider.overrideWithValue(ruleSets),
      engineProvider.overrideWithValue(engine),
    ],
  );
  final ctrl = container.read(appControllerProvider.notifier);
  return (container: container, ctrl: ctrl, dir: tempDir);
}

void main() {
  group('Subscription fetch settings model', () {
    test('defaults and JSON round-trip', () {
      final sub = Subscription(
        id: 's1',
        name: 'Test',
        kind: SubscriptionKind.remote,
        nodes: const [],
        updatedAt: DateTime.utc(2026, 1, 2, 3, 4, 5),
        url: 'https://example.com/sub',
        userAgent: 'MyClient/1.0',
        extraHeaders: const {'X-Token': 'abc', 'Referer': 'https://example.com'},
        autoUpdateMinutes: 360,
        lastUpdateError: 'HTTP 500',
      );
      final decoded = Subscription.fromJson(sub.toJson());
      expect(decoded.userAgent, 'MyClient/1.0');
      expect(decoded.extraHeaders, {'X-Token': 'abc', 'Referer': 'https://example.com'});
      expect(decoded.autoUpdateMinutes, 360);
      expect(decoded.lastUpdateError, 'HTTP 500');
      expect(decoded.hasCustomFetch, isTrue);
    });

    test('legacy JSON keeps sensible defaults', () {
      final decoded = Subscription.fromJson({
        'id': 's0',
        'name': 'Legacy',
        'kind': 'remote',
        'url': 'https://example.com/sub',
        'nodes': const [],
        'updatedAt': DateTime.utc(2025, 1, 1).toIso8601String(),
      });
      expect(decoded.userAgent, '');
      expect(decoded.extraHeaders, isEmpty);
      expect(decoded.autoUpdateMinutes, Subscription.defaultAutoUpdateMinutes);
      expect(decoded.lastUpdateError, isNull);
      expect(decoded.hasCustomFetch, isFalse);
    });

    test('header parser accepts Key: Value lines and reports bad lines', () {
      final ok = SubscriptionFetcher.parseHeaders('X-Token: abc\n\nReferer: https://example.com/a:b');
      expect(ok.badLine, isNull);
      expect(ok.headers, {'X-Token': 'abc', 'Referer': 'https://example.com/a:b'});

      final bad = SubscriptionFetcher.parseHeaders('X-Token: abc\nnot-a-header');
      expect(bad.badLine, 2);
      expect(bad.headers, isEmpty);

      expect(
        SubscriptionFetcher.formatHeaders(const {'X-Token': 'abc', 'Accept': '*/*'}),
        'X-Token: abc\nAccept: */*',
      );
    });
  });

  group('Per-subscription fetch control', () {
    late HttpServer server;
    late int mode; // 0 -> one node, 1 -> HTTP 500, 2 -> two nodes
    late List<String?> seenUas;
    late List<String?> seenTokens;

    setUp(() async {
      mode = 0;
      seenUas = [];
      seenTokens = [];
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      server.listen((request) async {
        seenUas.add(request.headers.value('user-agent'));
        seenTokens.add(request.headers.value('x-token'));
        if (mode == 1) {
          request.response.statusCode = 500;
          await request.response.close();
          return;
        }
        request.response.headers.contentType = ContentType('text', 'plain', charset: 'utf-8');
        request.response.write(mode == 2 ? '$_nodeA\n$_nodeB' : _nodeA);
        await request.response.close();
      });
    });

    tearDown(() async {
      await server.close(force: true);
    });

    test('custom UA and headers are used, failure keeps nodes and shows error, next success clears it',
        () async {
      final ctx = await _createController();
      addTearDown(() async {
        ctx.container.dispose();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        try {
          if (ctx.dir.existsSync()) ctx.dir.deleteSync(recursive: true);
        } catch (_) {}
      });

      final url = 'http://127.0.0.1:${server.port}/sub';
      final ok = await ctx.ctrl.addSubscriptionFromUrl(
        url,
        customName: 'Custom',
        userAgent: 'RoutaTest/9.9',
        headers: const {'X-Token': 'secret'},
      );
      expect(ok, isTrue);
      expect(seenUas, ['RoutaTest/9.9']);
      expect(seenTokens, ['secret']);

      var state = ctx.container.read(appControllerProvider);
      expect(state.subscriptions, hasLength(1));
      final sub = state.subscriptions.single;
      expect(sub.userAgent, 'RoutaTest/9.9');
      expect(sub.extraHeaders, {'X-Token': 'secret'});
      expect(sub.nodes, hasLength(1));
      expect(sub.lastUpdateError, isNull);

      // Failed refresh keeps the old node list and records the failure.
      mode = 1;
      final failed = await ctx.ctrl.updateSubscription(sub.id);
      expect(failed, isFalse);
      state = ctx.container.read(appControllerProvider);
      var updated = state.subscriptions.single;
      expect(updated.nodes, hasLength(1));
      expect(updated.lastUpdateError, contains('HTTP 500'));

      // Successful refresh replaces nodes and clears the error.
      mode = 2;
      final succeeded = await ctx.ctrl.updateSubscription(sub.id);
      expect(succeeded, isTrue);
      state = ctx.container.read(appControllerProvider);
      updated = state.subscriptions.single;
      expect(updated.nodes, hasLength(2));
      expect(updated.lastUpdateError, isNull);
      expect(seenUas.every((ua) => ua == 'RoutaTest/9.9'), isTrue);
    });

    test('editSubscription persists fetch settings and auto-update interval', () async {
      final ctx = await _createController();
      addTearDown(() async {
        ctx.container.dispose();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        try {
          if (ctx.dir.existsSync()) ctx.dir.deleteSync(recursive: true);
        } catch (_) {}
      });

      final imported = await ctx.ctrl.importPayload(_nodeA, customName: 'Local');
      expect(imported, isTrue);
      final added = await ctx.ctrl.addSubscriptionFromUrl('http://127.0.0.1:${server.port}/sub');
      expect(added, isTrue);
      final state = ctx.container.read(appControllerProvider);
      final remote = state.subscriptions.firstWhere((s) => s.url != null);

      ctx.ctrl.editSubscription(
        remote.id,
        name: 'Renamed',
        userAgent: 'UA/2.0',
        extraHeaders: const {'X-Key': 'v'},
        autoUpdateMinutes: 0,
      );
      await Future<void>.delayed(const Duration(milliseconds: 150));

      final reloadedRepo = await AppRepository.load(overrideDataDir: ctx.dir.path);
      final stored = reloadedRepo.loadStore().subscriptions.firstWhere((s) => s.id == remote.id);
      expect(stored.name, 'Renamed');
      expect(stored.userAgent, 'UA/2.0');
      expect(stored.extraHeaders, {'X-Key': 'v'});
      expect(stored.autoUpdateMinutes, 0);
      expect(jsonEncode(stored.toJson()), contains('UA/2.0'));
    });
  });
}
