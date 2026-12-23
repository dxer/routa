import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/state/app_controller.dart';
import '../engine/android_vpn_channel.dart';
import 'update_service.dart';

import '../l10n.dart';
class UpdateState {
  const UpdateState({
    this.currentVersion,
    this.checking = false,
    this.manualCheck = false,
    this.hasChecked = false,
    this.available,
    this.checkError,
    this.promptVersion,
    this.downloading = false,
    this.verifying = false,
    this.received = 0,
    this.total,
    this.downloadedPath,
    this.downloadError,
    this.installStatus,
    this.installError,
  });

  final AppVersion? currentVersion;

  final bool checking;
  final bool manualCheck;
  final bool hasChecked;
  final UpdateInfo? available;
  final String? checkError;

  /// Set only by silent auto checks so the shell can prompt once.
  final String? promptVersion;

  final bool downloading;
  final bool verifying;
  final int received;
  final int? total;
  final String? downloadedPath;
  final String? downloadError;

  /// started | needs_permission | error
  final String? installStatus;
  final String? installError;

  UpdateState copyWith({
    AppVersion? currentVersion,
    bool? checking,
    bool? manualCheck,
    bool? hasChecked,
    UpdateInfo? available,
    String? checkError,
    String? promptVersion,
    bool? downloading,
    bool? verifying,
    int? received,
    int? total,
    String? downloadedPath,
    String? downloadError,
    String? installStatus,
    String? installError,
    bool clearAvailable = false,
    bool clearCheckError = false,
    bool clearPrompt = false,
    bool clearDownloadedPath = false,
    bool clearDownloadError = false,
    bool clearInstallStatus = false,
    bool clearInstallError = false,
  }) {
    return UpdateState(
      currentVersion: currentVersion ?? this.currentVersion,
      checking: checking ?? this.checking,
      manualCheck: manualCheck ?? this.manualCheck,
      hasChecked: hasChecked ?? this.hasChecked,
      available: clearAvailable ? null : (available ?? this.available),
      checkError: clearCheckError ? null : (checkError ?? this.checkError),
      promptVersion: clearPrompt ? null : (promptVersion ?? this.promptVersion),
      downloading: downloading ?? this.downloading,
      verifying: verifying ?? this.verifying,
      received: received ?? this.received,
      total: total ?? this.total,
      downloadedPath: clearDownloadedPath
          ? null
          : (downloadedPath ?? this.downloadedPath),
      downloadError: clearDownloadError
          ? null
          : (downloadError ?? this.downloadError),
      installStatus: clearInstallStatus
          ? null
          : (installStatus ?? this.installStatus),
      installError: clearInstallError
          ? null
          : (installError ?? this.installError),
    );
  }
}

final updateControllerProvider =
    NotifierProvider<UpdateController, UpdateState>(UpdateController.new);

class UpdateController extends Notifier<UpdateState> {
  static const int autoCheckIntervalMs = 24 * 60 * 60 * 1000;
  bool _cancelDownload = false;

  @override
  UpdateState build() => const UpdateState();

  Future<void> initialize() async {
    await loadCurrentVersion();
    await maybeAutoCheck();
  }

  Future<void> loadCurrentVersion() async {
    if (state.currentVersion != null) return;
    final version = await UpdateService.currentVersion();
    state = state.copyWith(currentVersion: version);
  }

  Future<void> maybeAutoCheck() async {
    if (state.checking || state.downloading || state.verifying) return;
    final settings = ref.read(appControllerProvider).settings;
    if (!settings.autoCheckUpdate) return;
    if (settings.updateFeedUrl.trim().isEmpty) return;
    final now = DateTime.now().millisecondsSinceEpoch;
    if (settings.lastUpdateCheckEpochMs > 0 &&
        now - settings.lastUpdateCheckEpochMs < autoCheckIntervalMs) {
      return;
    }
    await _runCheck(manual: false);
  }

  Future<void> checkManually() async {
    if (state.checking || state.downloading || state.verifying) return;
    await _runCheck(manual: true);
  }

