import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../engine/android_vpn_channel.dart';
import '../engine/windows_native.dart';
import '../utils/proxy_http.dart';

class AppVersion {
  const AppVersion({required this.name, required this.code});
  final String name;
  final int code;

  @override
  String toString() => '$name ($code)';
}

class UpdateInfo {
  const UpdateInfo({
    required this.version,
    this.versionCode,
    this.notes = '',
    this.assetUrl,
    this.assetName,
    this.sizeBytes,
    this.sha256,
    this.pageUrl,
  });

  final String version;
  final int? versionCode;
  final String notes;
  final String? assetUrl;
  final String? assetName;
  final int? sizeBytes;
  final String? sha256;
  final String? pageUrl;
}

class UpdateException implements Exception {
  UpdateException(this.code, [this.detail]);
  final String code;
  final String? detail;

  @override
  String toString() =>
      detail == null || detail!.isEmpty ? code : '$code: $detail';
}

/// Checks an update feed, downloads the Android APK and dispatches installs.
///
/// Supported feeds:
/// - GitHub Releases API (`/repos/<owner>/<repo>/releases/latest`) or release JSON
/// - Simple manifest JSON: `{version, versionCode?, notes?, apkUrl?, sha256?, pageUrl?}`
class UpdateService {
  static const AppVersion fallbackVersion = AppVersion(name: '1.0.0', code: 1);
  static const int maxManifestBytes = 1024 * 1024;
  static const int maxApkBytes = 300 * 1024 * 1024;

  static Future<AppVersion> currentVersion() async {
    if (Platform.isAndroid) {
      final v = await AndroidVpnChannel.getAppVersion();
      if (v != null) {
        return AppVersion(name: v.versionName, code: v.versionCode);
      }
    }
    if (Platform.isWindows) {
      final v = WindowsNative.readExeVersion();
      if (v != null) {
        return AppVersion(name: v.name, code: v.code);
      }
    }
    return fallbackVersion;
  }

