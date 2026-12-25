import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:routa/app/state/app_controller.dart';
import 'package:routa/core/engine/engine_service.dart';
import 'package:routa/core/models/app_settings.dart';
import 'package:routa/core/models/app_ui_state.dart';
import 'package:routa/core/routing/rule_set_manager.dart';
import 'package:routa/core/storage/app_repository.dart';
import 'package:routa/app/theme/routa_theme.dart';
import 'package:routa/core/utils/net_probe.dart';
import 'package:material_ui/material_ui.dart';

Future<
  ({
    ProviderContainer container,
    AppController ctrl,
    EngineService engine,
    Directory dir,
  })
>
_setup() async {
  final dir = Directory.systemTemp.createTempSync('routa_misc_test_');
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
  return (container: container, ctrl: ctrl, engine: engine, dir: dir);
}

void main() {
  test('UI navigation state persists through ui_state.json', () async {
    final dir = Directory.systemTemp.createTempSync('routa_ui_state_test_');
    addTearDown(() {
      try {
        if (dir.existsSync()) dir.deleteSync(recursive: true);
      } catch (_) {}
    });
    final repo = await AppRepository.load(overrideDataDir: dir.path);
    expect(repo.loadUiState().tab, 0);
    expect(repo.loadUiState().settingsCategory, 0);
    expect(repo.loadUiState().routes, isEmpty);

    await repo.saveUiState(const AppUiState(
      tab: 2,
      settingsCategory: 1,
      routes: ['settings/dns', 'activity'],
    ));
    final reloaded = await AppRepository.load(overrideDataDir: dir.path);
    final state = reloaded.loadUiState();
    expect(state.tab, 2);
    expect(state.settingsCategory, 1);
    expect(state.routes, ['settings/dns', 'activity']);

    await File(reloaded.uiStatePath).writeAsString('not-json');
    expect(reloaded.loadUiState().tab, 0);
  });

  group('Dynamic color settings', () {
    test('light accents harmonize surfaces while dark stays neutral', () {
      final obsidian = RoutaPalette.light(RoutaPalette.obsidian);
      final cobalt = RoutaPalette.light(RoutaPalette.cobalt);
      expect(obsidian.bg, isNot(cobalt.bg));
      expect(obsidian.surfaceAlt, isNot(cobalt.surfaceAlt));
      expect(obsidian.border, isNot(cobalt.border));
      final darkA = RoutaPalette.dark(RoutaPalette.cobalt);
      final darkB = RoutaPalette.dark(RoutaPalette.emerald);
      expect(darkA.bg, darkB.bg);
      expect(darkA.surface, darkB.surface);
      expect(darkA.surfaceAlt, darkB.surfaceAlt);
      expect(darkA.bg, const Color(0xFF131314));
      expect(darkA.surface, const Color(0xFF1E1F20));
      expect(darkA.text, const Color(0xFFE3E3E3));
      expect(darkB.text, const Color(0xFFE3E3E3));
      expect(darkA.textSecondary, isNot(darkA.text));
      // Google Blue in dark mode lands on Google's tone-80 #A8C7FA.
      expect(darkA.accent, const Color(0xFFA8C7FA));
    });

    test('dynamicColor defaults on and persists through JSON', () {
      expect(const AppSettings().dynamicColor, isTrue);
      const off = AppSettings(dynamicColor: false);
      expect(off.toJson()['dynamicColor'], false);
      expect(AppSettings.fromJson(off.toJson()).dynamicColor, isFalse);
      expect(
        AppSettings.fromJson(const {'dynamicColor': true}).dynamicColor,
        isTrue,
      );
    });

    test('activity logs entry defaults on and persists through JSON', () {
      expect(const AppSettings().showActivityLogEntry, isTrue);
      const off = AppSettings(showActivityLogEntry: false);
      expect(off.toJson()['showActivityLogEntry'], false);
      expect(AppSettings.fromJson(off.toJson()).showActivityLogEntry, isFalse);
      expect(AppSettings.fromJson(const {}).showActivityLogEntry, isTrue);
    });

    test('strict DNS and power saver persist, and legacy release option migrates', () {
      const defaults = AppSettings();
      expect(defaults.strictDns, isFalse);
      expect(defaults.powerSaver, isFalse);
      const custom = AppSettings(strictDns: true, powerSaver: true);
      final restored = AppSettings.fromJson(custom.toJson());
      expect(restored.strictDns, isTrue);
      expect(restored.powerSaver, isTrue);
      final legacy = AppSettings.fromJson(const {});
      expect(legacy.strictDns, isFalse);
      expect(legacy.powerSaver, isFalse);
      final migrated = AppSettings.fromJson(const {'backgroundReleaseUi': true});
      expect(migrated.powerSaver, isTrue);
      final explicitOff = AppSettings.fromJson(const {
        'powerSaver': false,
        'backgroundReleaseUi': true,
      });
      expect(explicitOff.powerSaver, isFalse);
    });

    test('latency test URLs support multiple entries and legacy migration', () {
      expect(const AppSettings().delayTestUrl, defaultDelayTestUrl);
      const custom = AppSettings(
        delayTestUrl: 'https://example.com/204',
        delayTestUrls: ['http://a.example/204', 'https://example.com/204'],
      );
      final restored = AppSettings.fromJson(custom.toJson());
      expect(restored.delayTestUrl, 'https://example.com/204');
      expect(restored.delayTestUrls, const [
        'http://a.example/204',
        'https://example.com/204',
      ]);

      final legacy = AppSettings.fromJson(const {
        'delayTestUrl': legacyDefaultDelayTestUrl,
      });
      expect(legacy.delayTestUrl, defaultDelayTestUrl);
      expect(legacy.delayTestUrls, contains(defaultDelayTestUrl));
    });
  });

  group('Diagnostics and network probes', () {
    test(
      'diagnostics report includes status/logs and strips secrets',
      () async {
        final ctx = await _setup();
        addTearDown(() async {
          ctx.container.dispose();
          await Future<void>.delayed(const Duration(milliseconds: 20));
          try {
            if (ctx.dir.existsSync()) ctx.dir.deleteSync(recursive: true);
          } catch (_) {}
        });
        ctx.engine.appendLog('info', 'diagnostic-log-marker', 'app');
        ctx.engine.appendLog(
          'error',
          'fetch failed https://user:pw@sub.example.com:8443/sub/AbC123?flag=topsecret',
          'sub',
        );
        await Future<void>.delayed(const Duration(milliseconds: 30));
        ctx.ctrl.updateSettings(
          const AppSettings(
            tailscaleAuthKey: 'tskey-secret-xyz',
            webDavPassword: 'dav-secret-xyz',
          ),
        );
        final report = ctx.ctrl.buildDiagnosticsReport();
        expect(report, contains('Routa diagnostics'));
        expect(report, contains('diagnostic-log-marker'));
        expect(report, contains('https://sub.example.com:8443/[redacted]'));
        expect(report, isNot(contains('topsecret')));
        expect(report, isNot(contains('AbC123')));
        expect(report, isNot(contains('user:pw')));
        expect(report, isNot(contains('tskey-secret-xyz')));
        expect(report, isNot(contains('dav-secret-xyz')));
      },
    );

    test('tcpLatency succeeds on a listening socket', () async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);
      final latency = await NetProbe.tcpLatency(
        '127.0.0.1',
        server.port,
        timeout: const Duration(seconds: 2),
      );
      expect(latency, isNotNull);
      expect(latency!, greaterThanOrEqualTo(0));
    });

    test('cycleProxyMode rotates rule → global → direct → rule', () async {
      final ctx = await _setup();
      addTearDown(() async {
        ctx.container.dispose();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        try {
          if (ctx.dir.existsSync()) ctx.dir.deleteSync(recursive: true);
        } catch (_) {}
      });
      expect(
        ctx.container.read(appControllerProvider).settings.proxyMode,
        ProxyMode.rule,
      );
      ctx.ctrl.cycleProxyMode();
      expect(
        ctx.container.read(appControllerProvider).settings.proxyMode,
        ProxyMode.global,
      );
      ctx.ctrl.cycleProxyMode();
      expect(
        ctx.container.read(appControllerProvider).settings.proxyMode,
        ProxyMode.direct,
      );
      ctx.ctrl.cycleProxyMode();
      expect(
        ctx.container.read(appControllerProvider).settings.proxyMode,
        ProxyMode.rule,
      );
    });
  });
}
