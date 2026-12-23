import 'dart:async';
import 'dart:io';

import 'proxy_http.dart';

/// Small connectivity probes used for DNS preset selection and diagnostics.
class NetProbe {
  NetProbe._();

  static Future<int?> tcpLatency(
    String host,
    int port, {
    Duration timeout = const Duration(seconds: 3),
  }) async {
    final trimmed = host.trim();
    if (trimmed.isEmpty) return null;
    final sw = Stopwatch()..start();
    try {
      final socket = await Socket.connect(trimmed, port, timeout: timeout);
      sw.stop();
      socket.destroy();
      return sw.elapsedMilliseconds;
    } catch (_) {
      return null;
    }
  }

  static Future<(bool, int, String)> httpStatus(
    String url, {
    Duration timeout = const Duration(seconds: 6),
    int? proxyPort,
  }) async {
    final uri = Uri.tryParse(url);
    if (uri == null || !(uri.scheme == 'http' || uri.scheme == 'https')) {
      return (false, 0, 'invalid_url');
    }
    final client = ProxyHttp.createIoClient(
      connectionTimeout: timeout,
      proxyPort: proxyPort,
    );
    final sw = Stopwatch()..start();
    try {
      final req = await client.getUrl(uri).timeout(timeout);
      req.followRedirects = true;
      final resp = await req.close().timeout(timeout);
      await resp.drain<void>().timeout(timeout);
      sw.stop();
      return (
        resp.statusCode >= 200 && resp.statusCode < 400,
        resp.statusCode,
        '${sw.elapsedMilliseconds} ms',
      );
    } catch (e) {
      return (false, 0, e.toString());
    } finally {
      client.close(force: true);
    }
  }
}
