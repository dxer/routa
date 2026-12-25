import 'package:flutter_test/flutter_test.dart';
import 'package:routa/core/compiler/singbox_config_compiler.dart';
import 'package:routa/core/engine/engine_service.dart';
import 'package:routa/core/models/app_settings.dart';
import 'package:routa/core/models/proxy_node.dart';
import 'package:routa/core/models/routing.dart';
import 'package:routa/core/routing/catalogs.dart';
import 'package:routa/core/routing/route_inspector.dart';
import 'package:routa/core/storage/app_repository.dart';

ProxyNode _node(String name, String server) => ProxyNode.fromOutbound({
  'type': 'trojan',
  'tag': name,
  'server': server,
  'server_port': 443,
  'password': 'pw',
});

void main() {
  group('SingboxConfigCompiler', () {
    test('enables adaptive processors and keeps the default Go TUN stack', () {
      final result = SingboxConfigCompiler.compile(
        settings: const AppSettings(tunEnabled: true),
        nodes: const [],
        scenes: const [],
        customRules: const [],
        finalTarget: RouteTarget.proxy,
      );
      final experimental =
          result.config['experimental'] as Map<String, dynamic>;
      expect(experimental['debug'], {
        'procs': {'enabled': true},
      });
      expect(experimental['unified_delay'], {'enabled': true});
      final cacheFile =
          experimental['cache_file'] as Map<String, dynamic>;
      expect(cacheFile['store_dns'], isTrue);
      expect(cacheFile['flush_interval'], '30s');
      final dns = result.config['dns'] as Map<String, dynamic>;
      expect(dns['optimistic'], {'enabled': true, 'timeout': '1h'});
      final inbounds = (result.config['inbounds'] as List)
          .cast<Map<String, dynamic>>();
      final tun = inbounds.firstWhere((i) => i['type'] == 'tun');
      expect(tun.containsKey('stack'), isFalse);
    });

    test(
      'compiles clean DNS, sniff, hijack-dns, and scene-first rule order',
      () {
        final nodes = [
          _node('🇭🇰 HK-01', 'hk1.example.com'),
          _node('🇭🇰 HK-01', 'hk2.example.com'),
          _node('🇯🇵 JP-01', 'jp1.example.com'),
        ];
        final customRules = [
          CustomRule(
            id: 'r1',
            enabled: true,
            matcher: const RuleMatcher(MatchKind.domainSuffix, 'internal.corp'),
            target: RouteTarget.direct,
          ),
          CustomRule(
            id: 'r2',
            enabled: true,
            matcher: const RuleMatcher(MatchKind.domainKeyword, 'tracker'),
            target: RouteTarget.reject,
          ),
        ];
        final scenes = SceneCatalog.defaults();
        const settings = AppSettings(
          tunEnabled: true,
          fakeIp: true,
          useRuleSets: true,
        );

        final result = SingboxConfigCompiler.compile(
          settings: settings,
          nodes: nodes,
          scenes: scenes,
          customRules: customRules,
          finalTarget: RouteTarget.proxy,
          ruleSetPaths: const {
            'geosite-cn': r'C:\routa\rulesets\geosite-cn.srs',
          },
        );

        expect(result.nodeTags, ['🇭🇰 HK-01', '🇭🇰 HK-01 (2)', '🇯🇵 JP-01']);
        expect(result.warnings, isNotEmpty);

        final dnsServers = (result.config['dns']['servers'] as List)
            .cast<Map<String, dynamic>>();
        final directDns = dnsServers.firstWhere(
          (s) => s['tag'] == 'dns-direct',
        );
        expect(directDns.containsKey('detour'), isFalse);
        final remoteDns = dnsServers.firstWhere(
          (s) => s['tag'] == 'dns-remote',
        );
        expect(remoteDns['detour'], SingboxConfigCompiler.proxyTag);

        final rules = (result.config['route']['rules'] as List)
            .cast<Map<String, dynamic>>();
        expect(rules[0]['action'], 'sniff');
        expect(rules[0]['sniffer'], ['http', 'tls', 'quic', 'dns']);
        expect(rules[1]['action'], 'hijack-dns');
        // IPv6 is off by default, so IPv6 destinations are rejected up front.
        expect(rules[2], {'ip_version': 6, 'action': 'reject'});
        expect(rules[3]['domain_suffix'], ['internal.corp']);
        expect(rules[3]['outbound'], 'direct');
        expect(rules[4]['domain_keyword'], ['tracker']);
        expect(rules[4]['action'], 'reject');
        expect(result.usedRuleSets, contains('geosite-cn'));

        final dnsRules = (result.config['dns']['rules'] as List)
            .cast<Map<String, dynamic>>();
        expect(dnsRules.first['query_type'], ['AAAA']);
        expect(dnsRules.first['action'], 'predefined');
      },
    );

    test('keeps the configured HTTP probe URL for URLTest groups', () {
      const probeUrl = 'http://probe.example/generate_204';
      final result = SingboxConfigCompiler.compile(
        settings: const AppSettings(delayTestUrl: probeUrl),
        nodes: [_node('HK-01', 'hk1.example.com')],
        scenes: const [],
        customRules: const [],
        finalTarget: RouteTarget.proxy,
      );
      final outbounds = (result.config['outbounds'] as List)
          .cast<Map<String, dynamic>>();
      final auto = outbounds.firstWhere(
        (o) => o['type'] == 'urltest' && o['tag'] == SingboxConfigCompiler.autoTag,
      );
      expect(auto['url'], probeUrl);
    });

    test('IPv6 enabled keeps AAAA resolution and IPv6 routing', () {
      final result = SingboxConfigCompiler.compile(
        settings: const AppSettings(tunEnabled: true, ipv6: true),
        nodes: const [],
        scenes: const [],
        customRules: const [],
        finalTarget: RouteTarget.proxy,
      );
      final dnsRules = (result.config['dns']['rules'] as List)
          .cast<Map<String, dynamic>>();
      expect(dnsRules.any((r) => r['action'] == 'predefined'), isFalse);
      final rules = (result.config['route']['rules'] as List)
          .cast<Map<String, dynamic>>();
      expect(rules.any((r) => r['ip_version'] == 6), isFalse);
      final inbounds = (result.config['inbounds'] as List)
          .cast<Map<String, dynamic>>();
      final tun = inbounds.firstWhere((i) => i['type'] == 'tun');
      expect((tun['address'] as List).length, 2);
    });

    test('strict DNS keeps all lookups on remote DNS', () {
      const settings = AppSettings(
        tunEnabled: true,
        strictDns: true,
        useRuleSets: true,
      );
      final result = SingboxConfigCompiler.compile(
        settings: settings,
        nodes: const [],
        scenes: const [],
        customRules: const [],
        finalTarget: RouteTarget.proxy,
        ruleSetPaths: const {'geosite-cn': r'C:\routa\rulesets\geosite-cn.srs'},
      );
      final dnsRules = (result.config['dns']['rules'] as List)
          .cast<Map<String, dynamic>>();
      expect(dnsRules.any((r) => r['server'] == 'dns-direct'), isFalse);
      expect(result.usedRuleSets, isNot(contains('geosite-cn')));
      expect(result.config['dns']['final'], 'dns-remote');
    });

    test('falls back safely to direct when no nodes exist', () {
      final result = SingboxConfigCompiler.compile(
        settings: const AppSettings(),
        nodes: const [],
        scenes: const [],
        customRules: const [],
        finalTarget: RouteTarget.proxy,
      );
      final dnsServers = (result.config['dns']['servers'] as List)
          .cast<Map<String, dynamic>>();
      final remoteDns = dnsServers.firstWhere((s) => s['tag'] == 'dns-remote');
      expect(remoteDns.containsKey('detour'), isFalse);
      expect(result.config['route']['final'], 'direct');
      expect(result.warnings, isNotEmpty);
    });
  });

  test(
    'custom rule supports multiple matcher types with AND/OR semantics and legacy JSON',
    () {
      final rule = CustomRule(
        id: 'multi',
        enabled: true,
        matchers: const [
          RuleMatcher(MatchKind.domainSuffix, 'google.com'),
          RuleMatcher(MatchKind.domainSuffix, 'youtube.com'),
          RuleMatcher(MatchKind.port, '443'),
        ],
        target: RouteTarget.direct,
      );
      final result = SingboxConfigCompiler.compile(
        settings: const AppSettings(),
        nodes: [_node('HK', 'hk.example.com')],
        scenes: const [],
        customRules: [rule],
        finalTarget: RouteTarget.proxy,
      );
      final rules = (result.config['route']['rules'] as List)
          .cast<Map<String, dynamic>>();
      final compiled = rules.firstWhere(
        (r) => r['outbound'] == 'direct' && r.containsKey('port'),
      );
      expect(compiled['domain_suffix'], ['google.com', 'youtube.com']);
      expect(compiled['port'], [443]);

      const settings = AppSettings();
      final match = RouteInspector.inspect(
        query: 'https://www.google.com:443',
        settings: settings,
        scenes: const [],
        customRules: [rule],
        finalTarget: RouteTarget.proxy,
      );
      expect(match.stage, 'custom');
      expect(match.target, RouteTarget.direct);

      final wrongPort = RouteInspector.inspect(
        query: 'https://www.google.com:80',
        settings: settings,
        scenes: const [],
        customRules: [rule],
        finalTarget: RouteTarget.proxy,
      );
      expect(wrongPort.stage, isNot('custom'));

      final alternateValue = RouteInspector.inspect(
        query: 'https://youtube.com:443',
        settings: settings,
        scenes: const [],
        customRules: [rule],
        finalTarget: RouteTarget.proxy,
      );
      expect(alternateValue.stage, 'custom');

      // Legacy single matcher JSON still decodes; multi matcher round-trips.
      final legacy = CustomRule.fromJson(const {
        'id': 'old',
        'enabled': true,
        'matcher': {'kind': 'domainSuffix', 'value': 'old.example'},
        'target': {'kind': 'proxy'},
      });
      expect(legacy.matchers.single.kind, MatchKind.domainSuffix);
      expect(legacy.matchers.single.value, 'old.example');
      final restored = CustomRule.fromJson(rule.toJson());
      expect(restored.matchers, rule.matchers);
      expect(rule.toJson()['matcher'], isA<Map>());
    },
  );

  group('RouteInspector', () {
    test(
      'matches custom rule before scene and supports IPv4/IPv6 CIDR and ports',
      () {
        final scenes = SceneCatalog.defaults();
        final customRules = [
          CustomRule(
            id: 'r1',
            enabled: true,
            matcher: const RuleMatcher(MatchKind.domain, 'api.openai.com'),
            target: RouteTarget.region('jp'),
          ),
          CustomRule(
            id: 'r2',
            enabled: true,
            matcher: const RuleMatcher(MatchKind.port, '8000-9000'),
            target: RouteTarget.direct,
          ),
        ];
        const settings = AppSettings(proxyMode: ProxyMode.rule);

        final vCustom = RouteInspector.inspect(
          query: 'https://api.openai.com/v1/chat',
          settings: settings,
          scenes: scenes,
          customRules: customRules,
          finalTarget: RouteTarget.proxy,
        );
        expect(vCustom.stage, 'custom');
        expect(vCustom.target, RouteTarget.region('jp'));

        final vScene = RouteInspector.inspect(
          query: 'claude.ai',
          settings: settings,
          scenes: scenes,
          customRules: customRules,
          finalTarget: RouteTarget.proxy,
        );
        expect(vScene.stage, 'scene-inline');
        expect(vScene.scene?.id, 'ai');

        final vPort = RouteInspector.inspect(
          query: 'example.com:8443',
          settings: settings,
          scenes: scenes,
          customRules: customRules,
          finalTarget: RouteTarget.proxy,
        );
        expect(vPort.stage, 'custom');
        expect(vPort.target, RouteTarget.direct);

        expect(
          RouteInspector.cidrContains('192.168.0.0/16', '192.168.42.7'),
          isTrue,
        );
        expect(
          RouteInspector.cidrContains('192.168.0.0/16', '10.0.0.1'),
          isFalse,
        );
        expect(RouteInspector.cidrContains('fc00::/7', 'fd12::1'), isTrue);
      },
    );

    test('respects global and direct proxy modes', () {
      final global = RouteInspector.inspect(
        query: 'example.cn',
        settings: const AppSettings(proxyMode: ProxyMode.global),
        scenes: SceneCatalog.defaults(),
        customRules: const [],
        finalTarget: RouteTarget.direct,
      );
      expect(global.stage, 'global');
      expect(global.target, RouteTarget.proxy);

      final direct = RouteInspector.inspect(
        query: 'openai.com',
        settings: const AppSettings(proxyMode: ProxyMode.direct),
        scenes: SceneCatalog.defaults(),
        customRules: const [],
        finalTarget: RouteTarget.proxy,
      );
      expect(direct.stage, 'direct');
      expect(direct.target, RouteTarget.direct);
    });
  });

  test('AppRepository.parseStoreJson merges default scenes on import', () {
    final parsed = AppRepository.parseStoreJson('''
{
  "version": 1,
  "settings": {"language": "en", "mixedPort": 17890},
  "subscriptions": [],
  "scenes": [
    {
      "id": "work",
      "titleZh": "公司内网",
      "titleEn": "Work",
      "descriptionZh": "",
      "descriptionEn": "",
      "emoji": "🏢",
      "builtin": false,
      "enabled": true,
      "target": {"kind": "direct"},
      "matchers": [{"kind": "domainSuffix", "value": "corp.local"}],
      "ruleSetIds": []
    }
  ],
  "customRules": []
}
''');
    expect(parsed.settings.language, 'en');
    expect(parsed.settings.mixedPort, 17890);
    expect(
      parsed.scenes.map((s) => s.id),
      containsAll(['ai', 'dev', 'streaming', 'cn-lan', 'ads', 'work']),
    );
    expect(parsed.customGroups, isEmpty);
  });

  group('CustomNodeGroup & Per-App Routing', () {
    test('compiles custom selector and urltest groups and routes app package to group', () {
      final nodes = [
        _node('🇭🇰 HK-IPLC-01', 'hk1.example.com'),
        _node('🇯🇵 JP-01', 'jp1.example.com'),
        _node('🇺🇸 US-01', 'us1.example.com'),
      ];
      final aiGroup = CustomNodeGroup(
        id: 'ai',
        name: 'AI 专线',
        kind: NodeGroupKind.urltest,
        regionCodes: const ['jp', 'us'],
        nodeTags: const ['🇭🇰 HK-IPLC-01'],
      );
      final emptyGroup = CustomNodeGroup(
        id: 'empty',
        name: 'Empty',
        kind: NodeGroupKind.selector,
        keyword: 'no-such-node',
      );
      final appRule = CustomRule(
        id: 'app1',
        enabled: true,
        matcher: const RuleMatcher(MatchKind.packageName, 'com.openai.chatgpt'),
        target: RouteTarget.group('ai'),
        note: 'ChatGPT',
      );
      final missingGroupRule = CustomRule(
        id: 'app2',
        enabled: true,
        matcher: const RuleMatcher(MatchKind.packageName, 'com.example.app'),
        target: RouteTarget.group('empty'),
      );

      final result = SingboxConfigCompiler.compile(
        settings: const AppSettings(),
        nodes: nodes,
        scenes: const [],
        customRules: [appRule, missingGroupRule],
        customGroups: [aiGroup, emptyGroup],
        finalTarget: RouteTarget.proxy,
      );

      final outbounds = (result.config['outbounds'] as List)
          .cast<Map<String, dynamic>>();
      final compiledAi = outbounds.firstWhere((o) => o['tag'] == 'group-ai');
      expect(compiledAi['type'], 'urltest');
      expect(compiledAi['outbounds'], [
        '🇭🇰 HK-IPLC-01',
        '🇯🇵 JP-01',
        '🇺🇸 US-01',
      ]);

      final proxyOut = outbounds.firstWhere((o) => o['tag'] == 'proxy');
      expect(proxyOut['outbounds'], contains('group-ai'));

      final rules = (result.config['route']['rules'] as List)
          .cast<Map<String, dynamic>>();
      final chatRule = rules.firstWhere(
        (r) => r['package_name']?.contains('com.openai.chatgpt') == true,
      );
      expect(chatRule['outbound'], 'group-ai');

      final fallbackRule = rules.firstWhere(
        (r) => r['package_name']?.contains('com.example.app') == true,
      );
      expect(fallbackRule['outbound'], 'proxy');
      expect(result.warnings.join(' '), contains('Empty'));
    });

    test('EngineService.humanizeError translates common errors', () {
      expect(
        EngineService.humanizeError(
          'listen tcp: address already in use',
          isZh: true,
        ),
        contains('端口'),
      );
      expect(
        EngineService.humanizeError('VPN permission was denied.', isZh: true),
        contains('VPN 权限'),
      );
    });
  });
}