  Future<void> _runCheck({required bool manual}) async {
    final settings = ref.read(appControllerProvider).settings;
    final url = settings.updateFeedUrl.trim();
    if (url.isEmpty) {
      state = state.copyWith(
        hasChecked: true,
        manualCheck: manual,
        checkError: manual ? 'feed_not_configured' : null,
        clearCheckError: !manual,
      );
      return;
    }
    await loadCurrentVersion();
    final current = state.currentVersion ?? UpdateService.fallbackVersion;
    state = state.copyWith(
      checking: true,
      manualCheck: manual,
      currentVersion: current,
      clearCheckError: true,
      clearPrompt: manual,
      clearDownloadedPath: true,
      clearDownloadError: true,
      clearInstallStatus: true,
      clearInstallError: true,
      received: 0,
      total: null,
    );
    try {
      final latest = await UpdateService.fetchLatest(
        url,
        currentVersionName: current.name,
      );
      if (!UpdateService.isNewer(latest, current)) {
        state = state.copyWith(
          checking: false,
          manualCheck: false,
          hasChecked: true,
          clearAvailable: true,
          clearCheckError: true,
          clearPrompt: true,
        );
        return;
      }
      final settingsNow = ref.read(appControllerProvider).settings;
      final dismissed =
          settingsNow.dismissedUpdateVersion.trim() == latest.version;
      if (!manual && dismissed) {
        state = state.copyWith(
          checking: false,
          manualCheck: false,
          hasChecked: true,
          clearAvailable: true,
          clearCheckError: true,
          clearPrompt: true,
        );
        return;
      }
      state = state.copyWith(
        checking: false,
        manualCheck: false,
        hasChecked: true,
        available: latest,
        clearCheckError: true,
        clearPrompt: manual,
        promptVersion: manual ? null : latest.version,
      );
    } on UpdateException catch (e) {
      if (manual) {
        state = state.copyWith(
          checking: false,
          manualCheck: false,
          hasChecked: true,
          checkError: e.toString(),
        );
      } else {
        state = state.copyWith(
          checking: false,
          manualCheck: false,
          hasChecked: true,
          clearCheckError: true,
          clearPrompt: true,
        );
      }
    } catch (e) {
      if (manual) {
        state = state.copyWith(
          checking: false,
          manualCheck: false,
          hasChecked: true,
          checkError: e.toString(),
        );
      } else {
        state = state.copyWith(
          checking: false,
          manualCheck: false,
          hasChecked: true,
          clearCheckError: true,
          clearPrompt: true,
        );
      }
    } finally {
      final nowSettings = ref.read(appControllerProvider).settings;
      ref
          .read(appControllerProvider.notifier)
          .updateSettings(
            nowSettings.copyWith(
              lastUpdateCheckEpochMs: DateTime.now().millisecondsSinceEpoch,
            ),
          );
    }
  }

  /// Clears the one-shot prompt flag after the shell has shown the dialog.
  void consumePrompt() {
    if (state.promptVersion == null) return;
    state = state.copyWith(clearPrompt: true);
  }

  /// Suppresses automatic prompting for the currently offered version.
  void dismissUpdate() {
    final version = state.available?.version;
    if (version == null || version.isEmpty) return;
    _cancelDownload = true;
    final settings = ref.read(appControllerProvider).settings;
    ref
        .read(appControllerProvider.notifier)
        .updateSettings(settings.copyWith(dismissedUpdateVersion: version));
    state = state.copyWith(
      checking: false,
      downloading: false,
      verifying: false,
      received: 0,
      total: null,
      clearAvailable: true,
      clearPrompt: true,
      clearDownloadedPath: true,
      clearDownloadError: true,
      clearInstallStatus: true,
      clearInstallError: true,
    );
  }

  Future<void> downloadAndInstall() async {
    final info = state.available;
    if (info == null || state.downloading || state.verifying) return;
    final url = info.assetUrl?.trim() ?? '';
    if (url.isEmpty || !Platform.isAndroid) {
      await openPage();
      return;
    }
    final paths = await AndroidVpnChannel.getPaths();
    if (paths == null) {
      state = state.copyWith(downloadError: 'storage_unavailable');
      return;
    }
    final safeVersion = info.version.replaceAll(
      RegExp(r'[^A-Za-z0-9._-]'),
      '_',
    );
    final dest = File('${paths.filesDir}/routa/updates/routa-$safeVersion.apk');
    _cancelDownload = false;
    state = state.copyWith(
      downloading: true,
      verifying: false,
      received: 0,
      total: info.sizeBytes,
      clearDownloadedPath: true,
      clearDownloadError: true,
      clearInstallStatus: true,
      clearInstallError: true,
    );
    try {
      await UpdateService.downloadApk(
        url: url,
        dest: dest,
        onProgress: (received, total) {
          if (!state.downloading) return;
          state = state.copyWith(
            received: received,
            total: total ?? state.total,
          );
        },
        isCancelled: () => _cancelDownload,
      );
      state = state.copyWith(
        downloading: false,
        downloadedPath: dest.path,
        received: state.total ?? state.received,
      );
      await _verifyAndInstall(dest.path, info.sha256);
    } on UpdateException catch (e) {
      if (e.code == 'cancelled') {
        state = state.copyWith(
          downloading: false,
          received: 0,
          total: null,
          clearDownloadedPath: true,
          clearDownloadError: true,
        );
      } else {
        state = state.copyWith(
          downloading: false,
          downloadError: e.toString(),
          clearDownloadedPath: true,
        );
      }
    } catch (e) {
      state = state.copyWith(
        downloading: false,
        downloadError: e.toString(),
        clearDownloadedPath: true,
      );
    }
  }

