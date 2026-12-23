import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:routa/app/state/app_controller.dart';
import 'package:routa/core/engine/engine_service.dart';
import 'package:routa/core/models/routing.dart';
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

void main() {
  test('Clash parser exposes proxy-groups and rules', () {
    final result = SubscriptionParser.parse(_clashYaml);
    expect(result.format, SubscriptionFormat.clash);
    expect(result.nodes, hasLength(2));
    expect(result.clashProfile, isNotNull);
    final profile = result.clashProfile!;
    expect(profile.groups, hasLength(2));
    expect(profile.groups.first.name, 'Auto');
    expect(profile.groups.first.type, 'url-test');
    expect(profile.groups.first.proxies, ['HK-01', 'JP-01']);
    expect(profile.groups.last.type, 'fallback');
    expect(profile.rules, hasLength(6));
    expect(profile.rules.last.type, 'MATCH');
    expect(profile.rules.last.target, 'Failover');
  });

  test('importPayload applies Clash groups, supported rules and MATCH target', () async {
    final dir = Directory.systemTemp.createTempSync('routa_clash_import_');
    addTearDown(() {
      try {
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      } catch (_) {}
    });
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
    addTearDown(container.dispose);

    final ctrl = container.read(appControllerProvider.notifier);
    final ok = await ctrl.importPayload(_clashYaml, customName: 'Clash profile');
    expect(ok, isTrue);
    final state = container.read(appControllerProvider);

    expect(state.customGroups, hasLength(2));
    final auto = state.customGroups.firstWhere((g) => g.name == 'Auto');
    final failover = state.customGroups.firstWhere((g) => g.name == 'Failover');
    expect(auto.kind, NodeGroupKind.urltest);
    expect(auto.nodeTags, ['HK-01', 'JP-01']);
    expect(failover.kind, NodeGroupKind.fallback);
    expect(failover.nodeTags, ['HK-01', 'JP-01']);

    expect(state.customRules, hasLength(4));
    final byKind = {for (final r in state.customRules) r.matcher.kind: r};
    expect(byKind[MatchKind.domainSuffix]!.matcher.value, 'google.com');
    expect(byKind[MatchKind.domainSuffix]!.target, RouteTarget.group(auto.id));
    expect(byKind[MatchKind.domainKeyword]!.target, RouteTarget.group(failover.id));
    expect(byKind[MatchKind.ipCidr]!.target, RouteTarget.direct);
    expect(byKind[MatchKind.domainRegex]!.target, RouteTarget.reject);

    expect(state.settings.finalTarget, RouteTarget.group(failover.id));
  });
}
