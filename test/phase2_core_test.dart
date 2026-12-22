import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:routa/app/state/app_controller.dart';
import 'package:routa/core/compiler/singbox_config_compiler.dart';
import 'package:routa/core/engine/engine_service.dart';
import 'package:routa/core/import/deep_link.dart';
import 'package:routa/core/models/app_settings.dart';
import 'package:routa/core/models/proxy_node.dart';
import 'package:routa/core/models/routing.dart';
import 'package:routa/core/routing/rule_set_manager.dart';
import 'package:routa/core/storage/app_repository.dart';

void main() {
  group('Deep link parsing', () {
    test('parses clash://install-config and routa://install-config subscription links', () {
      final clash = parseDeepLink('clash://install-config?url=https%3A%2F%2Fsub.example.com%2Fapi%3Ftoken%3D1&name=Airport%20A');
      expect(clash, isNotNull);
      expect(clash!.isSubscription, isTrue);
      expect(clash.importText, 'https://sub.example.com/api?token=1');
      expect(clash.name, 'Airport A');

      final routa = parseDeepLink('routa://install-config?url=https%3A%2F%2Fsub.example.com%2Fb&name=B');
      expect(routa!.isSubscription, isTrue);
      expect(routa.importText, 'https://sub.example.com/b');
    });

    test('parses single node share link and payload params', () {
      const link = 'vless://11111111-2222-3333-4444-555555555555@hk.example.com:443?security=tls&sni=hk.example.com#HK';
      final viaUrl = parseDeepLink('routa://import?url=${Uri.encodeComponent(link)}&name=Node');
      expect(viaUrl, isNotNull);
      expect(viaUrl!.isSubscription, isFalse);
      expect(viaUrl.importText, link);
      expect(viaUrl.name, 'Node');

      final viaPayload = parseDeepLink('routa://import?payload=${Uri.encodeComponent(link)}');
      expect(viaPayload!.importText, link);

      expect(parseDeepLink('https://example.com'), isNull);
      expect(parseDeepLink('routa://'), isNull);
    });
  });

  group('Custom DNS compiler output', () {
    test('builds https/tls/udp/local DNS servers from custom definitions', () {
      const settings = AppSettings(
        remoteDnsId: 'custom',
        remoteDnsCustom: 'https://dns.example.com:8443/dns-query',
        directDnsId: 'custom',
        directDnsCustom: '223.5.5.5',
      );
      final result = SingboxConfigCompiler.compile(
        settings: settings,
        nodes: [ProxyNode.fromOutbound({'type': 'trojan', 'tag': 'HK', 'server': 'hk.example.com', 'server_port': 443, 'password': 'pw'})],
        scenes: const [],
        customRules: const [],
        finalTarget: RouteTarget.proxy,
      );
      final servers = (result.config['dns']['servers'] as List).cast<Map<String, dynamic>>();
      final remote = servers.firstWhere((s) => s['tag'] == 'dns-remote');
      expect(remote['type'], 'https');
      expect(remote['server'], 'dns.example.com');
      expect(remote['server_port'], 8443);
      expect(remote['path'], '/dns-query');
      expect(remote['detour'], SingboxConfigCompiler.proxyTag);
      final direct = servers.firstWhere((s) => s['tag'] == 'dns-direct');
      expect(direct['type'], 'udp');
      expect(direct['server'], '223.5.5.5');
      expect(direct.containsKey('detour'), isFalse);

      const tls = AppSettings(directDnsId: 'custom', directDnsCustom: 'tls://dns.alidns.com');
      final r2 = SingboxConfigCompiler.compile(
        settings: tls,
        nodes: const [],
        scenes: const [],
        customRules: const [],
        finalTarget: RouteTarget.proxy,
      );
      final s2 = (r2.config['dns']['servers'] as List).cast<Map<String, dynamic>>();
      expect(s2.firstWhere((s) => s['tag'] == 'dns-direct')['type'], 'tls');
      expect(s2.firstWhere((s) => s['tag'] == 'dns-direct')['server'], 'dns.alidns.com');

      const local = AppSettings(directDnsId: 'custom', directDnsCustom: 'system');
      final r3 = SingboxConfigCompiler.compile(
        settings: local,
        nodes: const [],
        scenes: const [],
        customRules: const [],
        finalTarget: RouteTarget.proxy,
      );
      final s3 = (r3.config['dns']['servers'] as List).cast<Map<String, dynamic>>();
      expect(s3.firstWhere((s) => s['tag'] == 'dns-direct')['type'], 'local');
    });
  });

  group('Custom rule-set persistence', () {
    test('round-trips customRuleSets through store JSON', () {
      final store = StoreData(
        settings: const AppSettings(),
        subscriptions: const [],
        scenes: const [],
        customRules: const [],
        customRuleSets: [
          CustomRuleSet(id: 'rs_1', name: 'My rules', url: 'https://example.com/my.srs'),
        ],
      );
      final parsed = AppRepository.parseStoreJson(prettyJson(store.toJson()));
      expect(parsed.customRuleSets, hasLength(1));
      expect(parsed.customRuleSets.single.id, 'rs_1');
      expect(parsed.customRuleSets.single.name, 'My rules');
      expect(parsed.customRuleSets.single.url, 'https://example.com/my.srs');
    });
  });

  group('Manual node CRUD & log level', () {
    test('adds manual nodes, updates and rewrites references when renamed', () async {
      final tempDir = Directory.systemTemp.createTempSync('routa_phase2_test_');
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

      final ctrl = container.read(appControllerProvider.notifier);
      final manual = ProxyNode.fromOutbound({
        'type': 'vless',
        'tag': 'Manual HK',
        'server': 'hk.example.com',
        'server_port': 443,
        'uuid': 'u-1',
      });
      ctrl.addManualNode(manual);
      var state = container.read(appControllerProvider);
      expect(state.subscriptions.where((s) => s.kind.name == 'manual'), hasLength(1));
      expect(state.findNode('Manual HK'), isNotNull);

      ctrl.addCustomGroup(CustomNodeGroup(id: 'g', name: 'G', kind: NodeGroupKind.selector, nodeTags: ['Manual HK']));
      state = container.read(appControllerProvider);
      // Custom group keeps manual node alive even when manual subscription disabled?
      expect(state.enabledNodes.map((n) => n.tag), contains('Manual HK'));

      controllerSelect(ctrl, 'Manual HK');
      expect(container.read(appControllerProvider).settings.selectedNodeTag, 'Manual HK');

      final renamed = ProxyNode.fromOutbound({
        'type': 'vless',
        'tag': 'Manual JP',
        'server': 'jp.example.com',
        'server_port': 443,
        'uuid': 'u-1',
      });
      ctrl.updateNode('Manual HK', renamed);
      state = container.read(appControllerProvider);
      expect(state.findNode('Manual HK'), isNull);
      expect(state.findNode('Manual JP'), isNotNull);
      expect(state.customGroups.single.nodeTags, ['Manual JP']);
      expect(state.settings.selectedNodeTag, 'Manual JP');

      ctrl.setLogLevel('debug');
      expect(container.read(appControllerProvider).logLevel, 'debug');
      ctrl.setLogLevel('verbose');
      expect(container.read(appControllerProvider).logLevel, 'warn');

      await engine.dispose();
    });
  });
}

void controllerSelect(AppController ctrl, String tag) {
  ctrl.selectTarget(tag);
}
