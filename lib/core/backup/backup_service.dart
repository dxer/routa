import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../l10n.dart';
import '../utils/proxy_http.dart';
class BackupException implements Exception {
  BackupException(this.code, [this.detail]);
  final String code;
  final String? detail;

  @override
  String toString() =>
      detail == null || detail!.isEmpty ? code : '$code: $detail';
}

class BackupSummary {
  const BackupSummary({
    this.exportedAt,
    required this.subscriptionCount,
    required this.nodeCount,
    required this.ruleCount,
    required this.ruleSetCount,
  });

  final DateTime? exportedAt;
  final int subscriptionCount;
  final int nodeCount;
  final int ruleCount;
  final int ruleSetCount;
}

class BackupSnapshot {
  const BackupSnapshot({
    required this.file,
    required this.modifiedAt,
    required this.sizeBytes,
  });

  final File file;
  final DateTime modifiedAt;
  final int sizeBytes;
}

class WebDavConfig {
  const WebDavConfig({
    required this.url,
    this.username = '',
    this.password = '',
  });

  final String url;
  final String username;
  final String password;

  bool get isConfigured => url.trim().isNotEmpty;
}

class WebDavClient {
  WebDavClient(this.config);

  final WebDavConfig config;

  static const Duration timeout = Duration(seconds: 20);
  static const int maxDownloadBytes = 5 * 1024 * 1024;

  Uri _uri() {
    final raw = config.url.trim();
    final uri = Uri.tryParse(raw);
    if (uri == null ||
        !(uri.scheme == 'http' || uri.scheme == 'https') ||
        uri.host.isEmpty) {
      throw BackupException('invalid_url');
    }
    return uri;
  }

  Map<String, String> get _headers {
    final headers = <String, String>{'Accept': '*/*'};
    if (config.username.isNotEmpty || config.password.isNotEmpty) {
      final token = base64Encode(
        utf8.encode('${config.username}:${config.password}'),
      );
      headers['Authorization'] = 'Basic $token';
    }
    return headers;
  }

  /// Verifies server reachability and credentials without modifying anything.
  Future<void> testConnection() async {
    final uri = _uri();
    final client = ProxyHttp.createClient();
    try {
      final req = http.Request('PROPFIND', uri)
        ..followRedirects = true
        ..headers.addAll({
          ..._headers,
          'Depth': '0',
          'Content-Type': 'application/xml; charset=utf-8',
        })
        ..body =
            '<?xml version="1.0" encoding="utf-8"?>'
            '<d:propfind xmlns:d="DAV:"><d:prop><d:getlastmodified/></d:prop></d:propfind>';
      final resp = await client.send(req).timeout(timeout);
      await resp.stream.drain<void>();
      final code = resp.statusCode;
      if (code == 401 || code == 403) {
        throw BackupException('auth_failed');
      }
      if (code == 405 || code == 501) {
        final head = await client.head(uri).timeout(timeout);
        if (head.statusCode == 401 || head.statusCode == 403) {
          throw BackupException('auth_failed');
        }
        if (head.statusCode >= 500) {
          throw BackupException('http_${head.statusCode}');
        }
        return;
      }
      if (code >= 200 && code < 300) {
        return;
      }
      if (code == 404) {
        return;
      }
      throw BackupException('http_$code');
    } on BackupException {
      rethrow;
    } on TimeoutException {
      throw BackupException('timeout');
    } catch (e) {
      throw BackupException('network', e.toString());
    } finally {
      client.close();
    }
  }

