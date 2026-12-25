import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:routa/app/state/app_controller.dart';
import 'package:routa/app/widgets/import_helpers.dart';
import 'package:routa/core/compiler/singbox_config_compiler.dart';
import 'package:routa/core/engine/clash_api.dart';
import 'package:routa/core/engine/engine_service.dart';
import 'package:routa/core/models/app_settings.dart';
import 'package:routa/core/models/proxy_node.dart';
import 'package:routa/core/models/routing.dart';
import 'package:routa/core/models/subscription.dart';
import 'package:routa/core/parser/subscription_parser.dart';
import 'package:routa/core/routing/route_inspector.dart';
import 'package:routa/core/routing/rule_set_manager.dart';
import 'package:routa/core/storage/app_repository.dart';

Future<(ProviderContainer, AppController)> _controller() async {
  final tempDir = Directory.systemTemp.createTempSync('routa_review_fix_test_');
  addTearDown(() {
    try {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });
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
  addTearDown(container.dispose);
  addTearDown(() async {
    await engine.dispose();
  });
  return (container, container.read(appControllerProvider.notifier));
}

ProxyNode _node(String name, {String server = 'hk.example.com'}) => ProxyNode.fromOutbound({
      'type': 'vless',
      'tag': name,
      'server': server,
      'server_port': 443,
      'uuid': '11111111-2222-3333-4444-555555555555',
      'tls': {
        'enabled': true,
        'server_name': 'www.example.com',
        'reality': {
          'enabled': true,
          'public_key': 'PUBKEY',
          'short_id': 'ab12',
        },
        'utls': {'enabled': true, 'fingerprint': 'chrome'},
      },
      'transport': {'type': 'ws', 'path': '/ws', 'headers': {'Host': 'cdn.example.com'}},
    });

void main() {
  test('RouteInspector matcher validation rejects malformed values', () {
    expect(RouteInspector.validateMatcher(MatchKind.domainSuffix, 'openai.com', isZh: true), isNull);
    expect(RouteInspector.validateMatcher(MatchKind.domain, 'bad domain', isZh: true), isNotNull);
    expect(RouteInspector.validateMatcher(MatchKind.ipCidr, '10.0.0.0/8', isZh: true), isNull);
    expect(RouteInspector.validateMatcher(MatchKind.ipCidr, '10.0.0.0/33', isZh: true), isNotNull);
    expect(RouteInspector.validateMatcher(MatchKind.ipCidr, 'not-an-ip', isZh: true), isNotNull);
    expect(RouteInspector.validateMatcher(MatchKind.port, '443', isZh: true), isNull);
    expect(RouteInspector.validateMatcher(MatchKind.port, '9000:8000', isZh: true), isNotNull);
    expect(RouteInspector.validateMatcher(MatchKind.port, '70000', isZh: true), isNotNull);
    expect(RouteInspector.validateMatcher(MatchKind.packageName, 'com.example.app', isZh: true), isNull);
    expect(RouteInspector.validateMatcher(MatchKind.packageName, 'not a package', isZh: true), isNotNull);
  });

  test('custom DNS validation supports bare IP:port and rejects invalid values', () {
    expect(SingboxConfigCompiler.isValidCustomDns('https://1.1.1.1/dns-query'), isTrue);
    expect(SingboxConfigCompiler.isValidCustomDns('tls://dns.alidns.com'), isTrue);
    expect(SingboxConfigCompiler.isValidCustomDns('223.5.5.5'), isTrue);
    expect(SingboxConfigCompiler.isValidCustomDns('223.5.5.5:5353'), isTrue);
    expect(SingboxConfigCompiler.isValidCustomDns('system'), isTrue);
    expect(SingboxConfigCompiler.isValidCustomDns('https://'), isFalse);
    expect(SingboxConfigCompiler.isValidCustomDns('ftp://1.1.1.1'), isFalse);
    expect(SingboxConfigCompiler.isValidCustomDns('bad dns'), isFalse);

    const settings = AppSettings(directDnsId: 'custom', directDnsCustom: '223.5.5.5:5353');
    final result = SingboxConfigCompiler.compile(
      settings: settings,
      nodes: const [],
      scenes: const [],
      customRules: const [],
      finalTarget: RouteTarget.proxy,
    );
    final servers = (result.config['dns']['servers'] as List).cast<Map<String, dynamic>>();
    final direct = servers.firstWhere((s) => s['tag'] == 'dns-direct');
    expect(direct['type'], 'udp');
    expect(direct['server'], '223.5.5.5');
    expect(direct['server_port'], 5353);
  });

  test('Tailscale CGNAT route is emitted in every proxy mode', () {
    for (final mode in ProxyMode.values) {
      final result = SingboxConfigCompiler.compile(
        settings: AppSettings(tailscaleEnabled: true, tailscaleAuthKey: 'tskey-test', proxyMode: mode),
        nodes: [_node('HK')],
        scenes: const [],
        customRules: const [],
        finalTarget: RouteTarget.proxy,
      );
      final rules = (result.config['route']['rules'] as List).cast<Map<String, dynamic>>();
      expect(
        rules.any((r) => r['outbound'] == 'tailscale' && (r['ip_cidr'] as List?)?.contains('100.64.0.0/10') == true),
        isTrue,
        reason: 'mode=$mode',
      );
    }
  });

  test('RouteInspector respects useRuleSets and reports runtime matchers', () {
    const settings = AppSettings(proxyMode: ProxyMode.rule, useRuleSets: false);
    final scenes = [
      SceneCard(
        id: 'custom',
        titleZh: 'Custom',
        titleEn: 'Custom',
        descriptionZh: '',
        descriptionEn: '',
        emoji: '🧩',
        builtin: false,
        enabled: true,
        target: const RouteTarget(TargetKind.reject),
        ruleSetIds: const ['geosite-openai'],
      ),
    ];
    final off = RouteInspector.inspect(
      query: 'unknown.example',
      settings: settings,
      scenes: scenes,
      customRules: const [],
      finalTarget: RouteTarget.proxy,
      availableRuleSets: const {'geosite-openai'},
      useRuleSets: false,
    );
    expect(off.stage, 'final');

    final on = RouteInspector.inspect(
      query: 'unknown.example',
      settings: const AppSettings(proxyMode: ProxyMode.rule, useRuleSets: true),
      scenes: scenes,
      customRules: const [],
      finalTarget: RouteTarget.proxy,
      availableRuleSets: const {'geosite-openai'},
      useRuleSets: true,
    );
    expect(on.stage, 'scene-ruleset');
    expect(on.uncertain, isTrue);

    final appRule = CustomRule(
      id: 'app',
      enabled: true,
      matcher: const RuleMatcher(MatchKind.packageName, 'com.example.app'),
      target: RouteTarget.direct,
    );
    final runtime = RouteInspector.inspect(
      query: 'plain.example',
      settings: const AppSettings(proxyMode: ProxyMode.rule, useRuleSets: true),
      scenes: const [],
      customRules: [appRule],
      finalTarget: RouteTarget.proxy,
    );
    expect(runtime.stage, 'runtime');
    expect(runtime.uncertain, isTrue);
  });

  test('clipboard detection ignores random base64 but accepts encoded link payloads', () {
    final randomToken = base64Url.encode(List.generate(60, (i) => (i * 37 + 11) % 256)).replaceAll('=', '');
    expect(detectImportCandidate(randomToken), isNull);
    final encodedLinks = base64.encode(utf8.encode('vless://uuid@example.com:443?type=ws#Node'));
    expect(detectImportCandidate(encodedLinks), encodedLinks);
    final encodedJson = base64.encode(utf8.encode('{"outbounds":[{"type":"vless","tag":"A","server":"a.com","server_port":443}]}'));
    expect(detectImportCandidate(encodedJson), encodedJson);
  });

  test('bare https website links are skipped while explicit-port proxy links parse', () {
    final result = SubscriptionParser.parse([
      'https://example.com',
      'http://proxy.example.com:8080',
      'https://proxy2.example.com:443#TLS',
    ].join('\n'));
    expect(result.nodes, hasLength(2));
    expect(result.nodes.every((n) => n.type == 'http'), isTrue);
    expect(result.warnings.join(' '), contains('skipped web URL'));
  });

  test('renaming a node rewrites scene targets and clears stale latency data', () async {
    final (container, ctrl) = await _controller();
    final node = _node('Old Name');
    ctrl.addManualNode(node);
    ctrl.addScene(
      SceneCard(
        id: 'scene-work',
        titleZh: 'Work',
        titleEn: 'Work',
        descriptionZh: '',
        descriptionEn: '',
        emoji: '🏢',
        builtin: false,
        enabled: true,
        target: RouteTarget.node(node.tag),
      ),
    );
    ctrl.addCustomRule(
      CustomRule(
        id: 'rule-1',
        enabled: true,
        matcher: const RuleMatcher(MatchKind.domainSuffix, 'example.com'),
        target: RouteTarget.node(node.tag),
      ),
    );
    ctrl.addCustomGroup(
      CustomNodeGroup(id: 'g1', name: 'G', kind: NodeGroupKind.selector, nodeTags: [node.tag]),
    );
    ctrl.selectTarget(node.tag);

    ctrl.updateNode('Old Name', node.withName('New Name'));
    var state = container.read(appControllerProvider);
    expect(state.findNode('New Name'), isNotNull);
    expect(state.scenes.firstWhere((s) => s.id == 'scene-work').target, RouteTarget.node('New Name'));
    expect(state.customRules.first.target, RouteTarget.node('New Name'));
    expect(state.customGroups.first.nodeTags, ['New Name']);
    expect(state.settings.selectedNodeTag, 'New Name');
    expect(state.latencies.containsKey('Old Name'), isFalse);
    expect(state.health.containsKey('Old Name'), isFalse);
  });

  test('emptying a selected custom group falls back node scope to subscription', () async {
    final (container, ctrl) = await _controller();
    final node = _node('HK');
    ctrl.addManualNode(node);
    ctrl.addCustomGroup(
      CustomNodeGroup(id: 'g1', name: 'G', kind: NodeGroupKind.selector, nodeTags: [node.tag]),
    );
    await ctrl.selectTarget(node.tag, scope: 'grp:g1');
    ctrl.setFinalTarget(RouteTarget.group('g1'));
    var state = container.read(appControllerProvider);
    expect(state.settings.selectedNodeTag, node.tag);
    expect(state.settings.selectedScope, 'grp:g1');

    ctrl.updateCustomGroup(
      CustomNodeGroup(id: 'g1', name: 'G', kind: NodeGroupKind.selector),
    );
    state = container.read(appControllerProvider);
    expect(state.settings.selectedNodeTag, node.tag);
    expect(state.settings.selectedScope, startsWith('sub:'));
    expect(state.settings.finalTarget, RouteTarget.proxy);
  });

  test('removing manual node cleans rule/scene/group references and empty manual subscription', () async {
    final (container, ctrl) = await _controller();
    final node = _node('Manual A');
    ctrl.addManualNode(node);
    ctrl.addCustomGroup(
      CustomNodeGroup(id: 'g1', name: 'G', kind: NodeGroupKind.selector, nodeTags: [node.tag]),
    );
    ctrl.addCustomRule(
      CustomRule(
        id: 'r1',
        enabled: true,
        matcher: const RuleMatcher(MatchKind.domain, 'example.com'),
        target: RouteTarget.node(node.tag),
      ),
    );
    ctrl.addScene(
      SceneCard(
        id: 's1',
        titleZh: 'S',
        titleEn: 'S',
        descriptionZh: '',
        descriptionEn: '',
        emoji: '🧩',
        builtin: false,
        enabled: true,
        target: RouteTarget.node(node.tag),
      ),
    );
    ctrl.setFinalTarget(RouteTarget.node(node.tag));
    ctrl.selectTarget(node.tag);

    ctrl.removeNode(node.tag);
    final state = container.read(appControllerProvider);
    expect(state.subscriptions.any((s) => s.kind == SubscriptionKind.manual), isFalse);
    expect(state.customRules.first.target, RouteTarget.proxy);
    expect(state.scenes.firstWhere((s) => s.id == 's1').target, RouteTarget.proxy);
    expect(state.customGroups.first.nodeTags, isEmpty);
    expect(state.settings.finalTarget, RouteTarget.proxy);
    expect(state.settings.selectedNodeTag, isNull);
  });

  test('removing a subscription strips its nodes from rules/scenes/groups', () async {
    final node = _node('Sub Node');
    final sub = Subscription(
      id: 'sub-local',
      name: 'Local',
      kind: SubscriptionKind.imported,
      nodes: [node],
      updatedAt: DateTime.now(),
    );
    final store = StoreData(
      settings: const AppSettings(),
      subscriptions: [sub],
      scenes: [
        SceneCard(
          id: 's1',
          titleZh: 'S',
          titleEn: 'S',
          descriptionZh: '',
          descriptionEn: '',
          emoji: '🧩',
          builtin: false,
          enabled: true,
          target: RouteTarget.node(node.tag),
        ),
      ],
      customRules: [
        CustomRule(
          id: 'r1',
          enabled: true,
          matcher: const RuleMatcher(MatchKind.domainSuffix, 'example.com'),
          target: RouteTarget.node(node.tag),
        ),
      ],
      customGroups: [
        CustomNodeGroup(id: 'g1', name: 'G', kind: NodeGroupKind.selector, nodeTags: [node.tag]),
      ],
    );
    final (container, ctrl) = await _controllerWithStore(store);
    await ctrl.toggleSubscription(sub.id, true);
    expect(container.read(appControllerProvider).findNode(node.tag), isNotNull);
    await ctrl.removeSubscription(sub.id);
    final state = container.read(appControllerProvider);
    expect(state.subscriptions, isEmpty);
    expect(state.customRules.first.target, RouteTarget.proxy);
    expect(state.customGroups.first.nodeTags, isEmpty);
    expect(state.scenes.firstWhere((s) => s.id == 's1').target, RouteTarget.proxy);
  });

  test('telemetry updates do not rebuild AppState consumers', () async {
    final (container, _) = await _controller();
    await Future<void>.delayed(const Duration(milliseconds: 10));
    var appStateNotifications = 0;
    final sub = container.listen(appControllerProvider, (_, _) => appStateNotifications++);
    addTearDown(sub.close);
    final base = appStateNotifications;
    final telemetry = container.read(telemetryProvider.notifier);
    telemetry.addTraffic(const TrafficSample(120, 340));
    telemetry.addLog(LogEntry(time: DateTime.now(), level: 'info', message: 'hello'));
    expect(container.read(telemetryProvider).traffic, hasLength(1));
    expect(container.read(telemetryProvider).logs, hasLength(1));
    expect(container.read(telemetryProvider).sessionUp, 120);
    expect(container.read(telemetryProvider).sessionDown, 340);
    telemetry.setSessionTotals(up: 2048, down: 4096);
    expect(container.read(telemetryProvider).sessionUp, 2048);
    expect(container.read(telemetryProvider).sessionDown, 4096);
    telemetry.resetSession();
    expect(container.read(telemetryProvider).sessionUp, 0);
    expect(container.read(telemetryProvider).sessionDown, 0);
    expect(appStateNotifications, base);
  });
}

Future<(ProviderContainer, AppController)> _controllerWithStore(StoreData store) async {
  final tempDir = Directory.systemTemp.createTempSync('routa_review_fix_store_');
  addTearDown(() {
    try {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    } catch (_) {}
  });
  final repo = await AppRepository.load(overrideDataDir: tempDir.path);
  await repo.save(store);
  final ruleSets = RuleSetManager(tempDir);
  final engine = EngineService(repo: repo, ruleSets: ruleSets);
  final container = ProviderContainer(
    overrides: [
      repositoryProvider.overrideWithValue(repo),
      ruleSetManagerProvider.overrideWithValue(ruleSets),
      engineProvider.overrideWithValue(engine),
    ],
  );
  addTearDown(container.dispose);
  addTearDown(() async {
    await engine.dispose();
  });
  return (container, container.read(appControllerProvider.notifier));
}
