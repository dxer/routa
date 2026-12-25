import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../models/app_settings.dart';
import '../models/app_ui_state.dart';
import '../models/routing.dart';
import '../models/subscription.dart';
import '../routing/catalogs.dart';

class LatencyCacheEntry {
  const LatencyCacheEntry({
    required this.latencyMs,
    required this.measuredAtMs,
  });

  final int latencyMs;
  final int measuredAtMs;

  Map<String, dynamic> toJson() => {
        'latencyMs': latencyMs,
        'measuredAtMs': measuredAtMs,
      };

  static LatencyCacheEntry? fromJson(Object? raw) {
    if (raw is! Map) return null;
    final latency = raw['latencyMs'];
    final at = raw['measuredAtMs'];
    if (latency is! num || at is! num) return null;
    final ms = latency.toInt();
    final measuredAt = at.toInt();
    if (ms < 0 || measuredAt <= 0) return null;
    return LatencyCacheEntry(latencyMs: ms, measuredAtMs: measuredAt);
  }
}

class StoreData {
  StoreData({
    required this.settings,
    required this.subscriptions,
    required this.scenes,
    required this.customRules,
    this.customGroups = const [],
    this.customRuleSets = const [],
  });

  AppSettings settings;
  List<Subscription> subscriptions;
  List<SceneCard> scenes;
  List<CustomRule> customRules;
  List<CustomNodeGroup> customGroups;
  List<CustomRuleSet> customRuleSets;

  Map<String, dynamic> toJson() => {
        'version': 1,
        'settings': settings.toJson(),
        'subscriptions': subscriptions.map((e) => e.toJson()).toList(),
        'scenes': scenes.map((e) => e.toJson()).toList(),
        'customRules': customRules.map((e) => e.toJson()).toList(),
        'customGroups': customGroups.map((e) => e.toJson()).toList(),
        'customRuleSets': customRuleSets.map((e) => e.toJson()).toList(),
      };
}

/// JSON-file backed persistence. Deliberately lightweight: the whole store is a
/// few kilobytes, so atomic rewrites keep startup fast and memory low.
class AppRepository {
  AppRepository._(this.dataDir, this.storeFile);

  final Directory dataDir;
  final File storeFile;

  static Future<AppRepository> load({String? overrideDataDir}) async {
    final dir = Directory(overrideDataDir ?? _resolveDataDir());
    await dir.create(recursive: true);
    final repo = AppRepository._(dir, File('${dir.path}${Platform.pathSeparator}store.json'));
    for (final sub in ['runtime', 'rulesets', 'logs', 'backups', 'core']) {
      await Directory('${dir.path}${Platform.pathSeparator}$sub').create(recursive: true);
    }
    return repo;
  }

  static String _resolveDataDir() {
    final sep = Platform.pathSeparator;
    if (Platform.isWindows) {
      final appData = Platform.environment['APPDATA'];
      if (appData != null && appData.isNotEmpty) return '$appData${sep}Routa';
    }
    final home = Platform.environment['HOME'] ?? Platform.environment['USERPROFILE'];
    if (home != null && home.isNotEmpty) {
      if (Platform.isMacOS) return '$home/Library/Application Support/Routa';
      return '$home$sep.config${sep}routa';
    }
    return '${Directory.current.path}$sep.routa';
  }

  String get runtimeDir => '${dataDir.path}${Platform.pathSeparator}runtime';
  String get rulesetDir => '${dataDir.path}${Platform.pathSeparator}rulesets';
  String get logsDir => '${dataDir.path}${Platform.pathSeparator}logs';
  String get backupsDir => '${dataDir.path}${Platform.pathSeparator}backups';
  String get coreDir => '${dataDir.path}${Platform.pathSeparator}core';
  String get runtimeConfigPath => '$runtimeDir${Platform.pathSeparator}config.json';
  String get uiStatePath => '${dataDir.path}${Platform.pathSeparator}ui_state.json';
  String get latencyCachePath =>
      '${dataDir.path}${Platform.pathSeparator}latency_cache.json';
  String get clashSecretPath => '$runtimeDir${Platform.pathSeparator}clash_secret';
  String get systemProxyMarkerPath => '$runtimeDir${Platform.pathSeparator}system_proxy.marker';

  StoreData loadStore() {
    final backup = File('${storeFile.path}.bak');
    if (!storeFile.existsSync()) {
      if (backup.existsSync()) {
        try {
          backup.renameSync(storeFile.path);
        } catch (_) {}
      }
    }
    if (!storeFile.existsSync()) {
      return StoreData(
        settings: const AppSettings(),
        subscriptions: [],
        scenes: SceneCatalog.defaults(),
        customRules: [],
      );
    }
    try {
      return parseStoreJson(storeFile.readAsStringSync());
    } catch (_) {
      // Keep the corrupted file for manual recovery and start with clean defaults.
      try {
        final stamp = DateTime.now().millisecondsSinceEpoch;
        storeFile.copySync('${storeFile.path}.corrupt.$stamp');
      } catch (_) {}
      return StoreData(
        settings: const AppSettings(),
        subscriptions: [],
        scenes: SceneCatalog.defaults(),
        customRules: [],
      );
    }
  }