  /// Returns the remote backup JSON, or null when the file does not exist yet.
  Future<String?> download() async {
    final uri = _uri();
    final client = ProxyHttp.createClient();
    try {
      final resp = await client.get(uri, headers: _headers).timeout(timeout);
      if (resp.statusCode == 404) return null;
      if (resp.statusCode == 401 || resp.statusCode == 403) {
        throw BackupException('auth_failed');
      }
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        throw BackupException('http_${resp.statusCode}');
      }
      if (resp.bodyBytes.length > maxDownloadBytes) {
        throw BackupException('file_too_large');
      }
      return utf8.decode(resp.bodyBytes, allowMalformed: true);
    } on BackupException {
      rethrow;
    } on TimeoutException {
      throw BackupException('timeout');
    } catch (e) {
      throw BackupException('network', e.toString());
    } finally {
      client.close();
    }
  }

  Future<void> upload(String payload) async {
    final uri = _uri();
    final client = ProxyHttp.createClient();
    try {
      final req = http.Request('PUT', uri)
        ..followRedirects = true
        ..headers.addAll({
          ..._headers,
          'Content-Type': 'application/json; charset=utf-8',
        })
        ..bodyBytes = Uint8List.fromList(utf8.encode(payload));
      final resp = await client.send(req).timeout(timeout);
      await resp.stream.drain<void>();
      final code = resp.statusCode;
      if (code == 401 || code == 403) {
        throw BackupException('auth_failed');
      }
      if (code == 409) throw BackupException('missing_parent');
      if (code < 200 || code >= 300) throw BackupException('http_$code');
    } on BackupException {
      rethrow;
    } on TimeoutException {
      throw BackupException('timeout');
    } catch (e) {
      throw BackupException('network', e.toString());
    } finally {
      client.close();
    }
  }
}

/// One-time LAN HTTP endpoint that serves a backup to another device.
class LanShareSession {
  LanShareSession._(this._server, this.url, this.token, this.ttl);

  final HttpServer _server;
  final String url;
  final String token;
  final Duration ttl;
  final ValueNotifier<bool> fetched = ValueNotifier(false);

  Timer? _expiry;
  bool _closed = false;

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    _expiry?.cancel();
    _expiry = null;
    try {
      await _server.close(force: true);
    } catch (_) {}
  }
}

class BackupService {
  static const int maxTransferBytes = 5 * 1024 * 1024;
  static const String autoPrefix = 'auto-';

  /// Writes a snapshot into [dir] and prunes older automatic snapshots.
  /// When [minInterval] is set and the newest snapshot is more recent, nothing
  /// is written and null is returned.
  static Future<File?> createLocalSnapshot({
    required Directory dir,
    required String payload,
    required int retention,
    Duration? minInterval,
    DateTime? now,
  }) async {
    await dir.create(recursive: true);
    final stamp = now ?? DateTime.now();
    final existing = listSnapshots(dir);
    if (minInterval != null &&
        existing.isNotEmpty &&
        stamp.difference(existing.first.modifiedAt) < minInterval) {
      return null;
    }
    final name = '$autoPrefix${_stamp(stamp)}.json';
    final file = File('${dir.path}${Platform.pathSeparator}$name');
    final tmp = File('${file.path}.tmp');
    await tmp.writeAsString(payload, flush: true);
    if (await file.exists()) await file.delete();
    await tmp.rename(file.path);
    await pruneSnapshots(dir: dir, retention: retention);
    return file;
  }

  static String _stamp(DateTime t) {
    String p2(int v) => v.toString().padLeft(2, '0');
    String p3(int v) => v.toString().padLeft(3, '0');
    return '${t.year}${p2(t.month)}${p2(t.day)}-${p2(t.hour)}${p2(t.minute)}${p2(t.second)}-${p3(t.millisecond)}';
  }

  static List<BackupSnapshot> listSnapshots(Directory dir) {
    if (!dir.existsSync()) return const [];
    final files = <File>[];
    try {
      for (final entity in dir.listSync()) {
        if (entity is! File) continue;
        final name = entity.uri.pathSegments.isEmpty
            ? ''
            : entity.uri.pathSegments.last;
        if (name.startsWith(autoPrefix) && name.endsWith('.json')) {
          files.add(entity);
        }
      }
    } catch (_) {}
    final out = <BackupSnapshot>[];
    for (final file in files) {
      try {
        final stat = file.statSync();
        out.add(
          BackupSnapshot(
            file: file,
            modifiedAt: stat.modified,
            sizeBytes: stat.size,
          ),
        );
      } catch (_) {}
    }
    out.sort((a, b) {
      final aName = a.file.uri.pathSegments.isEmpty
          ? ''
          : a.file.uri.pathSegments.last;
      final bName = b.file.uri.pathSegments.isEmpty
          ? ''
          : b.file.uri.pathSegments.last;
      final byName = bName.compareTo(aName);
      if (byName != 0) return byName;
      return b.modifiedAt.compareTo(a.modifiedAt);
    });
    return out;
  }

