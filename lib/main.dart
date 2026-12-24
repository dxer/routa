import 'dart:io';
import 'dart:ui';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'app/state/app_controller.dart';
import 'core/engine/android_vpn_channel.dart';
import 'core/engine/engine_service.dart';
import 'core/routing/rule_set_manager.dart';
import 'core/storage/app_repository.dart';
import 'core/utils/crash_log.dart';

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  final startMinimized = Platform.isWindows && args.contains('--minimized');
  // Keep decoded image memory bounded; app icons can otherwise fill the
  // default 100MB/1000-image cache on devices with many installed apps.
  final imageCache = PaintingBinding.instance.imageCache;
  imageCache.maximumSize = 200;
  imageCache.maximumSizeBytes = 24 * 1024 * 1024;
  String? overrideDataDir;
  if (Platform.isAndroid) {
    final paths = await AndroidVpnChannel.getPaths();
    if (paths != null) {
      overrideDataDir = '${paths.filesDir}/routa';
    }
  }
  final repo = await AppRepository.load(overrideDataDir: overrideDataDir);
  CrashLog.install(repo.logsDir);
  final prevFlutterError = FlutterError.onError;
  FlutterError.onError = (details) {
    CrashLog.instance?.record(
      'flutter',
      details.exception,
      details.stack,
    );
    if (prevFlutterError != null) {
      prevFlutterError(details);
    } else {
      FlutterError.presentError(details);
    }
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    CrashLog.instance?.record('platform', error, stack);
    return false;
  };
  final ruleSets = RuleSetManager(Directory(repo.rulesetDir));
  // Seed bundled default rule sets so the first launch has working routing
  // rules even before any proxy/network is available.
  try {
    await ruleSets.seedBundledDefaults();
  } catch (_) {}
  final engine = EngineService(repo: repo, ruleSets: ruleSets);
  await engine.init();
  Color? systemAccent;
  if (Platform.isAndroid) {
    final argb = await AndroidVpnChannel.getSystemAccentColor();
    if (argb != null) systemAccent = Color(argb);
  }
  runApp(
    ProviderScope(
      overrides: [
        repositoryProvider.overrideWithValue(repo),
        ruleSetManagerProvider.overrideWithValue(ruleSets),
        engineProvider.overrideWithValue(engine),
        systemAccentProvider.overrideWithValue(systemAccent),
        startMinimizedProvider.overrideWithValue(startMinimized),
      ],
      child: const RoutaApp(),
    ),
  );
}
