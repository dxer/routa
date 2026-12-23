import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'app/state/app_controller.dart';
import 'core/engine/android_vpn_channel.dart';
import 'core/engine/engine_service.dart';
import 'core/routing/rule_set_manager.dart';
import 'core/storage/app_repository.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  String? overrideDataDir;
  if (Platform.isAndroid) {
    final paths = await AndroidVpnChannel.getPaths();
    if (paths != null) {
      overrideDataDir = '${paths.filesDir}/routa';
    }
  }
  final repo = await AppRepository.load(overrideDataDir: overrideDataDir);
  final ruleSets = RuleSetManager(Directory(repo.rulesetDir));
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
      ],
      child: const RoutaApp(),
    ),
  );
}