  static Future<void> pruneSnapshots({
    required Directory dir,
    required int retention,
  }) async {
    final keep = retention.clamp(1, 100);
    final list = listSnapshots(dir);
    for (var i = keep; i < list.length; i++) {
      try {
        await list[i].file.delete();
      } catch (_) {}
    }
  }

  static dynamic _canonicalize(dynamic value) {
    if (value is Map) {
      final keys = value.keys.map((e) => e.toString()).toList()..sort();
      return {for (final k in keys) k: _canonicalize(value[k])};
    }
    if (value is List) return value.map(_canonicalize).toList();
    return value;
  }

  /// Compares two backups while ignoring the `exportedAt` timestamp.
  static bool backupContentEquals(String a, String b) {
    try {
      final da = jsonDecode(a);
      final db = jsonDecode(b);
      if (da is! Map || db is! Map) return false;
      final ma = Map<String, dynamic>.from(da)..remove('exportedAt');
      final mb = Map<String, dynamic>.from(db)..remove('exportedAt');
      return jsonEncode(_canonicalize(ma)) == jsonEncode(_canonicalize(mb));
    } catch (_) {
      return false;
    }
  }

  static BackupSummary? summarize(String payload) {
    try {
      final raw = jsonDecode(payload);
      if (raw is! Map) return null;
      final exportedAt = DateTime.tryParse(
        (raw['exportedAt'] ?? '').toString(),
      );
      var subCount = 0;
      var nodeCount = 0;
      final subs = raw['subscriptions'];
      if (subs is List) {
        subCount = subs.length;
        for (final sub in subs) {
          if (sub is Map && sub['nodes'] is List) {
            nodeCount += (sub['nodes'] as List).length;
          }
        }
      }
      final rules = raw['customRules'];
      final ruleSets = raw['customRuleSets'];
      return BackupSummary(
        exportedAt: exportedAt,
        subscriptionCount: subCount,
        nodeCount: nodeCount,
        ruleCount: rules is List ? rules.length : 0,
        ruleSetCount: ruleSets is List ? ruleSets.length : 0,
      );
    } catch (_) {
      return null;
    }
  }

  // ---------------------------------------------------------------------------
  // LAN transfer
  // ---------------------------------------------------------------------------

  static Future<LanShareSession> startLanShare({
    required String payload,
    Duration ttl = const Duration(minutes: 5),
    InternetAddress? bindAddress,
  }) async {
    final random = Random.secure();
    final token = List<int>.generate(
      16,
      (_) => random.nextInt(256),
    ).map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    final server = await HttpServer.bind(
      bindAddress ?? InternetAddress.anyIPv4,
      0,
    );
    final host = bindAddress != null
        ? (bindAddress.isLoopback ? '127.0.0.1' : bindAddress.address)
        : await pickLanAddress();
    final url = 'http://$host:${server.port}/routa/$token';
    final session = LanShareSession._(server, url, token, ttl);
    session._expiry = Timer(ttl, () {
      unawaited(session.close());
    });
    server.listen((request) async {
      try {
        if (session._closed) {
          request.response.statusCode = 404;
          await request.response.close();
          return;
        }
        if (request.method != 'GET' ||
            request.uri.path != '/routa/${session.token}') {
          request.response.statusCode = request.uri.path.startsWith('/routa/')
              ? 403
              : 404;
          await request.response.close();
          return;
        }
        if (session.fetched.value) {
          request.response.statusCode = 410;
          await request.response.close();
          return;
        }
        session.fetched.value = true;
        final bytes = utf8.encode(payload);
        request.response.headers.contentType = ContentType.json;
        request.response.headers.contentLength = bytes.length;
        request.response.add(bytes);
        await request.response.close();
        Timer(const Duration(seconds: 2), () {
          unawaited(session.close());
        });
      } catch (_) {
        try {
          await request.response.close();
        } catch (_) {}
      }
    });
    return session;
  }

