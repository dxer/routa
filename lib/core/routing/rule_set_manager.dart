import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../models/routing.dart';
import '../utils/proxy_http.dart';
import 'catalogs.dart';

class RuleSetUpdateResult {
  RuleSetUpdateResult(this.downloaded, this.failed, this.errors);
  final List<String> downloaded;
  final List<String> failed;
  final Map<String, String> errors;
}

/// Downloads and caches binary `.srs` rule-sets with multi-mirror fallback.
///
/// The compiler only references local files, so a slow or blocked rule-set CDN
/// can never prevent the core from starting.
class RuleSetManager {
  RuleSetManager(this.dir) {
    if (!dir.existsSync()) dir.createSync(recursive: true);
  }

  final Directory dir;

  File fileFor(String id) => File('${dir.path}${Platform.pathSeparator}$id.srs');

  bool isAvailable(String id) {
    final f = fileFor(id);
    return f.existsSync() && f.lengthSync() > 32;
  }

  Map<String, String> get localPaths {
    final out = <String, String>{};
    for (final entry in RuleSetCatalog.entries) {
      if (isAvailable(entry.id)) out[entry.id] = fileFor(entry.id).path;
    }
    return out;
  }

  int get availableCount => localPaths.length;

  /// Removes a cached rule-set file (used when a custom rule-set is deleted).
  void remove(String id) {
    for (final suffix in const ['', '.tmp']) {
      final f = File('${dir.path}${Platform.pathSeparator}$id.srs$suffix');
      try {
        if (f.existsSync()) f.deleteSync();
      } catch (_) {}
    }
  }

  Future<RuleSetUpdateResult> updateAll({
    void Function(String id, String status)? onProgress,
    Set<String>? only,
    List<CustomRuleSet> customRuleSets = const [],
  }) async {
    final downloaded = <String>[];
    final failed = <String>[];
    final errors = <String, String>{};
    final pending = <({String id, List<String> urls})>[
      for (final e in RuleSetCatalog.entries)
        if (only == null || only.contains(e.id)) (id: e.id, urls: e.urls),
      for (final c in customRuleSets)
        if ((only == null || only.contains(c.id)) && c.url.trim().isNotEmpty)
          (id: c.id, urls: [c.url.trim()]),
    ];
    var cursor = 0;
    const parallelism = 4;

    Future<void> worker() async {
      while (cursor < pending.length) {
        final entry = pending[cursor++];
        onProgress?.call(entry.id, 'downloading');
        final err = await _downloadOne(entry.id, entry.urls);
        if (err == null) {
          downloaded.add(entry.id);
          onProgress?.call(entry.id, 'ok');
        } else {
          failed.add(entry.id);
          errors[entry.id] = err;
          onProgress?.call(entry.id, 'failed');
        }
      }
    }

    await Future.wait(List.generate(parallelism, (_) => worker()));
    return RuleSetUpdateResult(downloaded, failed, errors);
  }

  static const int maxRuleSetBytes = 20 * 1024 * 1024;

  static Future<Uint8List> _readLimited(http.ByteStream stream, int maxBytes) async {
    final builder = BytesBuilder(copy: false);
    await for (final chunk in stream) {
      if (builder.length + chunk.length > maxBytes) {
        throw const FormatException('rule-set exceeds size limit');
      }
      builder.add(chunk);
    }
    return builder.takeBytes();
  }

  static bool _looksLikeTextDocument(Uint8List bytes) {
    for (final b in bytes) {
      if (b == 0x20 || b == 0x09 || b == 0x0a || b == 0x0d || b == 0xef || b == 0xbb || b == 0xbf) continue;
      return b == 0x3c || b == 0x7b || b == 0x5b; // '<' HTML/XML, '{' / '[' JSON
    }
    return true;
  }

  Future<String?> _downloadOne(String id, List<String> urls) async {
    String? lastError;
    for (final url in urls) {
      final client = ProxyHttp.createClient();
      try {
        final req = http.Request('GET', Uri.parse(url))
          ..headers['User-Agent'] = 'routa/1.0 (rule-set updater)';
        final resp = await client.send(req).timeout(const Duration(seconds: 15));
        if (resp.statusCode != 200) {
          lastError = 'HTTP ${resp.statusCode}';
          await resp.stream.drain<void>();
          continue;
        }
        final contentType = (resp.headers['content-type'] ?? '').toLowerCase();
        if (contentType.contains('text/html') || contentType.contains('application/json')) {
          lastError = 'not a binary rule-set ($contentType)';
          await resp.stream.drain<void>();
          continue;
        }
        final bytes = await _readLimited(resp.stream, maxRuleSetBytes).timeout(const Duration(seconds: 20));
        if (bytes.length <= 32) {
          lastError = 'empty rule-set';
          continue;
        }
        if (_looksLikeTextDocument(bytes)) {
          lastError = 'response is not a binary .srs file';
          continue;
        }
        final target = fileFor(id);
        final tmp = File('${target.path}.tmp');
        await tmp.writeAsBytes(bytes, flush: true);
        if (await target.exists()) await target.delete();
        await tmp.rename(target.path);
        return null;
      } catch (e) {
        lastError = e.toString();
      } finally {
        client.close();
      }
    }
    return lastError ?? 'download failed';
  }
}
