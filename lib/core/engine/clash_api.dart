import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:web_socket_channel/web_socket_channel.dart';

class ClashApiException implements Exception {
  ClashApiException(this.message);
  final String message;
  @override
  String toString() => message;
}

class TrafficSample {
  const TrafficSample(this.up, this.down);
  final int up;
  final int down;
}

class LogEntry {
  const LogEntry({
    required this.time,
    required this.level,
    required this.message,
    this.source = 'core',
  });

  final DateTime time;
  final String level; // debug | info | warning | error
  final String message;
  final String source; // core | app | clash

  Map<String, dynamic> toJson() => {
        'time': time.toIso8601String(),
        'level': level,
        'source': source,
        'message': message,
      };
}

class ConnectionInfo {
  const ConnectionInfo({
    required this.id,
    required this.host,
    required this.destinationIp,
    required this.destinationPort,
    required this.network,
    required this.rule,
    required this.rulePayload,
    required this.chains,
    required this.upload,
    required this.download,
    required this.start,
    required this.process,
    required this.processPath,
    required this.sourceIp,
    required this.sourcePort,
  });

  final String id;
  final String host;
  final String destinationIp;
  final int destinationPort;
  final String network;
  final String rule;
  final String rulePayload;
  final List<String> chains;
  final int upload;
  final int download;
  final DateTime start;
  final String process;
  final String processPath;
  final String sourceIp;
  final int sourcePort;

  String get target => host.isNotEmpty ? host : (destinationIp.isNotEmpty ? destinationIp : 'unknown');
  String get node => chains.isEmpty ? '' : chains.last;
  String get processLabel {
    if (process.isNotEmpty) return process;
    if (processPath.isNotEmpty) {
      final parts = processPath.split(RegExp(r'[\\/]'));
      return parts.isEmpty ? processPath : parts.last;
    }
    return '';
  }

  int get totalBytes => upload + download;

  factory ConnectionInfo.fromJson(Map<String, dynamic> json) {
    final meta = json['metadata'] as Map? ?? const {};
    final rawChains = json['chains'];
    final chains = rawChains is List
        ? [for (final e in rawChains) e.toString()]
        : const <String>[];
    return ConnectionInfo(
      id: json['id']?.toString() ?? '',
      host: meta['host']?.toString() ?? '',
      destinationIp: meta['destinationIP']?.toString() ?? '',
      destinationPort: int.tryParse(meta['destinationPort']?.toString() ?? '') ?? 0,
      network: meta['network']?.toString() ?? '',
      rule: json['rule']?.toString() ?? meta['rule']?.toString() ?? '',
      rulePayload: json['rulePayload']?.toString() ?? meta['rulePayload']?.toString() ?? '',
      chains: chains,
      upload: (json['upload'] as num?)?.toInt() ?? 0,
      download: (json['download'] as num?)?.toInt() ?? 0,
      start: DateTime.tryParse(json['start']?.toString() ?? '')?.toLocal() ?? DateTime.now(),
      process: meta['process']?.toString() ?? '',
      processPath: meta['processPath']?.toString() ?? '',
      sourceIp: meta['sourceIP']?.toString() ?? '',
      sourcePort: int.tryParse(meta['sourcePort']?.toString() ?? '') ?? 0,
    );
  }
}

class ConnectionsSnapshot {
  const ConnectionsSnapshot({
    required this.connections,
    this.uploadTotal = 0,
    this.downloadTotal = 0,
  });

  final List<ConnectionInfo> connections;
  final int uploadTotal;
  final int downloadTotal;
}

/// Thin client for the core's Clash-compatible control API.
class ClashApi {
  ClashApi({required this.port, this.host = '127.0.0.1', this.secret});

  final int port;
  final String host;
  final String? secret;
  final http.Client _http = http.Client();

  /// Releases the underlying keep-alive HTTP client.
  void close() {
    _http.close();
  }

  Uri _uri(String path, [Map<String, String>? query]) =>
      Uri(scheme: 'http', host: host, port: port, path: path, queryParameters: query);

  Map<String, String> get _headers => {
        if (secret != null && secret!.isNotEmpty) 'Authorization': 'Bearer $secret',
      };

  Future<http.Response> _get(String path, {Map<String, String>? query, Duration? timeout}) =>
      _http.get(_uri(path, query), headers: _headers).timeout(timeout ?? const Duration(seconds: 6));

