import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart'
    show
        Icons,
        InkWell,
        Material,
        Scrollable,
        ScrollableState,
        SingleChildScrollView,
        Switch,
        TextField,
        Theme,
        Tooltip,
        ValueKey;
import 'package:routa/app/app.dart';
import 'package:routa/app/state/app_controller.dart';
import 'package:routa/app/state/app_ui_state.dart';
import 'package:routa/app/theme/routa_theme.dart' show RoutaPalette;
import 'package:routa/app/widgets/routa_widgets.dart'
    show LatencyProbeButton;
import 'package:routa/features/proxies/proxies_page.dart' show ProxiesPage;
import 'package:routa/core/engine/engine_service.dart';
import 'package:routa/core/models/app_ui_state.dart';
import 'package:routa/core/models/routing.dart';
import 'package:routa/core/routing/rule_set_manager.dart';
import 'package:routa/core/storage/app_repository.dart';
import 'package:routa/features/dashboard/dashboard_page.dart'
    show DashboardPage, HomeVpnSwitch;

Finder _vpnTooltip(String message) =>
    find.byWidgetPredicate((w) => w is Tooltip && w.message == message);

Future<({EngineService engine, ProviderContainer container, Directory dir})>
_bootstrap(
  WidgetTester tester,
  String prefix, {
  AppUiState? uiState,
}) async {
  final tempDir = Directory.systemTemp.createTempSync(prefix);
  final repo = await tester.runAsync(
    () => AppRepository.load(overrideDataDir: tempDir.path),
  );
  if (uiState != null) {
    await tester.runAsync(() => repo!.saveUiState(uiState));
  }
  addTearDown(() async {
    for (var i = 0; i < 4; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 30));
      try {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
        return;
      } catch (_) {}
    }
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
    UncontrolledProviderScope(container: container, child: const RoutaApp()),
  );
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 200));
  return (engine: engine, container: container, dir: tempDir);
}

