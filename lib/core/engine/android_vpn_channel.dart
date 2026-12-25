import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';

class AndroidAppInfo {
  const AndroidAppInfo({
    required this.packageName,
    required this.label,
    required this.isSystem,
  });

  final String packageName;
  final String label;
  final bool isSystem;

  factory AndroidAppInfo.fromMap(Map<dynamic, dynamic> map) => AndroidAppInfo(
    packageName: (map['packageName'] ?? '').toString(),
    label: (map['label'] ?? map['packageName'] ?? '').toString(),
    isSystem: map['isSystem'] == true,
  );
}

/// Selected apps come first, then user apps before system apps, then label.
List<AndroidAppInfo> sortAppsSelectedFirst(
  List<AndroidAppInfo> apps,
  Set<String> selected,
) {
  final sorted = List<AndroidAppInfo>.of(apps);
  sorted.sort((a, b) {
    final aSelected = selected.contains(a.packageName);
    final bSelected = selected.contains(b.packageName);
    if (aSelected != bSelected) return aSelected ? -1 : 1;
    if (a.isSystem != b.isSystem) return a.isSystem ? 1 : -1;
    return a.label.toLowerCase().compareTo(b.label.toLowerCase());
  });
  return sorted;
}

class AndroidMemoryInfo {
  const AndroidMemoryInfo({this.total, this.ui, this.vpn});

  final int? total;
  final int? ui;
  final int? vpn;

  factory AndroidMemoryInfo.fromMap(Map<dynamic, dynamic> map) =>
      AndroidMemoryInfo(
        total: (map['total'] as num?)?.toInt(),
        ui: (map['ui'] as num?)?.toInt(),
        vpn: (map['vpn'] as num?)?.toInt(),
      );
}

class AndroidVpnPaths {
  const AndroidVpnPaths({required this.filesDir, required this.cacheDir});
  final String filesDir;
  final String cacheDir;
}

class AndroidVpnStatus {
  const AndroidVpnStatus({
    required this.status,
    this.error,
    this.coreVersion,
    this.connectedAtEpochMs,
    this.proxyMode,
    this.clashApiPort,
  });

  final String
  status; // disconnected | connecting | connected | disconnecting | error
  final String? error;
  final String? coreVersion;
  final int? connectedAtEpochMs;
  final String? proxyMode;
  final int? clashApiPort;

  factory AndroidVpnStatus.fromMap(Map<dynamic, dynamic> map) =>
      AndroidVpnStatus(
        status: (map['status'] ?? 'disconnected').toString(),
        error: map['error']?.toString(),
        coreVersion: map['coreVersion']?.toString(),
        connectedAtEpochMs: (map['connectedAt'] as num?)?.toInt(),
        proxyMode: map['proxyMode']?.toString(),
        clashApiPort: (map['clashApiPort'] as num?)?.toInt(),
      );
}

/// The native Clash API port to adopt from a status event.
///
/// Disconnected/error/disconnecting snapshots come from persisted options of
/// an older session, and a `connecting` snapshot can be persisted before the
/// native start has moved a taken port. Only a confirmed connected session
/// reports the port the running core actually owns.
int? activeNativeClashPort(AndroidVpnStatus status) {
  if (status.status != 'connected') {
    return null;
  }
  final port = status.clashApiPort;
  if (port == null || port < 1024 || port > 65535) return null;
  return port;
}

class AndroidAppVersion {
  const AndroidAppVersion({
    required this.versionName,
    required this.versionCode,
  });
  final String versionName;
  final int versionCode;
}

class AndroidUpdateVerification {
  const AndroidUpdateVerification({
    required this.ok,
    this.error,
    this.versionName,
    this.versionCode,
  });
  final bool ok;
  final String? error;
  final String? versionName;
  final int? versionCode;
}

class AndroidInstallResult {
  const AndroidInstallResult({required this.status, this.error});
  final String status; // started | needs_permission | error
  final String? error;
}

