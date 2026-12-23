import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../models/subscription.dart';
import '../utils/proxy_http.dart';

class FetchedSubscription {
  const FetchedSubscription({required this.payload, this.traffic, this.title, this.userAgent});
  final String payload;
  final SubscriptionTraffic? traffic;
  final String? title;
  final String? userAgent;
}

class SubscriptionFetchException implements Exception {
  SubscriptionFetchException(this.message);
  final String message;
  @override
  String toString() => message;
}

class SubscriptionFetcher {
  static const userAgents = [
    'clash-verge/v1.7.7',
    'sing-box/1.12.0',
    'v2rayN/6.0',
  ];

  static const int maxPayloadBytes = 10 * 1024 * 1024;

  static Future<Uint8List> _readLimited(http.ByteStream stream, int maxBytes) async {
    final builder = BytesBuilder(copy: false);
    await for (final chunk in stream) {
      if (builder.length + chunk.length > maxBytes) {
        throw SubscriptionFetchException('Response exceeds ${maxBytes ~/ (1024 * 1024)} MB limit');
      }
      builder.add(chunk);
    }
    return builder.takeBytes();
  }

  static Future<FetchedSubscription> fetch(
    String url, {
    String? userAgent,
    Map<String, String>? headers,
  }) async {
    final uri = Uri.tryParse(url.trim());
    if (uri == null || !(uri.scheme == 'http' || uri.scheme == 'https')) {
      throw SubscriptionFetchException('Invalid subscription URL');
    }
    final customUa = userAgent?.trim() ?? '';
    final candidates = customUa.isNotEmpty ? [customUa] : userAgents;
    SubscriptionFetchException? lastError;

    for (final ua in candidates) {
      try {
        final fetched = await _fetchOnce(uri, ua, headers);
        if (fetched.payload.trim().isNotEmpty) return fetched;
        lastError = SubscriptionFetchException('Server returned an empty subscription');
      } on SubscriptionFetchException catch (e) {
        lastError = e;
        // Stop retrying if the server explicitly says unauthorized / not found.
        if (e.message.contains('HTTP 401') || e.message.contains('HTTP 404')) {
          rethrow;
        }
        // An explicit UA must not silently fall back to other clients.
        if (customUa.isNotEmpty) rethrow;
      }
    }
    throw lastError ?? SubscriptionFetchException('Failed to fetch subscription');
  }

  /// Parses `Key: Value` lines into headers. Returns the 1-based line number of
  /// the first malformed line via [badLine], or null when everything is valid.
  static ({Map<String, String> headers, int? badLine}) parseHeaders(String raw) {
    final headers = <String, String>{};
    final lines = raw.split(RegExp(r'\r?\n'));
    for (var i = 0; i < lines.length; i++) {
      final line = lines[i].trim();
      if (line.isEmpty) continue;
      final sep = line.indexOf(':');
      if (sep <= 0) return (headers: const {}, badLine: i + 1);
      final key = line.substring(0, sep).trim();
      if (key.isEmpty || RegExp(r'\s').hasMatch(key)) {
        return (headers: const {}, badLine: i + 1);
      }
      headers[key] = line.substring(sep + 1).trim();
    }
    return (headers: headers, badLine: null);
  }

  static String formatHeaders(Map<String, String> headers) =>
      headers.entries.map((e) => '${e.key}: ${e.value}').join('\n');

  static Future<FetchedSubscription> _fetchOnce(
    Uri uri,
    String userAgent,
    Map<String, String>? headers,
  ) async {
    final client = ProxyHttp.createClient();
    try {
      final req = http.Request('GET', uri)
        ..headers.addAll({
          'User-Agent': userAgent,
          'Accept': '*/*',
          'Accept-Encoding': 'gzip, deflate',
        })
        ..followRedirects = true;
      if (headers != null && headers.isNotEmpty) {
        for (final entry in headers.entries) {
          final key = entry.key.trim();
          if (key.isEmpty) continue;
          if (key.toLowerCase() == 'user-agent') {
            req.headers.removeWhere((k, _) => k.toLowerCase() == 'user-agent');
          }
          req.headers[key] = entry.value;
        }
      }
      final resp = await client.send(req).timeout(const Duration(seconds: 20));
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        await resp.stream.drain<void>();
        throw SubscriptionFetchException('Server returned HTTP ${resp.statusCode}');
      }
      final bytes = await _readLimited(resp.stream, maxPayloadBytes).timeout(const Duration(seconds: 25));
      final payload = utf8.decode(bytes, allowMalformed: true);
      final traffic = SubscriptionTraffic.tryParseHeader(resp.headers['subscription-userinfo']);
      String? title;
      final rawTitle = resp.headers['profile-title'];
      if (rawTitle != null && rawTitle.isNotEmpty) {
        if (rawTitle.startsWith('base64:')) {
          try {
            title = utf8.decode(base64.decode(rawTitle.substring(7)));
          } catch (_) {
            title = null;
          }
        } else {
          title = rawTitle;
        }
      }
      return FetchedSubscription(payload: payload, traffic: traffic, title: title, userAgent: userAgent);
    } on TimeoutException {
      throw SubscriptionFetchException('Request timed out');
    } on SubscriptionFetchException {
      rethrow;
    } catch (e) {
      throw SubscriptionFetchException('Network error: $e');
    } finally {
      client.close();
    }
  }
}
