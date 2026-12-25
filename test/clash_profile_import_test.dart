import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:routa/app/state/app_controller.dart';
import 'package:routa/core/engine/engine_service.dart';
import 'package:routa/core/models/routing.dart';
import 'package:routa/core/models/subscription.dart';
import 'package:routa/core/parser/subscription_parser.dart';
import 'package:routa/core/routing/rule_set_manager.dart';
import 'package:routa/core/storage/app_repository.dart';

const _clashYaml = '''
mixed-port: 7890
mode: rule
proxies:
  - name: HK-01
    type: vless
    server: hk.example.com
    port: 443
    uuid: 11111111-2222-3333-4444-555555555555
    tls: true
    network: ws
    ws-opts:
      path: /ws
  - name: JP-01
    type: trojan
    server: jp.example.com
    port: 443
    password: pw
proxy-groups:
  - name: Auto
    type: url-test
    proxies: [HK-01, JP-01]
    interval: 300
    tolerance: 50
  - name: Failover
    type: fallback
    proxies: [Auto, JP-01]
rules:
  - DOMAIN-SUFFIX,google.com,Auto
  - DOMAIN-KEYWORD,git,Failover
  - IP-CIDR,10.0.0.0/8,DIRECT,no-resolve
  - DOMAIN-REGEX,^ads\\\\.,REJECT
  - GEOIP,CN,DIRECT
  - MATCH,Failover
''';

Future<
  ({
    ProviderContainer container,
    AppController ctrl,
    Directory dir,
  })
>
_createController() async {
  final dir = Directory.systemTemp.createTempSync('routa_clash_import_');
  final repo = await AppRepository.load(overrideDataDir: dir.path);
  final ruleSets = RuleSetManager(dir);
  final engine = EngineService(repo: repo, ruleSets: ruleSets);
  final container = ProviderContainer(
    overrides: [
      repositoryProvider.overrideWithValue(repo),
      ruleSetManagerProvider.overrideWithValue(ruleSets),
      engineProvider.overrideWithValue(engine),
    ],
  );
  final ctrl = container.read(appControllerProvider.notifier);
  return (container: container, ctrl: ctrl, dir: dir);
}

Future<void> _disposeController(
  ({
    ProviderContainer container,
    AppController ctrl,
    Directory dir,
  })
  ctx,
) async {
  ctx.container.dispose();
  await Future<void>.delayed(const Duration(milliseconds: 20));
  try {
    if (ctx.dir.existsSync()) ctx.dir.deleteSync(recursive: true);
  } catch (_) {}
}

void main() {
  test('Clash parser reads only proxy nodes and exposes no profile', () {
    final result = SubscriptionParser.parse(_clashYaml);
    expect(result.format, SubscriptionFormat.clash);
    expect(result.nodes.map((n) => n.name), ['HK-01', 'JP-01']);
    expect(result.providerRefs, isEmpty);
  });

  test('importPayload imports Clash nodes into one subscription and ignores groups/rules', () async {
    final ctx = await _createController();
    addTearDown(() => _disposeController(ctx));

    final ok = await ctx.ctrl.importPayload(_clashYaml, customName: 'Clash profile');
    expect(ok, isTrue);
    final state = ctx.container.read(appControllerProvider);

    expect(state.subscriptions, hasLength(1));
    final sub = state.subscriptions.single;
    expect(sub.name, 'Clash profile');
    expect(sub.kind, SubscriptionKind.imported);
    expect(sub.nodes.map((n) => n.name), ['HK-01', 'JP-01']);

    expect(state.customGroups, isEmpty);
    expect(state.customRules, isEmpty);
    expect(state.settings.finalTarget, RouteTarget.proxy);
  });

  test('addSubscriptionFromUrl imports Clash nodes and ignores groups/rules', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      request.response.headers.contentType = ContentType('text', 'plain', charset: 'utf-8');
      request.response.write(_clashYaml);
      await request.response.close();
    });

    final ctx = await _createController();
    addTearDown(() => _disposeController(ctx));

    final ok = await ctx.ctrl.addSubscriptionFromUrl(
      'http://127.0.0.1:${server.port}/sub',
      customName: 'Remote Clash',
    );
    expect(ok, isTrue);
    final state = ctx.container.read(appControllerProvider);

    expect(state.subscriptions, hasLength(1));
    final sub = state.subscriptions.single;
    expect(sub.name, 'Remote Clash');
    expect(sub.kind, SubscriptionKind.remote);
    expect(sub.nodes.map((n) => n.name), ['HK-01', 'JP-01']);

    expect(state.customGroups, isEmpty);
    expect(state.customRules, isEmpty);
    expect(state.settings.finalTarget, RouteTarget.proxy);
  });
}