  /// Parses a store document (also used by backup import, with the same
  /// defaults-merging behavior as startup).
  static StoreData parseStoreJson(String text) {
    final raw = jsonDecode(text);
    if (raw is! Map) throw const FormatException('store root must be an object');
    final map = Map<String, dynamic>.from(raw);
    final settings = AppSettings.fromJson(Map<String, dynamic>.from(map['settings'] as Map? ?? const {}));
    final subscriptions = (map['subscriptions'] as List? ?? const [])
        .map((e) => Subscription.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    final customRules = (map['customRules'] as List? ?? const [])
        .map((e) => CustomRule.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    final customGroups = (map['customGroups'] as List? ?? const [])
        .map((e) => CustomNodeGroup.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    final customRuleSets = (map['customRuleSets'] as List? ?? const [])
        .map((e) => CustomRuleSet.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    final storedScenes = (map['scenes'] as List? ?? const [])
        .map((e) => SceneCard.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    final merged = <SceneCard>[];
    final used = <String>{};
    for (final def in SceneCatalog.defaults()) {
      final existing = storedScenes.where((s) => s.id == def.id).toList();
      if (existing.isNotEmpty) {
        merged.add(existing.first);
        used.add(def.id);
      } else {
        merged.add(def);
      }
    }
    for (final s in storedScenes) {
      if (!used.contains(s.id)) {
        merged.add(s);
        used.add(s.id);
      }
    }
    return StoreData(
      settings: settings,
      subscriptions: subscriptions,
      scenes: merged,
      customRules: customRules,
      customGroups: customGroups,
      customRuleSets: customRuleSets,
    );
  }

  Map<String, LatencyCacheEntry> loadLatencyCache() {
    try {
      final file = File(latencyCachePath);
      if (!file.existsSync()) return const {};
      final raw = jsonDecode(file.readAsStringSync());
      if (raw is! Map) return const {};
      final entriesRaw = raw['entries'];
      if (entriesRaw is! Map) return const {};
      final out = <String, LatencyCacheEntry>{};
      entriesRaw.forEach((key, value) {
        final entry = LatencyCacheEntry.fromJson(value);
        if (entry != null) out[key.toString()] = entry;
      });
      return out;
    } catch (_) {
      return const {};
    }
  }

  Future<void> _latencySaveQueue = Future.value();

  Future<void> saveLatencyCache(Map<String, LatencyCacheEntry> entries) {
    _latencySaveQueue = _latencySaveQueue.then((_) async {
      final tmp = File('$latencyCachePath.tmp');
      final payload = {
        'version': 1,
        'entries': {
          for (final entry in entries.entries)
            entry.key: entry.value.toJson(),
        },
      };
      await tmp.writeAsString(jsonEncode(payload), flush: true);
      try {
        await tmp.rename(latencyCachePath);
      } catch (_) {
        // Windows rename over an existing file can fail; replace explicitly.
        final target = File(latencyCachePath);
        if (await target.exists()) {
          try {
            await target.delete();
          } catch (_) {}
        }
        await tmp.rename(latencyCachePath);
      }
    }).catchError((Object e, StackTrace _) {
      stderr.writeln('Routa latency cache save failed: $e');
    });
    return _latencySaveQueue;
  }

  AppUiState loadUiState() {
    try {
      final file = File(uiStatePath);
      if (!file.existsSync()) return const AppUiState();
      final raw = jsonDecode(file.readAsStringSync());
      if (raw is! Map) return const AppUiState();
      return AppUiState.fromJson(Map<String, dynamic>.from(raw));
    } catch (_) {
      return const AppUiState();
    }
  }

  Future<void> _uiSaveQueue = Future.value();

  Future<void> saveUiState(AppUiState state) {
    _uiSaveQueue = _uiSaveQueue.then((_) async {
      final tmp = File('$uiStatePath.tmp');
      await tmp.writeAsString(jsonEncode(state.toJson()), flush: true);
      try {
        await tmp.rename(uiStatePath);
      } catch (_) {
        // Windows rename over an existing file can fail; replace explicitly.
        final target = File(uiStatePath);
        if (await target.exists()) {
          try {
            await target.delete();
          } catch (_) {}
        }
        await tmp.rename(uiStatePath);
      }
    }).catchError((Object e, StackTrace _) {
      stderr.writeln('Routa ui state save failed: $e');
    });
    return _uiSaveQueue;
  }

  Future<void> _saveQueue = Future.value();

  Future<void> save(StoreData data) {
    // Serialize writes and swap through a backup so a crash between delete and
    // rename (Windows cannot rename over an existing file) never loses the store.
    _saveQueue = _saveQueue.then((_) async {
      final tmp = File('${storeFile.path}.tmp');
      final backup = File('${storeFile.path}.bak');
      // Store compact JSON to shrink disk writes and temporary allocations.
      await tmp.writeAsString(jsonEncode(data.toJson()), flush: true);
      if (await backup.exists()) {
        try {
          await backup.delete();
        } catch (_) {}
      }
      final hadOriginal = await storeFile.exists();
      if (hadOriginal) {
        try {
          await storeFile.rename(backup.path);
        } catch (_) {}
      }
      try {
        await tmp.rename(storeFile.path);
      } catch (_) {
        if (await backup.exists() && !await storeFile.exists()) {
          try {
            await backup.rename(storeFile.path);
          } catch (_) {}
        }
        rethrow;
      }
      if (await backup.exists()) {
        try {
          await backup.delete();
        } catch (_) {}
      }
    }).catchError((Object e, StackTrace _) {
      // Never lose the save queue after a disk error, but surface the failure.
      stderr.writeln('Routa store save failed: $e');
    });
    return _saveQueue;
  }
}