  static Future<String> pickLanAddress() async {
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      final all = <String>[];
      for (final iface in interfaces) {
        final name = iface.name.toLowerCase();
        // Skip tunnel / container interfaces so the link targets the LAN NIC.
        if (name.startsWith('tun') ||
            name.startsWith('utun') ||
            name.startsWith('wg') ||
            name.startsWith('tailscale') ||
            name.startsWith('ppp') ||
            name.startsWith('docker') ||
            name.startsWith('veth') ||
            name.startsWith('br-')) {
          continue;
        }
        for (final addr in iface.addresses) {
          all.add(addr.address);
        }
      }
      bool isPrivate(String ip) {
        if (ip.startsWith('192.168.') || ip.startsWith('10.')) return true;
        if (ip.startsWith('172.')) {
          final second = int.tryParse(ip.split('.').elementAt(1)) ?? 0;
          return second >= 16 && second <= 31;
        }
        return false;
      }

      for (final ip in all) {
        if (isPrivate(ip)) return ip;
      }
      if (all.isNotEmpty) return all.first;
    } catch (_) {}
    return '127.0.0.1';
  }

  static Future<String> fetchLanBackup(String url) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null ||
        !(uri.scheme == 'http' || uri.scheme == 'https') ||
        uri.host.isEmpty) {
      throw BackupException('invalid_url');
    }
    final client = ProxyHttp.createClient();
    try {
      final resp = await client.get(uri).timeout(const Duration(seconds: 15));
      if (resp.statusCode == 403) throw BackupException('lan_token_invalid');
      if (resp.statusCode == 404 || resp.statusCode == 410) {
        throw BackupException('lan_unavailable');
      }
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        throw BackupException('http_${resp.statusCode}');
      }
      if (resp.bodyBytes.length > maxTransferBytes) {
        throw BackupException('file_too_large');
      }
      return utf8.decode(resp.bodyBytes, allowMalformed: true);
    } on BackupException {
      rethrow;
    } on TimeoutException {
      throw BackupException('timeout');
    } catch (e) {
      throw BackupException('network', e.toString());
    } finally {
      client.close();
    }
  }
}

String localizeBackupError(Object error, bool isZh) {
  final code = error is BackupException
      ? error.code
      : error.toString().split(':').first.trim();
  switch (code) {
    case 'invalid_url':
      return trForBool(isZh, '地址无效，请输入 http(s) 地址', 'Invalid URL, enter an http(s) address');
    case 'auth_failed':
      return trForBool(isZh, 'WebDAV 认证失败，请检查用户名与密码', 'WebDAV authentication failed');
    case 'timeout':
      return trForBool(isZh, '连接超时，请检查网络或服务器地址', 'Connection timed out');
    case 'network':
      return trForBool(isZh, '网络错误，无法连接到服务器', 'Network error: cannot reach the server');
    case 'missing_parent':
      return trForBool(isZh, '远端目录不存在，请先在 WebDAV 服务器上创建目录', 'Remote folder is missing; create it on the WebDAV server first');
    case 'file_too_large':
      return trForBool(isZh, '备份文件超过大小限制', 'Backup file exceeds the size limit');
    case 'lan_token_invalid':
      return trForBool(isZh, '二维码/链接已失效或无效', 'This transfer link is invalid or expired');
    case 'lan_unavailable':
      return trForBool(isZh, '分享端已关闭或已被使用，请重新发起分享', 'The share has ended or was already used');
    case 'invalid_backup':
      return trForBool(isZh, '备份内容无效或已损坏', 'Backup content is invalid or corrupted');
    case 'not_configured':
      return trForBool(isZh, '请先配置 WebDAV 地址', 'Configure a WebDAV URL first');
    default:
      if (code.startsWith('http_')) {
        final status = code.substring(5);
        return trForBoolArgs(isZh, '服务器返回 HTTP {0}', 'Server returned HTTP {0}', [status]);
      }
      return error is BackupException ? error.toString() : error.toString();
  }
}