  Future<void> _verifyAndInstall(String path, String? sha256) async {
    state = state.copyWith(
      verifying: true,
      clearDownloadError: true,
      clearInstallStatus: true,
      clearInstallError: true,
    );
    try {
      final res = await AndroidVpnChannel.verifyUpdateApk(
        path: path,
        sha256: sha256,
      );
      if (!res.ok) {
        try {
          final file = File(path);
          if (await file.exists()) await file.delete();
        } catch (_) {}
        state = state.copyWith(
          verifying: false,
          downloadError: res.error ?? 'verify_error',
          clearDownloadedPath: true,
        );
        return;
      }
      state = state.copyWith(verifying: false);
      await installDownloaded();
    } catch (e) {
      state = state.copyWith(verifying: false, downloadError: e.toString());
    }
  }

  Future<void> installDownloaded() async {
    final path = state.downloadedPath;
    if (path == null) return;
    try {
      final res = await AndroidVpnChannel.installApk(path);
      if (res.status == 'started') {
        state = state.copyWith(
          installStatus: 'started',
          clearInstallError: true,
        );
      } else if (res.status == 'needs_permission') {
        state = state.copyWith(
          installStatus: 'needs_permission',
          clearInstallError: true,
        );
      } else {
        state = state.copyWith(
          installStatus: 'error',
          installError: res.error ?? 'install_failed',
        );
      }
    } catch (e) {
      state = state.copyWith(
        installStatus: 'error',
        installError: e.toString(),
      );
    }
  }

  void cancelDownload() {
    if (state.downloading) _cancelDownload = true;
  }

  Future<bool> openPage() async {
    final info = state.available;
    final url = info?.pageUrl ?? info?.assetUrl;
    if (url == null || url.trim().isEmpty) return false;
    return UpdateService.openExternalUrl(url);
  }
}

String localizeUpdateError(String raw, bool isZh) {
  final code = raw.split(':').first.trim();
  switch (code) {
    case 'feed_not_configured':
      return trForBool(isZh, '尚未配置更新源地址', 'No update feed URL configured');
    case 'invalid_url':
      return trForBool(isZh, '更新源地址无效', 'Invalid update feed URL');
    case 'timeout':
      return trForBool(isZh, '检查更新超时', 'Update check timed out');
    case 'network_error':
    case 'download_failed':
      return trForBoolArgs(isZh, '网络错误：{0}', 'Network error: {0}', [raw]);
    case 'invalid_manifest':
      return trForBool(isZh, '更新源返回的内容无法解析', 'Update feed response is invalid');
    case 'missing_version':
      return trForBool(isZh, '更新源缺少版本信息', 'Update feed has no version');
    case 'manifest_too_large':
      return trForBool(isZh, '更新源响应过大', 'Update feed response too large');
    case 'sha256_mismatch':
      return trForBool(isZh, '安装包校验失败（SHA-256 不一致）', 'APK checksum mismatch');
    case 'package_mismatch':
      return trForBool(isZh, '安装包包名不一致，无法安装', 'APK package name does not match');
    case 'signature_mismatch':
      return trForBool(isZh, '安装包签名不一致，无法覆盖安装', 'APK signature does not match this app');
    case 'invalid_apk':
      return trForBool(isZh, '安装包无效或已损坏', 'Invalid or corrupted APK');
    case 'file_missing':
      return trForBool(isZh, '安装包文件不存在', 'APK file is missing');
    case 'storage_unavailable':
      return trForBool(isZh, '无法访问应用存储目录', 'App storage is unavailable');
    case 'file_too_large':
      return trForBool(isZh, '安装包体积超过上限', 'APK exceeds size limit');
    case 'verify_error':
      return trForBool(isZh, '校验安装包时出错', 'Failed to verify APK');
    case 'install_failed':
      return trForBool(isZh, '无法调起系统安装器', 'Could not launch the system installer');
    case 'unsupported':
      return trForBool(isZh, '当前平台不支持应用内安装', 'In-app install is not supported on this platform');
    case 'cancelled':
      return trForBool(isZh, '已取消下载', 'Download cancelled');
    default:
      if (code.startsWith('http_')) {
        final status = code.substring(5);
        return trForBoolArgs(isZh, '更新源返回 HTTP {0}', 'Update feed returned HTTP {0}', [status]);
      }
      return raw;
  }
}
