import 'dart:io';
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show Switch;
import 'package:routa/app/app.dart';
import 'package:routa/app/state/app_controller.dart';
import 'package:routa/core/engine/engine_service.dart';
import 'package:routa/core/models/routing.dart';
import 'package:routa/core/routing/rule_set_manager.dart';
import 'package:routa/core/storage/app_repository.dart';

void main() {
  testWidgets('Routa shell renders 4 main navigation destinations with monitor in home', (WidgetTester tester) async {
    final repo = await tester.runAsync(() => AppRepository.load());
    final tempDir = Directory.systemTemp.createTempSync('routa_widget_test_');
    addTearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });
    final ruleSets = RuleSetManager(tempDir);
    final engine = EngineService(repo: repo!, ruleSets: ruleSets);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          repositoryProvider.overrideWithValue(repo),
          ruleSetManagerProvider.overrideWithValue(ruleSets),
          engineProvider.overrideWithValue(engine),
        ],
        child: const RoutaApp(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('首页'), findsAtLeastNWidgets(1));
    expect(find.text('节点'), findsAtLeastNWidgets(1));
    expect(find.text('分流'), findsAtLeastNWidgets(1));
    expect(find.text('设置'), findsAtLeastNWidgets(1));
    expect(find.text('监控'), findsAtLeastNWidgets(1));

    // Monitoring is hosted inside Home as a secondary tab.
    await tester.tap(find.text('监控').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('概览'), findsAtLeastNWidgets(1));

    await tester.tap(find.text('节点').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.text('分流').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    await tester.tap(find.text('设置').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    await tester.runAsync(() => engine.dispose());
  });

  testWidgets('Populated 4 tabs and home monitor have no layout overflow on narrow phone (360x780)', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = await tester.runAsync(() => AppRepository.load());
    final tempDir = Directory.systemTemp.createTempSync('routa_overflow_test_');
    addTearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });
    final ruleSets = RuleSetManager(tempDir);
    final engine = EngineService(repo: repo!, ruleSets: ruleSets);

    final container = ProviderContainer(
      overrides: [
        repositoryProvider.overrideWithValue(repo),
        ruleSetManagerProvider.overrideWithValue(ruleSets),
        engineProvider.overrideWithValue(engine),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const RoutaApp(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // Load demo data so cards, badges, quota bars, and groups are all rendered.
    container.read(appControllerProvider.notifier).loadDemoData();
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));

    for (final tab in ['首页', '节点', '分流', '设置']) {
      await tester.tap(find.text(tab).last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.tap(find.text('首页').last);
    await tester.pump();
    await tester.tap(find.text('监控').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // Check English mode and dark theme on the same narrow viewport too.
    container.read(appControllerProvider.notifier).setLanguage('en');
    container.read(appControllerProvider.notifier).updateSettings(
          container.read(appControllerProvider).settings.copyWith(themeMode: 'dark'),
        );
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));
    for (final tab in ['Home', 'Proxies', 'Routing', 'Settings']) {
      await tester.tap(find.text(tab).last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.tap(find.text('Home').last);
    await tester.pump();
    await tester.tap(find.text('Monitor').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    await tester.runAsync(() => engine.dispose());
  });

  testWidgets('Proxies page shows custom group badge and locks disabled subscriptions', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final repo = await tester.runAsync(() => AppRepository.load());
    final tempDir = Directory.systemTemp.createTempSync('routa_proxies_test_');
    addTearDown(() {
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });
    final ruleSets = RuleSetManager(tempDir);
    final engine = EngineService(repo: repo!, ruleSets: ruleSets);

    final container = ProviderContainer(
      overrides: [
        repositoryProvider.overrideWithValue(repo),
        ruleSetManagerProvider.overrideWithValue(ruleSets),
        engineProvider.overrideWithValue(engine),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const RoutaApp(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    final ctrl = container.read(appControllerProvider.notifier);
    ctrl.loadDemoData();
    await tester.pump();
    final sub = container.read(appControllerProvider).subscriptions.first;
    ctrl.addCustomGroup(
      CustomNodeGroup(
        id: 'ai',
        name: 'AI 专线',
        kind: NodeGroupKind.selector,
        nodeTags: [sub.nodes.first.tag],
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 4));

    // Switch to Proxies tab.
    await tester.tap(find.text('节点').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    // Custom node group has explicit "节点组" badge.
    expect(find.text('AI 专线'), findsOneWidget);
    expect(find.text('节点组'), findsOneWidget);

    // Subscriptions start collapsed -> nodes are hidden until the header is tapped.
    expect(find.text(sub.name), findsOneWidget);
    expect(find.text(sub.nodes.last.name), findsNothing);

    await tester.tap(find.text(sub.name));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text(sub.nodes.last.name), findsOneWidget);

    // Turn subscription OFF -> it collapses and tapping its header cannot expand it.
    await tester.tap(find.byType(Switch).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text(sub.nodes.last.name), findsNothing);

    await tester.tap(find.text(sub.name));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text(sub.nodes.last.name), findsNothing);

    await tester.runAsync(() => engine.dispose());
  });
}
