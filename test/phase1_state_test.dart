import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:routa/app/state/app_controller.dart';
import 'package:routa/core/compiler/singbox_config_compiler.dart';
import 'package:routa/core/engine/engine_service.dart';
import 'package:routa/core/models/app_settings.dart';
import 'package:routa/core/models/proxy_node.dart';
import 'package:routa/core/models/subscription.dart';
import 'package:routa/core/models/routing.dart';
import 'package:routa/core/routing/rule_set_manager.dart';
import 'package:routa/core/storage/app_repository.dart';

void main() {
  test('custom group keeps explicit node alive when its subscription is disabled and can be set as exit', () async {
    final tempDir = Directory.systemTemp.createTempSync('routa_phase1_test_');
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
    final ok = await ctrl.importPayload(
      [
        'vless://11111111-2222-3333-4444-555555555555@hk.example.com:443?encryption=none&security=tls&sni=hk.example.com&type=ws&path=%2Fws#HK-01',
        'vless://11111111-2222-3333-4444-555555555555@jp.example.com:443?encryption=none&security=tls&sni=jp.example.com&type=ws&path=%2Fws#JP-01',
      ].join('\n'),
      customName: 'Test Sub',
    );
    expect(ok, isTrue);

    var state = container.read(appControllerProvider);
    expect(state.subscriptions, hasLength(1));
    final sub = state.subscriptions.first;
    final picked = sub.nodes.last;

    ctrl.addCustomGroup(CustomNodeGroup(
      id: 'ai',
      name: 'AI 专线',
      kind: NodeGroupKind.selector,
      nodeTags: [picked.tag],
    ));
    ctrl.toggleSubscription(sub.id, false);

    state = container.read(appControllerProvider);
    expect(state.subscriptions.first.enabled, isFalse);
    expect(state.enabledNodes.map((n) => n.tag), contains(picked.tag));

    final compiled = SingboxConfigCompiler.compile(
      settings: state.settings,
      nodes: state.enabledNodes,
      scenes: state.scenes,
      customRules: state.customRules,
      customGroups: state.customGroups,
      finalTarget: state.settings.finalTarget,
    );
    final outbounds = (compiled.config['outbounds'] as List).cast<Map<String, dynamic>>();
    final groupOutbound = outbounds.firstWhere((o) => o['tag'] == 'group-ai');
    expect(groupOutbound['outbounds'], contains(picked.tag));
    final proxy = outbounds.firstWhere((o) => o['tag'] == SingboxConfigCompiler.proxyTag);
    expect(proxy['outbounds'], contains('group-ai'));

    // A node group is only a scope/rule target, never the active exit itself.
    await ctrl.selectTarget('group-ai');
    state = container.read(appControllerProvider);
    expect(state.settings.selectedNodeTag, isNot('group-ai'));
    await ctrl.selectTarget(picked.tag, scope: 'grp:ai');
    state = container.read(appControllerProvider);
    expect(state.settings.selectedNodeTag, picked.tag);
    expect(state.settings.selectedScope, 'grp:ai');
    expect(state.activeNodeTag, picked.tag);

    await engine.dispose();
  });

  test('selecting auto or a node persists the exit choice for the next compile', () async {
    final tempDir = Directory.systemTemp.createTempSync('routa_phase1_exit_test_');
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
    await ctrl.importPayload(
      'vless://11111111-2222-3333-4444-555555555555@hk.example.com:443?encryption=none&security=tls&sni=hk.example.com&type=ws&path=%2Fws#HK-01',
      customName: 'Test Sub',
    );
    var state = container.read(appControllerProvider);
    final tag = state.enabledNodes.first.tag;

    await ctrl.selectTarget(tag);
    state = container.read(appControllerProvider);
    expect(state.settings.selectedNodeTag, tag);
    expect(state.settings.selectedScope, startsWith('sub:'));
    expect(state.activeNodeTag, tag);
    expect(state.settings.accent, 'cobalt');

    // Legacy global auto is not selectable as a concrete exit anymore.
    await ctrl.selectTarget(SingboxConfigCompiler.autoTag);
    state = container.read(appControllerProvider);
    expect(state.settings.selectedNodeTag, tag);

    final compiled = SingboxConfigCompiler.compile(
      settings: state.settings,
      nodes: state.enabledNodes,
      scenes: state.scenes,
      customRules: state.customRules,
      customGroups: state.customGroups,
      finalTarget: state.settings.finalTarget,
    );
    final outbounds = (compiled.config['outbounds'] as List).cast<Map<String, dynamic>>();
    final proxy = outbounds.firstWhere((o) => o['tag'] == SingboxConfigCompiler.proxyTag);
    expect(proxy['default'], tag);

    await engine.dispose();
  });

  test('startup migrates legacy group/auto exit to a concrete node and scope', () async {
    final tempDir = Directory.systemTemp.createTempSync('routa_phase1_migrate_');
    addTearDown(() {
      try {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      } catch (_) {}
    });
    final repo = await AppRepository.load(overrideDataDir: tempDir.path);
    final node = ProxyNode.fromOutbound({
      'type': 'trojan',
      'tag': 'HK-01',
      'server': 'hk.example.com',
      'server_port': 443,
      'password': 'pw',
    });
    final sub = Subscription(
      id: 's1',
      name: 'Sub',
      kind: SubscriptionKind.imported,
      nodes: [node],
      updatedAt: DateTime.now(),
    );
    await repo.save(
      StoreData(
        settings: const AppSettings(selectedNodeTag: 'group-ai'),
        subscriptions: [sub],
        scenes: const [],
        customRules: const [],
        customGroups: [
          CustomNodeGroup(
            id: 'ai',
            name: 'AI',
            kind: NodeGroupKind.selector,
            nodeTags: [node.tag],
          ),
        ],
      ),
    );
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
    final state = container.read(appControllerProvider);
    expect(state.settings.selectedNodeTag, node.tag);
    expect(state.settings.selectedScope, 'grp:ai');
    await engine.dispose();
  });

  test('default accent is Google Blue and can still be changed', () {
    const settings = AppSettings();
    expect(settings.accent, 'cobalt');
    expect(settings.copyWith(accent: 'emerald').accent, 'emerald');
    // Legacy 'obsidian' settings migrate to the Google Blue accent.
    expect(AppSettings.fromJson({'accent': 'obsidian'}).accent, 'cobalt');
  });
}