  Future<String> version() async {
    final resp = await _get('/version', timeout: const Duration(seconds: 2));
    if (resp.statusCode != 200) throw ClashApiException('version HTTP ${resp.statusCode}');
    final data = jsonDecode(resp.body);
    if (data is Map && data['version'] != null) return data['version'].toString();
    return 'unknown';
  }

  Future<Map<String, dynamic>> proxies() async {
    final resp = await _get('/proxies');
    if (resp.statusCode != 200) throw ClashApiException('proxies HTTP ${resp.statusCode}');
    final data = jsonDecode(utf8.decode(resp.bodyBytes));
    if (data is Map && data['proxies'] is Map) {
      return Map<String, dynamic>.from(data['proxies'] as Map);
    }
    return {};
  }

  Future<void> selectProxy(String group, String name) async {
    final resp = await _http
        .put(
          _uri('/proxies/${Uri.encodeComponent(group)}'),
          headers: {..._headers, 'Content-Type': 'application/json'},
          body: jsonEncode({'name': name}),
        )
        .timeout(const Duration(seconds: 5));
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw ClashApiException('select proxy failed: HTTP ${resp.statusCode} ${resp.body}');
    }
  }

  Future<int?> delay(String proxy, String url, int timeoutMs) async {
    try {
      final resp = await _get(
        '/proxies/${Uri.encodeComponent(proxy)}/delay',
        query: {'timeout': '$timeoutMs', 'url': url},
        timeout: Duration(milliseconds: timeoutMs + 1500),
      );
      if (resp.statusCode != 200) return null;
      final data = jsonDecode(resp.body);
      if (data is Map && data['delay'] is num) return (data['delay'] as num).toInt();
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, int>> groupDelay(String group, String url, int timeoutMs) async {
    try {
      final resp = await _get(
        '/group/${Uri.encodeComponent(group)}/delay',
        query: {'timeout': '$timeoutMs', 'url': url},
        timeout: Duration(milliseconds: timeoutMs + 2500),
      );
      if (resp.statusCode != 200) return {};
      final data = jsonDecode(resp.body);
      if (data is! Map) return {};
      final out = <String, int>{};
      data.forEach((key, value) {
        if (value is num) out[key.toString()] = value.toInt();
      });
      return out;
    } catch (_) {
      return {};
    }
  }

  Future<ConnectionsSnapshot> connectionsSnapshot() async {
    final resp = await _get('/connections');
    if (resp.statusCode != 200) {
      throw ClashApiException('connections HTTP ${resp.statusCode}');
    }
    final data = jsonDecode(utf8.decode(resp.bodyBytes));
    if (data is! Map) return const ConnectionsSnapshot(connections: []);
    final list = data['connections'];
    final connections = list is List
        ? list
            .whereType<Map>()
            .map(
              (e) => ConnectionInfo.fromJson(Map<String, dynamic>.from(e)),
            )
            .toList()
        : <ConnectionInfo>[];
    return ConnectionsSnapshot(
      connections: connections,
      uploadTotal: (data['uploadTotal'] as num?)?.toInt() ?? 0,
      downloadTotal: (data['downloadTotal'] as num?)?.toInt() ?? 0,
    );
  }

  Future<List<ConnectionInfo>> connections() async =>
      (await connectionsSnapshot()).connections;

  Future<void> closeConnection(String id) async {
    await _http.delete(_uri('/connections/${Uri.encodeComponent(id)}'), headers: _headers).timeout(const Duration(seconds: 4));
  }

  Future<void> closeAllConnections() async {
    await _http.delete(_uri('/connections'), headers: _headers).timeout(const Duration(seconds: 4));
  }

  /// Queries the core's Go runtime memory usage (`inuse` bytes) via Clash API
  /// `/memory`. The endpoint streams once per second and emits 0 on its first
  /// frame for web-dashboard compatibility, so we read up to two frames and
  /// close the socket immediately.
  Future<int?> memory() async {
    WebSocketChannel? channel;
    StreamSubscription<dynamic>? sub;
    final completer = Completer<int?>();
    try {
      channel = WebSocketChannel.connect(_wsUri('/memory'));
      unawaited(channel.ready.catchError((_) {}));
      sub = channel.stream.listen(
        (data) {
          try {
            final json = jsonDecode(data.toString());
            if (json is Map && json['inuse'] is num) {
              final val = (json['inuse'] as num).toInt();
              if (val > 0 && !completer.isCompleted) {
                completer.complete(val);
              }
            }
          } catch (_) {}
        },
        onError: (_) {
          if (!completer.isCompleted) completer.complete(null);
        },
        onDone: () {
          if (!completer.isCompleted) completer.complete(null);
        },
      );
      return await completer.future.timeout(const Duration(seconds: 3), onTimeout: () => null);
    } catch (_) {
      return null;
    } finally {
      await sub?.cancel();
      try {
        await channel?.sink.close();
      } catch (_) {}
    }
  }

  Uri _wsUri(String path, [Map<String, String>? query]) {
    final params = <String, String>{
      ...?query,
      if (secret != null && secret!.isNotEmpty) 'token': secret!,
    };
    return Uri(
      scheme: 'ws',
      host: host,
      port: port,
      path: path,
      queryParameters: params.isEmpty ? null : params,
    );
  }

  /// WebSocket stream of per-second traffic samples. Cancelling the subscription
  /// closes the underlying socket, which is what powers background battery savings.
  Stream<TrafficSample> trafficStream() {
    late StreamController<TrafficSample> controller;
    WebSocketChannel? channel;
    StreamSubscription<dynamic>? sub;

    void cleanup() {
      final oldSub = sub;
      sub = null;
      if (oldSub != null) unawaited(oldSub.cancel());
      final oldChannel = channel;
      channel = null;
      if (oldChannel != null) {
        try {
          unawaited(oldChannel.sink.close().catchError((_) {}));
        } catch (_) {}
      }
    }

    controller = StreamController<TrafficSample>(
      onListen: () {
        try {
          channel = WebSocketChannel.connect(_wsUri('/traffic'));
          unawaited(channel!.ready.catchError((_) {}));
          sub = channel!.stream.listen(
            (data) {
              try {
                final json = jsonDecode(data.toString());
                if (json is Map) {
                  final up = (json['up'] as num?)?.toInt() ?? 0;
                  final down = (json['down'] as num?)?.toInt() ?? 0;
                  if (!controller.isClosed) controller.add(TrafficSample(up, down));
                }
              } catch (_) {}
            },
            onError: (_) {},
            onDone: () {
              cleanup();
              if (!controller.isClosed) controller.close();
            },
            cancelOnError: false,
          );
        } catch (_) {
          cleanup();
          if (!controller.isClosed) controller.close();
        }
      },
      onCancel: () {
        cleanup();
      },
    );
    return controller.stream;
  }

  Stream<LogEntry> logsStream({String level = 'info'}) {
    late StreamController<LogEntry> controller;
    WebSocketChannel? channel;
    StreamSubscription<dynamic>? sub;

    void cleanup() {
      final oldSub = sub;
      sub = null;
      if (oldSub != null) unawaited(oldSub.cancel());
      final oldChannel = channel;
      channel = null;
      if (oldChannel != null) {
        try {
          unawaited(oldChannel.sink.close().catchError((_) {}));
        } catch (_) {}
      }
    }

    controller = StreamController<LogEntry>(
      onListen: () {
        try {
          channel = WebSocketChannel.connect(_wsUri('/logs', {'level': level}));
          unawaited(channel!.ready.catchError((_) {}));
          sub = channel!.stream.listen(
            (data) {
              try {
                final json = jsonDecode(data.toString());
                if (json is Map) {
                  final type = (json['type'] ?? 'info').toString();
                  final payload = (json['payload'] ?? '').toString();
                  if (!controller.isClosed) {
                    controller.add(LogEntry(time: DateTime.now(), level: _normalizeLevel(type), message: payload, source: 'clash'));
                  }
                }
              } catch (_) {}
            },
            onError: (_) {},
            onDone: () {
              cleanup();
              if (!controller.isClosed) controller.close();
            },
          );
        } catch (_) {
          cleanup();
          if (!controller.isClosed) controller.close();
        }
      },
      onCancel: () {
        cleanup();
      },
    );
    return controller.stream;
  }

  static String _normalizeLevel(String raw) {
    switch (raw.toLowerCase()) {
      case 'warning':
      case 'warn':
        return 'warning';
      case 'error':
      case 'fatal':
      case 'panic':
        return 'error';
      case 'debug':
      case 'trace':
        return 'debug';
      default:
        return 'info';
    }
  }
}