/// Typed bridge to Routa's native Android VpnService and libbox runtime.
class AndroidVpnChannel {
  static const MethodChannel _method = MethodChannel('app.routa/vpn');
  static const EventChannel _events = EventChannel('app.routa/vpn_events');
  static const EventChannel _deepLinks = EventChannel('app.routa/deep_links');
  static const EventChannel _actions = EventChannel('app.routa/vpn_actions');

  static bool get isSupported => Platform.isAndroid;

  static Stream<AndroidVpnStatus> statusEvents() {
    if (!isSupported) return const Stream.empty();
    return _events
        .receiveBroadcastStream()
        .where((e) => e is Map)
        .map((e) => AndroidVpnStatus.fromMap(e as Map<dynamic, dynamic>));
  }

  /// Native notification / tile actions such as `cycleMode`.
  static Stream<String> actionEvents() {
    if (!isSupported) return const Stream.empty();
    return _actions
        .receiveBroadcastStream()
        .where((e) => e is String)
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty);
  }

  /// Incoming `routa://` / `clash://` deep links (including the cold-start link).
  static Stream<String> deepLinkEvents() {
    if (!isSupported) return const Stream.empty();
    return _deepLinks
        .receiveBroadcastStream()
        .where((e) => e is String)
        .map((e) => e.toString().trim())
        .where((e) => e.isNotEmpty);
  }

  static Future<AndroidVpnPaths?> getPaths() async {
    if (!isSupported) return null;
    try {
      final res = await _method.invokeMethod<Map<dynamic, dynamic>>('getPaths');
      if (res == null) return null;
      final filesDir = (res['filesDir'] ?? '').toString();
      final cacheDir = (res['cacheDir'] ?? '').toString();
      if (filesDir.isEmpty) return null;
      return AndroidVpnPaths(filesDir: filesDir, cacheDir: cacheDir);
    } catch (_) {
      return null;
    }
  }

  static Future<bool> prepareVpn() async {
    if (!isSupported) return false;
    final res = await _method.invokeMethod<bool>('prepareVpn');
    return res ?? false;
  }

  static Future<void> startVpn({
    required String configJson,
    required String perAppMode,
    required List<String> perAppList,
    String? nodeName,
    String language = 'zh',
    String proxyMode = 'rule',
    bool notifyShowSpeed = true,
    bool notifyShowNode = true,
    int clashApiPort = 9090,
    String clashApiSecret = '',
  }) async {
    if (!isSupported) return;
    await _method.invokeMethod<void>('startVpn', {
      'configJson': configJson,
      'perAppMode': perAppMode,
      'perAppList': perAppList,
      'nodeName': nodeName ?? '',
      'language': language,
      'proxyMode': proxyMode,
      'notifyShowSpeed': notifyShowSpeed,
      'notifyShowNode': notifyShowNode,
      'clashApiPort': clashApiPort,
      'clashApiSecret': clashApiSecret,
    });
  }

  static Future<void> stopVpn() async {
    if (!isSupported) return;
    await _method.invokeMethod<void>('stopVpn');
  }

  static Future<void> reloadVpn({
    required String configJson,
    required String perAppMode,
    required List<String> perAppList,
    String? nodeName,
    String language = 'zh',
    String proxyMode = 'rule',
    bool notifyShowSpeed = true,
    bool notifyShowNode = true,
    int clashApiPort = 9090,
    String clashApiSecret = '',
  }) async {
    if (!isSupported) return;
    await _method.invokeMethod<void>('reloadVpn', {
      'configJson': configJson,
      'perAppMode': perAppMode,
      'perAppList': perAppList,
      'nodeName': nodeName ?? '',
      'language': language,
      'proxyMode': proxyMode,
      'notifyShowSpeed': notifyShowSpeed,
      'notifyShowNode': notifyShowNode,
      'clashApiPort': clashApiPort,
      'clashApiSecret': clashApiSecret,
    });
  }

  /// Updates only what the Android foreground notification displays (node
  /// name, language, proxy mode, notification toggles) without reloading the
  /// tunnel config.
  static Future<void> updateVpnDisplay({
    String? nodeName,
    required String language,
    required String proxyMode,
    required bool notifyShowSpeed,
    required bool notifyShowNode,
    required int clashApiPort,
    String clashApiSecret = '',
  }) async {
    if (!isSupported) return;
    try {
      await _method.invokeMethod<void>('updateVpnDisplay', {
        'nodeName': nodeName ?? '',
        'language': language,
        'proxyMode': proxyMode,
        'notifyShowSpeed': notifyShowSpeed,
        'notifyShowNode': notifyShowNode,
        'clashApiPort': clashApiPort,
        'clashApiSecret': clashApiSecret,
      });
    } catch (_) {}
  }

  static Future<void> updateNodeName(String nodeName) async {
    if (!isSupported) return;
    try {
      await _method.invokeMethod<void>('updateNodeName', {
        'nodeName': nodeName,
      });
    } catch (_) {}
  }

  /// When enabled, the Android UI process is released shortly after the app
  /// goes to the background while VPN is connected; the `:vpn` process and
  /// tunnel keep running.
  static Future<bool> areNotificationsEnabled() async {
    if (!isSupported) return true;
    try {
      return await _method.invokeMethod<bool>('areNotificationsEnabled') ??
          true;
    } catch (_) {
      return true;
    }
  }

  static Future<bool> openNotificationSettings() async {
    if (!isSupported) return false;
    try {
      return await _method.invokeMethod<bool>('openNotificationSettings') ??
          false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> setBackgroundRelease(bool enabled) async {
    if (!isSupported) return;
    try {
      await _method.invokeMethod<void>('setBackgroundRelease', {
        'enabled': enabled,
      });
    } catch (_) {}
  }

  static Future<String?> pickTextFile() async {
    if (!isSupported) return null;
    return _method.invokeMethod<String>('pickTextFile');
  }

  static Future<String?> saveTextFile({
    required String suggestedName,
    required String content,
  }) async {
    if (!isSupported) return null;
    return _method.invokeMethod<String>('saveTextFile', {
      'suggestedName': suggestedName,
      'content': content,
    });
  }

  static Future<AndroidVpnStatus> getStatus() async {
    if (!isSupported) return const AndroidVpnStatus(status: 'disconnected');
    try {
      final res = await _method.invokeMethod<Map<dynamic, dynamic>>(
        'getStatus',
      );
      if (res == null) return const AndroidVpnStatus(status: 'disconnected');
      return AndroidVpnStatus.fromMap(res);
    } catch (_) {
      return const AndroidVpnStatus(status: 'disconnected');
    }
  }

  static Future<(bool, String)> checkConfig(String configJson) async {
    if (!isSupported) return (false, 'Not running on Android');
    try {
      final res = await _method.invokeMethod<Map<dynamic, dynamic>>(
        'checkConfig',
        {'configJson': configJson},
      );
      final ok = res?['ok'] == true;
      final output = (res?['output'] ?? '').toString();
      return (ok, output);
    } catch (e) {
      return (false, e.toString());
    }
  }

  static Future<AndroidMemoryInfo?> getMemoryBreakdown() async {
    if (!isSupported) return null;
    try {
      final res = await _method.invokeMethod<Map<dynamic, dynamic>>(
        'getMemoryBreakdown',
      );
      if (res == null) return null;
      return AndroidMemoryInfo.fromMap(res);
    } catch (_) {
      return null;
    }
  }

  static Future<int?> getTotalAppMemoryBytes() async {
    if (!isSupported) return null;
    try {
      final value = await _method.invokeMethod<num>('getMemoryInfo');
      return value?.toInt();
    } catch (_) {
      return null;
    }
  }

  static Future<int?> getSdkInt() async {
    if (!isSupported) return null;
    try {
      return await _method.invokeMethod<int>('getSdkInt');
    } catch (_) {
      return null;
    }
  }

  static Future<AndroidAppVersion?> getAppVersion() async {
    if (!isSupported) return null;
    try {
      final res = await _method.invokeMethod<Map<dynamic, dynamic>>(
        'getAppVersion',
      );
      if (res == null) return null;
      final name = (res['versionName'] ?? '1.0.0').toString();
      final code = (res['versionCode'] as num?)?.toInt() ?? 1;
      return AndroidAppVersion(versionName: name, versionCode: code);
    } catch (_) {
      return null;
    }
  }

  static Future<AndroidUpdateVerification> verifyUpdateApk({
    required String path,
    String? sha256,
  }) async {
    if (!isSupported) {
      return const AndroidUpdateVerification(ok: false, error: 'unsupported');
    }
    try {
      final res = await _method.invokeMethod<Map<dynamic, dynamic>>(
        'verifyUpdateApk',
        {
          'path': path,
          if (sha256 != null && sha256.trim().isNotEmpty)
            'sha256': sha256.trim(),
        },
      );
      if (res == null) {
        return const AndroidUpdateVerification(
          ok: false,
          error: 'verify_error',
        );
      }
      return AndroidUpdateVerification(
        ok: res['ok'] == true,
        error: res['error']?.toString(),
        versionName: res['versionName']?.toString(),
        versionCode: (res['versionCode'] as num?)?.toInt(),
      );
    } catch (e) {
      return AndroidUpdateVerification(ok: false, error: e.toString());
    }
  }

  static Future<AndroidInstallResult> installApk(String path) async {
    if (!isSupported) {
      return const AndroidInstallResult(status: 'error', error: 'unsupported');
    }
    try {
      final res = await _method.invokeMethod<Map<dynamic, dynamic>>(
        'installApk',
        {'path': path},
      );
      if (res == null) {
        return const AndroidInstallResult(
          status: 'error',
          error: 'install_failed',
        );
      }
      return AndroidInstallResult(
        status: (res['status'] ?? 'error').toString(),
        error: res['error']?.toString(),
      );
    } catch (e) {
      return AndroidInstallResult(status: 'error', error: e.toString());
    }
  }

  static Future<bool> openVpnSettings() async {
    if (!isSupported) return false;
    try {
      final res = await _method.invokeMethod<bool>('openVpnSettings');
      return res == true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> openExternalUrl(String url) async {
    if (!isSupported) return false;
    try {
      final res = await _method.invokeMethod<bool>('openExternalUrl', {
        'url': url,
      });
      return res == true;
    } catch (_) {
      return false;
    }
  }

  static Future<Uint8List?> getAppIcon(String packageName) async {
    if (!isSupported) return null;
    try {
      return await _method.invokeMethod<Uint8List>('getAppIcon', {
        'packageName': packageName,
      });
    } catch (_) {
      return null;
    }
  }

  /// Returns the Android 12+ system accent ARGB color, if available.
  static Future<int?> getSystemAccentColor() async {
    if (!isSupported) return null;
    try {
      final value = await _method.invokeMethod<int>('getSystemAccentColor');
      if (value == null) return null;
      // MethodChannel may sign-extend 32-bit ARGB values to negative ints.
      return value & 0xFFFFFFFF;
    } catch (_) {
      return null;
    }
  }

  static Future<List<AndroidAppInfo>> getInstalledApps() async {
    if (!isSupported) return const [];
    try {
      final list = await _method.invokeMethod<List<dynamic>>(
        'getInstalledApps',
      );
      if (list == null) return const [];
      return list
          .whereType<Map<dynamic, dynamic>>()
          .map(AndroidAppInfo.fromMap)
          .toList();
    } catch (_) {
      return const [];
    }
  }
}