  static Future<UpdateInfo> fetchLatest(
    String feedUrl, {
    String? currentVersionName,
  }) async {
    final uri = Uri.tryParse(feedUrl.trim());
    if (uri == null ||
        !(uri.scheme == 'http' || uri.scheme == 'https') ||
        uri.host.isEmpty) {
      throw UpdateException('invalid_url');
    }
    final client = ProxyHttp.createClient();
    try {
      final req = http.Request('GET', uri)
        ..followRedirects = true
        ..headers.addAll({
          'User-Agent': 'routa/${currentVersionName ?? fallbackVersion.name}',
          'Accept': 'application/vnd.github+json, application/json',
        });
      final resp = await client.send(req).timeout(const Duration(seconds: 15));
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        await resp.stream.drain<void>();
        throw UpdateException('http_${resp.statusCode}');
      }
      final builder = BytesBuilder(copy: false);
      await for (final chunk in resp.stream.timeout(
        const Duration(seconds: 15),
      )) {
        if (builder.length + chunk.length > maxManifestBytes) {
          throw UpdateException('manifest_too_large');
        }
        builder.add(chunk);
      }
      final decoded = jsonDecode(utf8.decode(builder.takeBytes()));
      if (decoded is! Map) throw UpdateException('invalid_manifest');
      return parseManifest(Map<String, dynamic>.from(decoded));
    } on UpdateException {
      rethrow;
    } on TimeoutException {
      throw UpdateException('timeout');
    } on SocketException catch (e) {
      if (e.osError != null || e.message.isNotEmpty) {
        throw UpdateException('network_error', e.message);
      }
      throw UpdateException('network_error');
    } on FormatException catch (e) {
      throw UpdateException('invalid_manifest', e.message);
    } catch (e) {
      throw UpdateException('network_error', e.toString());
    } finally {
      client.close();
    }
  }

  static UpdateInfo parseManifest(Map<String, dynamic> json) {
    final rawVersion =
        (json['tag_name'] ?? json['version'] ?? json['tag'] ?? '').toString();
    final version = normalizeVersion(rawVersion);
    if (version.isEmpty) throw UpdateException('missing_version');

    int? versionCode;
    final rawCode = json['versionCode'] ?? json['version_code'];
    if (rawCode is num) {
      versionCode = rawCode.toInt();
    } else if (rawCode is String) {
      versionCode = int.tryParse(rawCode.trim());
    }

    final notes = (json['body'] ?? json['notes'] ?? json['changelog'] ?? '')
        .toString();

    String? assetUrl;
    String? assetName;
    int? sizeBytes;
    String? sha256;

    final assets = json['assets'];
    if (assets is List) {
      Map<String, dynamic>? chosen;
      bool isArm64(Map<String, dynamic> asset) {
        final name = (asset['name'] ?? '').toString().toLowerCase();
        return name.contains('arm64') || name.contains('aarch64');
      }

      for (final raw in assets) {
        if (raw is! Map) continue;
        final asset = Map<String, dynamic>.from(raw);
        final name = (asset['name'] ?? '').toString().toLowerCase();
        if (!name.endsWith('.apk')) continue;
        if (chosen == null || (isArm64(asset) && !isArm64(chosen))) {
          chosen = asset;
        }
        if (isArm64(chosen)) {
          break;
        }
      }
      if (chosen != null) {
        final url =
            (chosen['browser_download_url'] ??
                    chosen['downloadUrl'] ??
                    chosen['download_url'])
                ?.toString();
        if (url != null && url.trim().isNotEmpty) assetUrl = url.trim();
        assetName = chosen['name']?.toString();
        final size = chosen['size'];
        if (size is num) sizeBytes = size.toInt();
        final digest = (chosen['digest'] ?? '').toString().trim().toLowerCase();
        if (digest.startsWith('sha256:')) {
          sha256 = digest.substring(7).trim();
        }
      }
    }

    assetUrl ??=
        (json['apkUrl'] ??
                json['apk_url'] ??
                json['downloadUrl'] ??
                json['download_url'])
            ?.toString()
            .trim();
    if (assetUrl != null && assetUrl.isEmpty) assetUrl = null;

    final rawSha = (json['sha256'] ?? json['checksum'] ?? '')
        .toString()
        .trim()
        .toLowerCase();
    if (sha256 == null || sha256.isEmpty) {
      if (rawSha.isNotEmpty) {
        sha256 = rawSha.startsWith('sha256:')
            ? rawSha.substring(7).trim()
            : rawSha;
      }
    }
    if (sha256 != null && !RegExp(r'^[0-9a-f]{64}$').hasMatch(sha256)) {
      sha256 = null;
    }

    final pageUrl =
        (json['html_url'] ??
                json['pageUrl'] ??
                json['page_url'] ??
                json['release_url'])
            ?.toString()
            .trim();
    final versionName = (json['name'] ?? json['title'] ?? '').toString().trim();

    return UpdateInfo(
      version: version,
      versionCode: versionCode,
      notes: notes.trim(),
      assetUrl: assetUrl,
      assetName: assetName ?? (versionName.isEmpty ? null : versionName),
      sizeBytes: sizeBytes,
      sha256: sha256,
      pageUrl: pageUrl == null || pageUrl.isEmpty ? null : pageUrl,
    );
  }

  static String normalizeVersion(String raw) {
    var v = raw.trim();
    if (v.toLowerCase().startsWith('v')) v = v.substring(1);
    return v.trim();
  }

  static int compareVersions(String a, String b) {
    int compareCore(String left, String right) {
      final la = left.split('+').first;
      final ra = right.split('+').first;
      final lPre = la.contains('-') ? la.substring(la.indexOf('-') + 1) : '';
      final rPre = ra.contains('-') ? ra.substring(ra.indexOf('-') + 1) : '';
      final lParts = la.split('-').first.split('.');
      final rParts = ra.split('-').first.split('.');
      final len = lParts.length > rParts.length ? lParts.length : rParts.length;
      for (var i = 0; i < len; i++) {
        final lp = i < lParts.length ? (int.tryParse(lParts[i]) ?? 0) : 0;
        final rp = i < rParts.length ? (int.tryParse(rParts[i]) ?? 0) : 0;
        if (lp != rp) return lp.compareTo(rp);
      }
      if (lPre.isEmpty && rPre.isNotEmpty) return 1;
      if (lPre.isNotEmpty && rPre.isEmpty) return -1;
      return lPre.compareTo(rPre);
    }

    return compareCore(normalizeVersion(a), normalizeVersion(b));
  }

  static bool isNewer(UpdateInfo info, AppVersion current) {
    final remoteCode = info.versionCode;
    if (remoteCode != null && remoteCode > 0) {
      if (remoteCode != current.code) return remoteCode > current.code;
    }
    return compareVersions(info.version, current.name) > 0;
  }

  /// Streams an APK to [dest]. Reports progress (bytes) at most ~10 times/sec.
  static Future<void> downloadApk({
    required String url,
    required File dest,
    required void Function(int received, int? total) onProgress,
    bool Function()? isCancelled,
  }) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null ||
        !(uri.scheme == 'http' || uri.scheme == 'https') ||
        uri.host.isEmpty) {
      throw UpdateException('invalid_url');
    }
    await dest.parent.create(recursive: true);
    final tmp = File('${dest.path}.part');
    if (await tmp.exists()) await tmp.delete();

    final client = ProxyHttp.createClient();
    IOSink? sink;
    try {
      final req = http.Request('GET', uri)
        ..followRedirects = true
        ..headers.addAll({
          'User-Agent': 'routa/${fallbackVersion.name}',
          'Accept': '*/*',
        });
      final resp = await client.send(req).timeout(const Duration(seconds: 20));
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        await resp.stream.drain<void>();
        throw UpdateException('http_${resp.statusCode}');
      }
      final total = resp.contentLength;
      if (total != null && total > maxApkBytes) {
        await resp.stream.drain<void>();
        throw UpdateException('file_too_large');
      }
      sink = tmp.openWrite();
      var received = 0;
      var lastReport = 0;
      await for (final chunk in resp.stream) {
        if (isCancelled?.call() == true) throw UpdateException('cancelled');
        received += chunk.length;
        if (received > maxApkBytes) throw UpdateException('file_too_large');
        sink.add(chunk);
        final now = DateTime.now().millisecondsSinceEpoch;
        if (now - lastReport >= 100) {
          lastReport = now;
          onProgress(received, total);
        }
      }
      await sink.flush();
      await sink.close();
      sink = null;
      onProgress(received, total ?? received);
      if (await dest.exists()) await dest.delete();
      await tmp.rename(dest.path);
    } on UpdateException {
      try {
        await sink?.close();
      } catch (_) {}
      try {
        if (await tmp.exists()) await tmp.delete();
      } catch (_) {}
      rethrow;
    } on TimeoutException {
      try {
        await sink?.close();
      } catch (_) {}
      try {
        if (await tmp.exists()) await tmp.delete();
      } catch (_) {}
      throw UpdateException('timeout');
    } catch (e) {
      try {
        await sink?.close();
      } catch (_) {}
      try {
        if (await tmp.exists()) await tmp.delete();
      } catch (_) {}
      throw UpdateException('download_failed', e.toString());
    } finally {
      client.close();
    }
  }

  /// Opens a release page in the platform browser.
  static Future<bool> openExternalUrl(String url) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null ||
        !(uri.scheme == 'http' || uri.scheme == 'https') ||
        uri.host.isEmpty) {
      return false;
    }
    if (Platform.isAndroid) {
      return AndroidVpnChannel.openExternalUrl(uri.toString());
    }
    if (Platform.isWindows) {
      return WindowsNative.openUrl(uri.toString());
    }
    return false;
  }
}