void main() {
  testWidgets(
    'Routa shell renders 3 main tabs and activity is a secondary page',
    (WidgetTester tester) async {
      final ctx = await _bootstrap(tester, 'routa_widget_test_');

      expect(find.text('连接'), findsAtLeastNWidgets(1));
      expect(find.text('线路'), findsAtLeastNWidgets(1));
      expect(find.text('设置'), findsAtLeastNWidgets(1));
      expect(find.text('分流'), findsNothing);
      expect(find.byIcon(Icons.route_outlined), findsOneWidget);
      expect(find.byIcon(Icons.hub_outlined), findsNothing);

      // Activity is reached from the live activity card on Connect.
      final activityLabel = find.text('活跃连接').first;
      await tester.ensureVisible(activityLabel);
      await tester.pump();
      await tester.tap(activityLabel);
      await tester.pumpAndSettle();
      expect(find.text('活动与日志'), findsAtLeastNWidgets(1));
      expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();

      // Hiding the Activity shortcut leaves the active-connections card
      // intact but non-clickable, with no Activity & Logs label on Home.
      ctx.container
          .read(appControllerProvider.notifier)
          .updateSettings(
            ctx.container
                .read(appControllerProvider)
                .settings
                .copyWith(showActivityLogEntry: false),
          );
      await tester.pump();
      expect(find.text('活动与日志'), findsNothing);
      await tester.tap(find.text('活跃连接').first);
      await tester.pumpAndSettle();
      expect(find.text('活动与日志'), findsNothing);
      ctx.container
          .read(appControllerProvider.notifier)
          .updateSettings(
            ctx.container
                .read(appControllerProvider)
                .settings
                .copyWith(showActivityLogEntry: true),
          );
      await tester.pump();

      await tester.tap(find.text('线路').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      await tester.tap(find.text('设置').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text('连接与网络'), findsOneWidget);
      expect(find.text('分流与规则'), findsAtLeastNWidgets(1));

      await tester.runAsync(() => ctx.engine.dispose());
    },
  );

  testWidgets(
    'Populated 3 tabs and activity page have no layout overflow on narrow phone (360x780)',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final ctx = await _bootstrap(tester, 'routa_overflow_test_');
      ctx.container.read(appControllerProvider.notifier).loadDemoData();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pump(const Duration(seconds: 4));
      await tester.pumpAndSettle();

      for (final tab in ['连接', '线路', '设置']) {
        await tester.tap(find.text(tab).last);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
      }
      await tester.tap(find.text('连接').last);
      await tester.pump();
      final activityLabel = find.text('活跃连接').first;
      await tester.ensureVisible(activityLabel);
      await tester.pump();
      await tester.tap(activityLabel);
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.arrow_back_rounded));
      await tester.pumpAndSettle();

      // English + dark theme on the same narrow viewport.
      ctx.container.read(appControllerProvider.notifier).setLanguage('en');
      ctx.container
          .read(appControllerProvider.notifier)
          .updateSettings(
            ctx.container
                .read(appControllerProvider)
                .settings
                .copyWith(themeMode: 'dark'),
          );
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));
      for (final tab in ['Connect', 'Proxies', 'Settings']) {
        await tester.tap(find.text(tab).last);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 200));
      }
      await tester.tap(find.text('Connect').last);
      await tester.pump();
      final activityLabelEn = find.text('Connections').first;
      await tester.ensureVisible(activityLabelEn);
      await tester.pump();
      await tester.tap(activityLabelEn);
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);

      await tester.runAsync(() => ctx.engine.dispose());
    },
  );

  testWidgets('Settings hub opens secondary pages without overflow', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final ctx = await _bootstrap(tester, 'routa_settings_nav_test_');
    ctx.container.read(appControllerProvider.notifier).loadDemoData();
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    await tester.tap(find.text('设置').last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    Future<void> openAndBack(String label) async {
      final target = find.text(label).first;
      await tester.ensureVisible(target);
      await tester.pump();
      await tester.tap(target);
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.arrow_back_rounded), findsAtLeastNWidgets(1));
      await tester.tap(find.byIcon(Icons.arrow_back_rounded).first);
      await tester.pumpAndSettle();
    }

    await openAndBack('DNS');
    await openAndBack('高级连接');
    await openAndBack('Tailscale');
    await openAndBack('外观与语言');
    await openAndBack('启动与省电');
    await openAndBack('更新与关于');
    await openAndBack('备份与同步');
    await openAndBack('分流与规则');
    await openAndBack('诊断与内核');

    // Repeat in English to validate longer labels on the narrow viewport.
    ctx.container.read(appControllerProvider.notifier).setLanguage('en');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await openAndBack('Advanced connection');
    await openAndBack('Appearance & language');
    await openAndBack('Updates & about');
    await openAndBack('Routing & rules');
    await openAndBack('Diagnostics & core');

    await tester.runAsync(() => ctx.engine.dispose());
  });

  testWidgets('Wide screens use a two-pane settings layout with privacy page', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final ctx = await _bootstrap(tester, 'routa_settings_wide_test_');
    await tester.tap(find.text('设置').last);
    await tester.pumpAndSettle();
    expect(find.text('外观与语言'), findsAtLeastNWidgets(1));
    expect(find.text('DNS'), findsNothing);

    await tester.tap(find.text('连接与网络').first);
    await tester.pumpAndSettle();
    expect(find.text('DNS'), findsAtLeastNWidgets(1));
    expect(find.text('分流与规则'), findsAtLeastNWidgets(1));

    await tester.tap(find.text('高级').first);
    await tester.pumpAndSettle();
    expect(find.text('诊断与内核'), findsAtLeastNWidgets(1));

    await tester.tap(find.text('数据与更新').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('更新与关于').first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('隐私说明'));
    await tester.pump();
    await tester.tap(find.text('隐私说明'));
    await tester.pumpAndSettle();
    expect(find.text('无账号 · 无遥测 · 无广告'), findsAtLeastNWidgets(1));
    expect(find.byIcon(Icons.arrow_back_rounded), findsAtLeastNWidgets(1));

    await tester.runAsync(() => ctx.engine.dispose());
  });

  testWidgets(
    'Power saver switch defaults off and persists when toggled',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final ctx = await _bootstrap(tester, 'routa_power_saver_test_');
      expect(
        ctx.container.read(appControllerProvider).settings.powerSaver,
        isFalse,
      );

      await tester.tap(find.text('设置').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('启动与省电'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('一键省电'));
      await tester.pump();
      expect(find.text('后台释放界面进程'), findsNothing);
      final switches = find.byType(Switch);
      expect(switches, findsAtLeastNWidgets(2));
      await tester.tap(switches.last);
      await tester.pumpAndSettle();
      expect(
        ctx.container.read(appControllerProvider).settings.powerSaver,
        isTrue,
      );

      await tester.tap(switches.last);
      await tester.pumpAndSettle();
      expect(
        ctx.container.read(appControllerProvider).settings.powerSaver,
        isFalse,
      );

      await tester.runAsync(() => ctx.engine.dispose());
    },
  );

  testWidgets(
    'Restores last tab, settings category and stable secondary page',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final ctx = await _bootstrap(
        tester,
        'routa_nav_restore_test_',
        uiState: const AppUiState(
          tab: 2,
          settingsCategory: 1,
          routes: ['settings/dns'],
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('DNS 防泄露'), findsAtLeastNWidgets(1));
      expect(find.byIcon(Icons.arrow_back_rounded), findsAtLeastNWidgets(1));
      final ui = ctx.container.read(appUiStateProvider).state;
      expect(ui.tab, 2);
      expect(ui.settingsCategory, 1);
      expect(ui.routes, ['settings/dns']);

      await tester.runAsync(() => ctx.engine.dispose());
    },
  );

  testWidgets(
    'Tapping home current-line card opens the Proxies tab',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final ctx = await _bootstrap(tester, 'routa_home_to_proxies_test_');
      final ctrl = ctx.container.read(appControllerProvider.notifier);
      ctrl.loadDemoData();
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));

      expect(ctx.container.read(appUiStateProvider).state.tab, 0);
      await tester.tap(find.text('选择订阅或节点组').first);
      await tester.pumpAndSettle();

      expect(ctx.container.read(appUiStateProvider).state.tab, 1);
      expect(find.text('搜索订阅 / 节点组 / 节点'), findsOneWidget);
      expect(find.text('优选'), findsNothing);

      await tester.runAsync(() => ctx.engine.dispose());
    },
  );

  testWidgets(
    'Rule editor supports multiple conditions and hides port for new rules',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final ctx = await _bootstrap(tester, 'routa_rule_editor_test_');
      await tester.tap(find.text('设置').last);
      await tester.pumpAndSettle();
      final routingRow = find.text('分流与规则');
      await tester.ensureVisible(routingRow);
      await tester.tap(routingRow);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('新建'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('新建自定义规则'));
      await tester.pumpAndSettle();

      ctx.container.read(appControllerProvider.notifier).addCustomGroup(
        CustomNodeGroup(
          id: 'ai',
          name: 'AI 专线',
          kind: NodeGroupKind.selector,
        ),
      );
      await tester.pump();

      expect(find.text('匹配条件'), findsOneWidget);
      expect(find.text('添加条件'), findsOneWidget);
      expect(find.textContaining('不同条件类型需同时满足'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // Node groups remain valid rule targets even though they cannot be
      // selected as the current VPN exit.
      final proxyTarget = find.text('默认代理');
      await tester.ensureVisible(proxyTarget);
      await tester.pump();
      await tester.tap(proxyTarget);
      await tester.pumpAndSettle();
      expect(find.text('自定义节点组'), findsOneWidget);
      expect(find.text('AI 专线'), findsOneWidget);
      await tester.tap(find.text('AI 专线'));
      await tester.pumpAndSettle();
      expect(find.text('节点组 · AI 专线'), findsOneWidget);

      // Open the kind dropdown: port must not be offered for new rules.
      await tester.tap(find.text('域名后缀').first);
      await tester.pumpAndSettle();
      expect(find.text('端口'), findsNothing);
      await tester.tap(find.text('IP / CIDR').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('添加条件'));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.delete_outline_rounded), findsNWidgets(2));
      expect(tester.takeException(), isNull);

      await tester.runAsync(() => ctx.engine.dispose());
    },
  );

  testWidgets(
    'Manual node editor uses roomy responsive fields on a narrow phone',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final ctx = await _bootstrap(tester, 'routa_node_editor_test_');
      await tester.tap(find.text('线路').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('添加'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('手动添加节点'));
      await tester.pumpAndSettle();

      expect(find.text('手动添加节点'), findsOneWidget);
      final portField = find.byWidgetPredicate(
        (w) => w is TextField && w.controller?.text == '443',
      );
      expect(portField, findsOneWidget);
      expect(tester.getSize(portField).width, greaterThanOrEqualTo(100));
      expect(tester.takeException(), isNull);

      // Expanding TLS options must stay full-width and overflow-free.
      await tester.tap(find.text('TLS'));
      await tester.pumpAndSettle();
      expect(find.text('SNI'), findsOneWidget);
      expect(find.text('跳过校验'), findsOneWidget);
      expect(tester.takeException(), isNull);

      // JSON mode still fits and keeps the name field.
      await tester.tap(find.text('JSON'));
      await tester.pumpAndSettle();
      expect(find.text('表单模式'), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.runAsync(() => ctx.engine.dispose());
    },
  );

  testWidgets(
    'Add subscription opens as a full editor page on a narrow phone',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final ctx = await _bootstrap(tester, 'routa_editor_page_test_');
      await tester.tap(find.text('线路').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('添加'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('添加订阅'));
      await tester.pumpAndSettle();
      expect(find.text('添加订阅'), findsAtLeastNWidgets(1));
      expect(find.byType(TextField), findsAtLeastNWidgets(1));
      await tester.tap(find.byTooltip('关闭').first);
      await tester.pumpAndSettle();
      expect(find.text('添加订阅'), findsNothing);

      await tester.runAsync(() => ctx.engine.dispose());
    },
  );

  testWidgets(
    'Proxies page shows custom group badge and locks disabled subscriptions',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final ctx = await _bootstrap(tester, 'routa_proxies_test_');
      final ctrl = ctx.container.read(appControllerProvider.notifier);
      ctrl.loadDemoData();
      await tester.pump();
      final sub = ctx.container.read(appControllerProvider).subscriptions.first;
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
      ctrl.debugSetConnected(connectedAt: DateTime.now());
      await tester.pump();

      await tester.tap(find.text('线路').last);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(find.text('AI 专线'), findsOneWidget);
      expect(find.text('节点组'), findsAtLeastNWidgets(1));
      expect(find.text(sub.name), findsOneWidget);
      // Subscriptions section comes first; node groups are a separate section
      // and no longer offer a set-as-exit action.
      expect(find.text('订阅'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('订阅')).dy,
        lessThan(tester.getTopLeft(find.text('节点组').first).dy),
      );
      expect(find.text('使用'), findsNothing);
      expect(find.text('当前出口'), findsNothing);
      expect(find.text(sub.nodes.last.name), findsNothing);

      await tester.tap(find.text(sub.name));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text(sub.nodes.last.name), findsOneWidget);
      // Untested nodes hide the latency placeholder and expose a compact
      // per-node probe button instead.
      expect(find.text('—'), findsNothing);
      expect(find.byType(LatencyProbeButton), findsNWidgets(sub.nodes.length));

      await tester.tap(find.byTooltip('更多').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('停用订阅'));
      await tester.pumpAndSettle();
      expect(find.text(sub.nodes.last.name), findsNothing);

      await tester.tap(find.text(sub.name));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      expect(find.text(sub.nodes.last.name), findsNothing);

      await tester.runAsync(() async {
        await ctx.engine.dispose();
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await tester.pump(const Duration(milliseconds: 50));
    },
  );

  testWidgets('Connected home fits read-only cards and inline VPN controls', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    tester.view.padding = const FakeViewPadding(top: 24);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);

    final ctx = await _bootstrap(tester, 'routa_home_fit_test_');
    final ctrl = ctx.container.read(appControllerProvider.notifier);
    ctrl.loadDemoData();
    await tester.pump();
    ctrl.debugSetConnected(
      connectedAt: DateTime.now().subtract(
        const Duration(minutes: 16, seconds: 50),
      ),
      latency: 215,
      corePath: 'routa-core.exe',
      exitIp: const {
        'country': '美国',
        'city': '洛杉矶',
        'countryCode': 'US',
        'query': '23.45.67.153',
      },
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    // Session duration is labelled so it is not mistaken for a clock time.
    expect(find.text('已连接时长'), findsOneWidget);
    expect(find.text('00:16:50'), findsOneWidget);
    // Clearer active-connection wording; latency lives only on the node card.
    expect(find.text('活跃连接'), findsOneWidget);
    expect(find.text('延迟'), findsNothing);
    expect(find.text('优选'), findsNothing);
    expect(find.text('215ms'), findsOneWidget);
    final latencyProbe = find.byType(LatencyProbeButton);
    expect(latencyProbe, findsOneWidget);
    expect(
      tester.getSize(
        find.descendant(of: latencyProbe, matching: find.byType(InkWell)),
      ),
      const Size(40, 40),
    );
    expect(tester.widget<LatencyProbeButton>(latencyProbe).onTest, isNotNull);
    expect(find.text('活动与日志'), findsNothing);
    expect(find.byIcon(Icons.visibility_off_rounded), findsOneWidget);
    expect(find.byIcon(Icons.copy_rounded), findsOneWidget);
    // Read-only cards and the dock controls are all present.
    expect(find.text('实时流量'), findsOneWidget);
    expect(find.text('网络检测'), findsOneWidget);
    expect(find.text('内存信息'), findsOneWidget);
    expect(_vpnTooltip('断开连接'), findsOneWidget);
    expect(find.text('一键省电'), findsNothing);
    // The VPN control capsule only exposes one compact action target; its
    // read-only status area must not be tappable.
    expect(find.byType(HomeVpnSwitch), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(HomeVpnSwitch),
        matching: find.byIcon(Icons.shield_rounded),
      ),
      findsOneWidget,
    );
    expect(
      find.descendant(
        of: find.byType(HomeVpnSwitch),
        matching: find.byIcon(Icons.power_settings_new_rounded),
      ),
      findsNothing,
    );
    // The VPN capsule matches the current-line card width and is taller.
    expect(
      tester.getSize(find.byKey(const ValueKey('home_vpn_capsule'))).width,
      closeTo(
        tester.getSize(find.byKey(const ValueKey('home_line_card'))).width,
        0.1,
      ),
    );
    expect(
      tester.getSize(find.byKey(const ValueKey('home_vpn_capsule'))).height,
      greaterThanOrEqualTo(72),
    );
    // Home content fills the available viewport height, so the VPN control
    // lands near the bottom with only normal bottom padding below it.
    final homeRect = tester.getRect(find.byType(DashboardPage));
    final vpnRect = tester.getRect(find.byType(HomeVpnSwitch));
    expect(homeRect.bottom - vpnRect.bottom, lessThanOrEqualTo(24));
    // VPN controls sit in normal flow directly below the current-line card.
    expect(
      tester.getTopLeft(find.byType(HomeVpnSwitch)).dy -
          tester.getBottomLeft(
            find.byKey(const ValueKey('home_line_card')),
          ).dy,
      lessThanOrEqualTo(20),
    );
    expect(
      find.ancestor(
        of: find.text('已连接'),
        matching: find.byType(InkWell),
      ),
      findsNothing,
    );
    final vpnAction = find.ancestor(
      of: find.byIcon(Icons.pause_rounded),
      matching: find.byType(InkWell),
    );
    expect(vpnAction, findsOneWidget);
    expect(tester.getSize(vpnAction), const Size(48, 48));
    // Mode names stay unchanged after the redesign, and the segmented
    // control sits above the current-line card.
    expect(find.text('规则'), findsOneWidget);
    expect(find.text('全局'), findsOneWidget);
    expect(find.text('直连'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('规则')).dy,
      lessThan(tester.getTopLeft(find.text('选择订阅或节点组')).dy),
    );
    // Exit row uses the flag already embedded in the line, not a second globe.
    expect(find.byIcon(Icons.public_rounded), findsNothing);
    expect(find.textContaining('23.**.**.153'), findsOneWidget);
    expect(find.textContaining('23.45.67.153'), findsNothing);

    // Eye icon reflects visibility state: hidden first, then visible.
    expect(
      tester.getSize(find.byTooltip('显示完整 IP')).width,
      greaterThanOrEqualTo(48),
    );
    expect(
      tester.getSize(find.byTooltip('复制 IP')).height,
      greaterThanOrEqualTo(48),
    );
    await tester.tap(find.byIcon(Icons.visibility_off_rounded));
    await tester.pump();
    expect(find.textContaining('23.45.67.153'), findsOneWidget);
    expect(find.byIcon(Icons.visibility_rounded), findsOneWidget);
    await tester.tap(find.byIcon(Icons.visibility_rounded));
    await tester.pump();
    expect(find.textContaining('23.**.**.153'), findsOneWidget);
    expect(find.byIcon(Icons.visibility_off_rounded), findsOneWidget);

    // Compact cards fill one 360x780 screen directly without needing a
    // scroll wrapper on the connected home.
    expect(
      find.descendant(
        of: find.byType(DashboardPage),
        matching: find.byType(SingleChildScrollView),
      ),
      findsNothing,
    );
    expect(_vpnTooltip('断开连接'), findsOneWidget);
    expect(find.text('内存信息'), findsOneWidget);
    expect(tester.takeException(), isNull);

    // Copy always copies the full IP, even while the row is masked.
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    await tester.tap(find.byIcon(Icons.copy_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(copied, '23.45.67.153');
    expect(find.text('已复制出口 IP'), findsOneWidget);

    // English labels stay compact because the action button is icon-only.
    ctrl.updateSettings(ctrl.state.settings.copyWith(language: 'en'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Connected'), findsOneWidget);
    expect(_vpnTooltip('Disconnect'), findsOneWidget);
    expect(find.byIcon(Icons.pause_rounded), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.runAsync(() => ctx.engine.dispose());
  });

  testWidgets(
    'Home adapts card heights on shorter screens and scrolls safely',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final ctx = await _bootstrap(tester, 'routa_home_short_screen_test_');
      final ctrl = ctx.container.read(appControllerProvider.notifier);
      ctrl.loadDemoData();
      await tester.pump();
      ctrl.debugSetConnected(
        connectedAt: DateTime.now(),
        latency: 120,
        corePath: 'routa-core.exe',
        exitIp: const {
          'country': '美国',
          'city': '洛杉矶',
          'countryCode': 'US',
          'query': '23.45.67.153',
        },
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(tester.takeException(), isNull);
      final scrollable = find.descendant(
        of: find.byType(SingleChildScrollView).first,
        matching: find.byType(Scrollable),
      );
      expect(
        tester.state<ScrollableState>(scrollable).position.maxScrollExtent,
        greaterThan(0),
      );

      await tester.runAsync(() async {
        await ctx.engine.dispose();
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await tester.pump(const Duration(milliseconds: 50));
    },
  );

  testWidgets(
    'Node group editor uses grouped picker and saves at 1.5x text scale',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final ctx = await _bootstrap(tester, 'routa_group_editor_test_');
      final ctrl = ctx.container.read(appControllerProvider.notifier);
      ctrl.loadDemoData();
      await tester.pump();
      await tester.pump(const Duration(seconds: 4));
      final state = ctx.container.read(appControllerProvider);
      final sub = state.subscriptions.firstWhere(
        (e) => e.enabled && e.nodes.isNotEmpty,
      );
      final node = sub.nodes.first;

      await tester.tap(find.text('线路').last);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('添加'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('新建节点组'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();

      expect(find.text('新建自定义节点组'), findsOneWidget);
      expect(find.text('节点组类型'), findsOneWidget);
      expect(find.text('动态成员'), findsOneWidget);
      expect(find.text('从所有订阅勾选节点'), findsOneWidget);
      // Subscriptions start collapsed by default inside the group editor.
      expect(find.text(node.name), findsNothing);
      expect(find.text('全选'), findsAtLeastNWidgets(1));
      expect(tester.takeException(), isNull);

      await tester.enterText(find.byType(TextField).first, 'AI 节点组');
      await tester.pump();
      final subHeader = find.text(sub.name);
      await tester.ensureVisible(subHeader);
      await tester.pump();
      await tester.tap(subHeader);
      await tester.pumpAndSettle();

      final nodeRow = find.text(node.name);
      await tester.ensureVisible(nodeRow);
      await tester.pump();
      await tester.tap(nodeRow);
      await tester.pump();
      expect(find.text('已选 1'), findsAtLeastNWidgets(1));
      expect(tester.takeException(), isNull);

      await tester.tap(find.text('保存节点组'));
      await tester.pumpAndSettle();
      final saved = ctx.container.read(appControllerProvider).customGroups;
      expect(saved, hasLength(1));
      expect(saved.first.name, 'AI 节点组');
      expect(saved.first.nodeTags, contains(node.tag));

      await tester.runAsync(() => ctx.engine.dispose());
    },
  );

  testWidgets(
    'Home capsule orders duration before power saver and exit-IP area is plain',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final ctx = await _bootstrap(tester, 'routa_home_polish_test_');
      final ctrl = ctx.container.read(appControllerProvider.notifier);
      ctrl.loadDemoData();
      await tester.pump();
      ctrl.debugSetConnected(
        connectedAt: DateTime.now(),
        latency: 120,
        corePath: 'routa-core.exe',
      );
      await tester.pump();

      // Without a detected exit IP, the plain text area itself re-detects
      // when tapped; there is no capsule-styled button.
      final retry = find.text('检测出口 IP');
      expect(retry, findsOneWidget);
      expect(
        find.ancestor(of: retry, matching: find.byType(InkWell)),
        findsNothing,
      );
      final retryArea = find.byKey(
        const ValueKey('network_detect_exit_area'),
      );
      expect(retryArea, findsOneWidget);
      expect(tester.getSize(retryArea).height, greaterThanOrEqualTo(44));
      expect(find.byIcon(Icons.settings_rounded), findsOneWidget);

      ctrl.updateSettings(ctrl.state.settings.copyWith(powerSaver: true));
      await tester.pump();
      expect(find.text('已连接时长'), findsOneWidget);
      expect(find.text('· 省电中'), findsOneWidget);
      expect(
        tester.getTopLeft(find.text('已连接时长')).dx,
        lessThan(tester.getTopLeft(find.text('· 省电中')).dx),
      );
      expect(tester.takeException(), isNull);

      await tester.runAsync(() async {
        await ctx.engine.dispose();
        await Future<void>.delayed(const Duration(milliseconds: 20));
      });
      await tester.pump(const Duration(milliseconds: 50));
    },
  );

  testWidgets('Wide home shows read-only columns and bottom action dock', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final ctx = await _bootstrap(tester, 'routa_home_wide_test_');
    final ctrl = ctx.container.read(appControllerProvider.notifier);
    ctrl.loadDemoData();
    await tester.pump();
    ctrl.debugSetConnected(
      connectedAt: DateTime.now().subtract(const Duration(minutes: 3)),
      latency: 167,
      corePath: 'routa-core.exe',
      exitIp: const {
        'country': '美国',
        'city': '洛杉矶',
        'countryCode': 'US',
        'isp': 'HostPapa',
        'query': '23.94.112.56',
      },
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('实时流量'), findsOneWidget);
    expect(find.text('网络检测'), findsOneWidget);
    expect(find.text('活跃连接'), findsOneWidget);
    expect(find.text('内存信息'), findsOneWidget);
    expect(_vpnTooltip('断开连接'), findsOneWidget);
    expect(find.text('已连接时长'), findsOneWidget);
    expect(find.text('一键省电'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.runAsync(() => ctx.engine.dispose());
  });

  testWidgets(
    'Connected home remains usable with 1.5x text scale on a narrow phone',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = 1.5;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final ctx = await _bootstrap(tester, 'routa_home_large_text_test_');
      final ctrl = ctx.container.read(appControllerProvider.notifier);
      ctrl.loadDemoData();
      await tester.pump();
      ctrl.debugSetConnected(
        connectedAt: DateTime.now().subtract(
          const Duration(minutes: 16, seconds: 50),
        ),
        latency: 215,
        corePath: 'routa-core.exe',
        exitIp: const {
          'country': '美国',
          'city': '洛杉矶',
          'countryCode': 'US',
          'query': '23.45.67.153',
        },
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(tester.takeException(), isNull);
      expect(find.text('已连接时长'), findsOneWidget);
      expect(find.text('活动与日志'), findsNothing);
      await tester.runAsync(() => ctx.engine.dispose());
    },
  );

  testWidgets(
    'Proxies highlights active node only inside the selected scope',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final ctx = await _bootstrap(tester, 'routa_proxies_scope_highlight_');
      final ctrl = ctx.container.read(appControllerProvider.notifier);
      ctrl.loadDemoData();
      await tester.pump();

      final s = ctx.container.read(appControllerProvider);
      final sub = s.subscriptions.firstWhere((e) => e.enabled && e.nodes.isNotEmpty);
      final node = sub.nodes.first;
      ctrl.addCustomGroup(
        CustomNodeGroup(
          id: 'grp-scope-test',
          name: '测试节点组',
          kind: NodeGroupKind.selector,
          nodeTags: [node.tag],
        ),
      );
      await tester.pump();
      await ctrl.selectTarget(node.tag, scope: 'grp:grp-scope-test');
      await tester.pump();

      await tester.tap(find.text('线路').last);
      await tester.pumpAndSettle();

      // Expand both the subscription and the custom group.
      await tester.tap(find.text(sub.name));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('测试节点组'));
      await tester.pump();
      await tester.tap(find.text('测试节点组'));
      await tester.pumpAndSettle();

      final p = Theme.of(
        tester.element(find.byType(ProxiesPage)),
      ).extension<RoutaPalette>()!;
      int highlightedCount() {
        final materials = tester.widgetList<Material>(
          find.ancestor(
            of: find.text(node.name),
            matching: find.byType(Material),
          ),
        );
        return materials.where((m) => m.color == p.accentSoft).length;
      }

      // Only the row inside the selected custom group should be highlighted.
      expect(find.text(node.name), findsNWidgets(2));
      expect(highlightedCount(), 1);
      expect(
        tester.widget<Material>(
          find.ancestor(
            of: find.text(node.name).last,
            matching: find.byType(Material),
          ).first,
        ).color,
        p.accentSoft,
      );

      // Switching via the subscription row moves the highlight to the sub only.
      await tester.ensureVisible(find.text(node.name).first);
      await tester.pump();
      await tester.tap(find.text(node.name).first);
      await tester.pumpAndSettle();
      expect(highlightedCount(), 1);
      expect(
        tester.widget<Material>(
          find.ancestor(
            of: find.text(node.name).first,
            matching: find.byType(Material),
          ).first,
        ).color,
        p.accentSoft,
      );
      await tester.runAsync(() => ctx.engine.dispose());
    },
  );

}
