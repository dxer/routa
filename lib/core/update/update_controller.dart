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
      return L10n.resolve(isZh).no_update_feed_url_configured_4150c2;
    case 'invalid_url':
      return L10n.resolve(isZh).invalid_update_feed_url_2ee9f2;
    case 'timeout':
      return L10n.resolve(isZh).update_check_timed_out_695fde;
    case 'network_error':
    case 'download_failed':
      return L10n.resolve(isZh).network_error_arg0_2fa645(l10nArg(raw));
    case 'invalid_manifest':
      return L10n.resolve(isZh).update_feed_response_is_invalid_4aaedf;
    case 'missing_version':
      return L10n.resolve(isZh).update_feed_has_no_version_5844a4;
    case 'manifest_too_large':
      return L10n.resolve(isZh).update_feed_response_too_large_d75862;
    case 'sha256_mismatch':
      return L10n.resolve(isZh).apk_checksum_mismatch_e6fbb4;
    case 'package_mismatch':
      return L10n.resolve(isZh).apk_package_name_does_not_match_c20ba6;
    case 'signature_mismatch':
      return L10n.resolve(isZh).apk_signature_does_not_match_this_ap_fc7ea8;
    case 'invalid_apk':
      return L10n.resolve(isZh).invalid_or_corrupted_apk_2decd1;
    case 'file_missing':
      return L10n.resolve(isZh).apk_file_is_missing_4d1c8c;
    case 'storage_unavailable':
      return L10n.resolve(isZh).app_storage_is_unavailable_3f4f15;
    case 'file_too_large':
      return L10n.resolve(isZh).apk_exceeds_size_limit_962d2c;
    case 'verify_error':
      return L10n.resolve(isZh).failed_to_verify_apk_463c26;
    case 'install_failed':
      return L10n.resolve(isZh).could_not_launch_the_system_installe_68cd72;
    case 'unsupported':
      return L10n.resolve(isZh).in_app_install_is_not_supported_on_t_f03d3a;
    case 'cancelled':
      return L10n.resolve(isZh).download_cancelled_54dcd4;
    default:
      if (code.startsWith('http_')) {
        final status = code.substring(5);
        return L10n.resolve(isZh).update_feed_returned_http_arg0_33f555(l10nArg(status));
      }
      return raw;
  }
}
