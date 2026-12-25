import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:routa/app/state/app_controller.dart';
import 'package:routa/core/engine/engine_service.dart';
import 'package:routa/core/routing/rule_set_manager.dart';
import 'package:routa/core/storage/app_repository.dart';

Future<({ProviderContainer container, AppController ctrl, Directory dir})>
_setup() async {
  final tempDir = Directory.systemTemp.createTempSync('routa_exit_ip_test_');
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
  test('newer exit IP probe supersedes older in-flight result', () async {
    final ctx = await _setup();
    addTearDown(() async {
      ctx.container.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      try {
        if (ctx.dir.existsSync()) ctx.dir.deleteSync(recursive: true);
      } catch (_) {}
    });
    ctx.ctrl.debugSetConnected(connectedAt: DateTime.now());

    final firstGate = Completer<Map<String, dynamic>?>();
    final secondGate = Completer<Map<String, dynamic>?>();
    var calls = 0;
    ctx.ctrl.debugExitIpFetcher = (lang) {
      calls++;
      return calls == 1 ? firstGate.future : secondGate.future;
    };

    final first = ctx.ctrl.detectExitIp(silent: true);
    await Future<void>.delayed(Duration.zero);
    expect(ctx.container.read(appControllerProvider).checkingExitIp, isTrue);

    final second = ctx.ctrl.detectExitIp(silent: true);
    secondGate.complete({'query': '2.2.2.2'});
    expect((await second)?['query'], '2.2.2.2');
    expect(
      ctx.container.read(appControllerProvider).exitIp?['query'],
      '2.2.2.2',
    );
    expect(ctx.container.read(appControllerProvider).checkingExitIp, isFalse);

    // Old response completes after the newer probe; it must be ignored.
    firstGate.complete({'query': '1.1.1.1'});
    expect(await first, isNull);
    expect(
      ctx.container.read(appControllerProvider).exitIp?['query'],
      '2.2.2.2',
    );
    expect(ctx.container.read(appControllerProvider).checkingExitIp, isFalse);
  });

  test('network change in background power saver defers exit IP refresh', () async {
    final ctx = await _setup();
    addTearDown(() async {
      ctx.container.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      try {
        if (ctx.dir.existsSync()) ctx.dir.deleteSync(recursive: true);
      } catch (_) {}
    });
    ctx.ctrl.setActiveTab(1);
    ctx.ctrl.updateSettings(
      ctx.container.read(appControllerProvider).settings.copyWith(powerSaver: true),
    );
    ctx.ctrl.debugSetConnected(
      connectedAt: DateTime.now(),
      exitIp: const {'query': '1.1.1.1'},
    );
    ctx.ctrl.setForeground(false);
    var fetches = 0;
    ctx.ctrl.debugExitIpFetcher = (lang) async {
      fetches++;
      return const {'query': '2.2.2.2'};
    };

    ctx.ctrl.onNetworkChanged();
    expect(ctx.ctrl.debugExitIpRefreshPending, isTrue);
    await Future<void>.delayed(const Duration(milliseconds: 1700));
    expect(fetches, 0);
    expect(ctx.ctrl.debugExitIpRefreshPending, isTrue);

    ctx.ctrl.setForeground(true);
    expect(ctx.ctrl.debugExitIpRefreshPending, isFalse);
    await Future<void>.delayed(const Duration(milliseconds: 1700));
    expect(fetches, 1);
    expect(
      ctx.container.read(appControllerProvider).exitIp?['query'],
      '2.2.2.2',
    );
  });

  test('stale probe failure does not surface an error notice', () async {
    final ctx = await _setup();
    addTearDown(() async {
      ctx.container.dispose();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      try {
        if (ctx.dir.existsSync()) ctx.dir.deleteSync(recursive: true);
      } catch (_) {}
    });
    ctx.ctrl.debugSetConnected(connectedAt: DateTime.now());
    final firstGate = Completer<Map<String, dynamic>?>();
    final secondGate = Completer<Map<String, dynamic>?>();
    var calls = 0;
    ctx.ctrl.debugExitIpFetcher = (lang) {
      calls++;
      return calls == 1 ? firstGate.future : secondGate.future;
    };

    final first = ctx.ctrl.detectExitIp(silent: false);
    await Future<void>.delayed(Duration.zero);
    final second = ctx.ctrl.detectExitIp(silent: true);
    secondGate.complete({'query': '3.3.3.3'});
    await second;
    final before = ctx.container.read(appControllerProvider).noticeSeq;

    firstGate.completeError(StateError('old network'));
    expect(await first, isNull);
    final state = ctx.container.read(appControllerProvider);
    expect(state.noticeSeq, before);
    expect(state.exitIp?['query'], '3.3.3.3');
    expect(state.checkingExitIp, isFalse);
  });
}
