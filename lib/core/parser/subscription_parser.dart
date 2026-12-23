import 'dart:convert';

import 'package:yaml/yaml.dart';

import '../models/proxy_node.dart';

import '../l10n.dart';
enum SubscriptionFormat {
  unknown,
  shareLinks,
  base64,
  singbox,
  singboxOutbounds,
  clash,
  clashProvider,
}

extension SubscriptionFormatLabel on SubscriptionFormat {
  String label(bool isZh) => switch (this) {
        SubscriptionFormat.base64 => 'Base64',
        SubscriptionFormat.singbox => 'sing-box',
        SubscriptionFormat.singboxOutbounds => trForBool(isZh, 'sing-box 出站列表', 'sing-box outbounds'),
        SubscriptionFormat.clash => 'Clash',
        SubscriptionFormat.clashProvider => 'Clash Provider',
        SubscriptionFormat.shareLinks => trForBool(isZh, '分享链接', 'Share links'),
        SubscriptionFormat.unknown => trForBool(isZh, '未知格式', 'Unknown'),
      };
}

/// Describes a remote proxy provider reference discovered inside a Clash YAML
/// (`proxy-providers`) or sing-box JSON (`providers`) subscription.
class ProviderRef {
  const ProviderRef({
    required this.name,
    required this.url,
    this.prefix = '',
    this.suffix = '',
  });

  final String name;
  final String url;
  final String prefix;
  final String suffix;
}

class ClashGroupSpec {
  const ClashGroupSpec({
    required this.name,
    required this.type,
    required this.proxies,
    this.url = '',
    this.interval,
    this.tolerance,
  });

  final String name;
  final String type;
  final List<String> proxies;
  final String url;
  final String? interval;
  final int? tolerance;
}

class ClashRuleSpec {
  const ClashRuleSpec({required this.type, required this.payload, required this.target});

  final String type;
  final String payload;
  final String target;
}

class ClashProfileSpec {
  const ClashProfileSpec({required this.groups, required this.rules});

  final List<ClashGroupSpec> groups;
  final List<ClashRuleSpec> rules;
}

class ParseResult {
  const ParseResult(
    this.nodes, [
    this.warnings = const [],
    this.format = SubscriptionFormat.unknown,
    this.providerRefs = const [],
    this.isBase64 = false,
    this.clashProfile,
  ]);

  final List<ProxyNode> nodes;
  final List<String> warnings;
  final SubscriptionFormat format;
  final List<ProviderRef> providerRefs;
  final bool isBase64;
  final ClashProfileSpec? clashProfile;

  bool get ok => nodes.isNotEmpty;
  bool get hasRemoteProviders => providerRefs.isNotEmpty;
  List<String> get providerUrls => providerRefs.map((e) => e.url).toList(growable: false);
}

/// Converts heterogeneous subscription payloads and share links into canonical
/// sing-box outbound objects. Pure Dart, no network access, fully unit-testable.
class SubscriptionParser {
  static ParseResult parse(String payload) => _parseInternal(payload, depth: 0);

  static ParseResult _parseInternal(String payload, {required int depth}) {
    final warnings = <String>[];
    final nodes = <ProxyNode>[];
    final text = payload.replaceAll('\ufeff', '').trim();
    if (text.isEmpty) return const ParseResult([], ['empty payload']);

    // 1. Native sing-box JSON (full config, {"outbounds": [...]}, bare array [...], or single outbound {...}).
    if (text.startsWith('{') || text.startsWith('[')) {
      final sb = _trySingBoxJson(text, warnings);
      if (sb != null) return sb;
    }

    // 2. Clash / Mihomo YAML (proxies, proxy-providers, or bare YAML list).
    if (_looksLikeClashYaml(text)) {
      final clash = _tryClashYaml(text, warnings);
      if (clash != null && (clash.nodes.isNotEmpty || clash.providerRefs.isNotEmpty)) {
        return clash;
      }
    }

    // 3. Base64-wrapped payloads (share links, sing-box JSON/outbounds, Clash YAML/provider, or double-encoded).
    String working = text;
    if (depth < 2 && !working.contains('://') && _looksLikeBase64(working)) {
      final decoded = _tryBase64(working);
      if (decoded != null) {
        final trimmed = decoded.replaceAll('\ufeff', '').trim();
        if (trimmed.isNotEmpty && trimmed != text) {
          if (trimmed.startsWith('{') ||
              trimmed.startsWith('[') ||
              _looksLikeClashYaml(trimmed) ||
              (!trimmed.contains('://') && _looksLikeBase64(trimmed))) {
            final nested = _parseInternal(trimmed, depth: depth + 1);
            if (nested.nodes.isNotEmpty || nested.providerRefs.isNotEmpty) {
              final fmt = nested.format == SubscriptionFormat.shareLinks
                  ? SubscriptionFormat.base64
                  : nested.format;
              return ParseResult(
                nested.nodes,
                [...warnings, ...nested.warnings],
                fmt,
                nested.providerRefs,
                true,
                nested.clashProfile,
              );
            }
          }
          working = trimmed;
          // Parse decoded share-link list below and mark as Base64.
          for (final rawLine in const LineSplitter().convert(working)) {
            final line = rawLine.trim();
            if (line.isEmpty || line.startsWith('#')) continue;
            final node = _parseLink(line, warnings);
            if (node != null) nodes.add(node);
          }
          if (nodes.isNotEmpty) {
            return ParseResult(nodes, warnings, SubscriptionFormat.base64, const [], true);
          }
        }
      }
    }

    // 4. Plain share-link list (one per line).
    for (final rawLine in const LineSplitter().convert(working)) {
      final line = rawLine.trim();
      if (line.isEmpty || line.startsWith('#')) continue;
      final node = _parseLink(line, warnings);
      if (node != null) nodes.add(node);
    }

    if (nodes.isEmpty && warnings.isEmpty) warnings.add('no supported nodes found');
    return ParseResult(
      nodes,
      warnings,
      nodes.isNotEmpty ? SubscriptionFormat.shareLinks : SubscriptionFormat.unknown,
    );
  }

  // ---------------------------------------------------------------------------
  // Share links
  // ---------------------------------------------------------------------------

  static ProxyNode? _parseLink(String link, List<String> warnings) {
    final scheme = link.split('://').first.toLowerCase();
    try {
      switch (scheme) {
        case 'vless':
          return _parseVless(link);
        case 'vmess':
          return _parseVmess(link);
        case 'trojan':
          return _parseTrojan(link);
        case 'ss':
          return _parseShadowsocks(link);
        case 'hy2':
        case 'hysteria2':
          return _parseHysteria2(link);
        case 'tuic':
          return _parseTuic(link);
        case 'anytls':
          return _parseAnyTls(link);
        case 'socks':
        case 'socks5':
        case 'socks5h':
          return _parseSocks(link);
        case 'ssr':
          warnings.add('SSR is not supported by the core and was skipped');
          return null;
        case 'hysteria':
          warnings.add('Hysteria v1 is not supported and was skipped');
          return null;
        case 'wireguard':
        case 'wg':
          return _parseWireguard(link);
        case 'mieru':
        case 'mierus':
          return _parseMieru(link);
        case 'juicity':
          return _parseJuicity(link);
        case 'tt':
        case 'trusttunnel':
          return _parseTrustTunnel(link);
        case 'http':
        case 'https':
          return _parseHttpProxy(link, warnings);
        default:
          warnings.add('unsupported scheme: $scheme');
          return null;
      }
    } catch (e) {
      warnings.add('failed to parse $scheme link: $e');
      return null;
    }
  }

  static ProxyNode? _parseVless(String link) {
    final uri = Uri.parse(link);
    final uuid = _dec(uri.userInfo);
    final host = uri.host;
    final port = uri.port;
    if (uuid.isEmpty || host.isEmpty || port <= 0) return null;
    final q = uri.queryParameters;
    final name = _fragmentName(uri, '$host:$port');
    final outbound = <String, dynamic>{
      'type': 'vless',
      'tag': name,
      'server': host,
      'server_port': port,
      'uuid': uuid,
      'packet_encoding': 'xudp',
    };
    final flow = q['flow'];
    if (flow != null && flow.isNotEmpty) outbound['flow'] = flow;
    final encryption = q['encryption'];
    if (encryption != null && encryption.isNotEmpty && encryption != 'none') {
      outbound['encryption'] = encryption;
    }
    final pbk = q['pbk'];
    final inferredSecurity = (q['security'] == null || q['security']!.isEmpty)
        ? ((pbk != null && pbk.isNotEmpty) ? 'reality' : 'none')
        : q['security']!;
    final tls = _buildTls(
      security: inferredSecurity,
      server: host,
      sni: q['sni'] ?? q['peer'] ?? q['server_name'],
      fp: q['fp'],
      pbk: pbk,
      sid: q['sid'],
      spx: q['spx'],
      alpn: q['alpn'],
      insecure: _flag(q['allowInsecure']) || _flag(q['insecure']),
    );
    if (tls != null) outbound['tls'] = tls;
    final transport = _buildTransport(
      type: q['type'],
      host: q['host'],
      path: q['path'],
      serviceName: q['serviceName'] ?? q['service_name'],
      mode: q['mode'],
      extra: q['extra'],
      headerType: q['headerType'],
      earlyData: q['ed'],
      earlyDataHeader: q['eh'],
    );
    if (transport != null) outbound['transport'] = transport;
    return ProxyNode.fromOutbound(outbound, rawLink: link);
  }

  static ProxyNode? _parseVmess(String link) {
    final payload = _tryBase64(link.substring('vmess://'.length));
    if (payload == null) return null;
    final json = jsonDecode(payload);
    if (json is! Map) return null;
    final m = Map<String, dynamic>.from(json);
    final host = (m['add'] ?? '').toString();
    final port = int.tryParse((m['port'] ?? '').toString()) ?? 0;
    final uuid = (m['id'] ?? '').toString();
    if (host.isEmpty || port <= 0 || uuid.isEmpty) return null;
    final name = (m['ps'] ?? '').toString().trim();
    final outbound = <String, dynamic>{
      'type': 'vmess',
      'tag': name.isEmpty ? '$host:$port' : name,
      'server': host,
      'server_port': port,
      'uuid': uuid,
      'security': (m['scy'] ?? 'auto').toString().isEmpty ? 'auto' : (m['scy'] ?? 'auto').toString(),
      'alter_id': int.tryParse((m['aid'] ?? '0').toString()) ?? 0,
      'packet_encoding': 'xudp',
    };
    final tlsMode = (m['tls'] ?? '').toString();
    final tls = _buildTls(
      security: tlsMode,
      server: host,
      sni: (m['sni'] ?? '').toString(),
      fp: (m['fp'] ?? '').toString(),
      alpn: (m['alpn'] ?? '').toString(),
      insecure: _flag(m['allowInsecure']) || _flag(m['skip-cert-verify']),
    );
    if (tls != null) outbound['tls'] = tls;
    final net = (m['net'] ?? 'tcp').toString();
    final headerType = (m['type'] ?? '').toString();
    final transport = _buildTransport(
      type: net == 'tcp' && headerType == 'http' ? 'http' : net,
      host: (m['host'] ?? '').toString(),
      path: (m['path'] ?? '').toString(),
      serviceName: (m['path'] ?? '').toString(),
      mode: null,
      extra: null,
    );
    if (transport != null) outbound['transport'] = transport;
    return ProxyNode.fromOutbound(outbound, rawLink: link);
  }

  static ProxyNode? _parseTrojan(String link) {
    final uri = Uri.parse(link);
    final password = _dec(uri.userInfo);
    final host = uri.host;
    final port = uri.port;
    if (password.isEmpty || host.isEmpty || port <= 0) return null;
    final q = uri.queryParameters;
    final name = _fragmentName(uri, '$host:$port');
    final outbound = <String, dynamic>{
      'type': 'trojan',
      'tag': name,
      'server': host,
      'server_port': port,
      'password': password,
    };
    final security = q['security'] ?? 'tls';
    final tls = _buildTls(
      security: security == 'none' ? 'none' : 'tls',
      server: host,
      sni: q['sni'] ?? q['peer'],
      fp: q['fp'],
      pbk: q['pbk'],
      sid: q['sid'],
      alpn: q['alpn'],
      insecure: _flag(q['allowInsecure']) || _flag(q['insecure']),
    );
    if (tls != null) outbound['tls'] = tls;
    final transport = _buildTransport(
      type: q['type'],
      host: q['host'],
      path: q['path'],
      serviceName: q['serviceName'] ?? q['service_name'],
      mode: q['mode'],
      extra: q['extra'],
      headerType: q['headerType'],
      earlyData: q['ed'],
      earlyDataHeader: q['eh'],
    );
    if (transport != null) outbound['transport'] = transport;
    return ProxyNode.fromOutbound(outbound, rawLink: link);
  }

  static ProxyNode? _parseShadowsocks(String link) {
    String body = link.substring('ss://'.length);
    String? fragment;
    final hashIndex = body.indexOf('#');
    if (hashIndex >= 0) {
      fragment = body.substring(hashIndex + 1);
      body = body.substring(0, hashIndex);
    }
    String? query;
    final qIndex = body.indexOf('?');
    if (qIndex >= 0) {
      query = body.substring(qIndex + 1);
      body = body.substring(0, qIndex);
    }
    body = body.replaceAll(RegExp(r'/+$'), '');
    String method;
    String password;
    String host;
    int port;
    if (body.contains('@')) {
      final at = body.lastIndexOf('@');
      final userInfo = body.substring(0, at);
      final hostPort = body.substring(at + 1);
      final decoded = _tryBase64(userInfo) ?? userInfo;
      final sep = decoded.indexOf(':');
      if (sep < 0) return null;
      method = decoded.substring(0, sep);
      password = decoded.substring(sep + 1);
      final hp = _splitHostPort(hostPort);
      if (hp == null) return null;
      host = hp.$1;
      port = hp.$2;
    } else {
      final decoded = _tryBase64(body);
      if (decoded == null) return null;
      final at = decoded.lastIndexOf('@');
      if (at < 0) return null;
      final userInfo = decoded.substring(0, at);
      final sep = userInfo.indexOf(':');
      if (sep < 0) return null;
      method = userInfo.substring(0, sep);
      password = userInfo.substring(sep + 1);
      final hp = _splitHostPort(decoded.substring(at + 1));
      if (hp == null) return null;
      host = hp.$1;
      port = hp.$2;
    }
    final name = fragment == null || fragment.isEmpty ? '$host:$port' : _dec(fragment);
    final outbound = <String, dynamic>{
      'type': 'shadowsocks',
      'tag': name,
      'server': host,
      'server_port': port,
      'method': method,
      'password': password,
    };
    if (query != null && query.isNotEmpty) {
      final params = Uri.splitQueryString(query);
      final plugin = params['plugin'];
      if (plugin != null && plugin.isNotEmpty) {
        final parts = plugin.split(';').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
        final rawName = parts.isEmpty ? '' : parts.first;
        final pluginName = (rawName == 'simple-obfs' || rawName == 'obfs-local') ? 'obfs-local' : rawName;
        final opts = parts.skip(1).toList();
        if (pluginName.isNotEmpty) {
          outbound['plugin'] = pluginName;
          if (opts.isNotEmpty) outbound['plugin_opts'] = opts.join(';');
        }
        final uot = params['uot'] ?? params['udp-over-tcp'] ?? params['udp_over_tcp'];
        if (_flag(uot)) outbound['udp_over_tcp'] = true;
      }
    }
    return ProxyNode.fromOutbound(outbound, rawLink: link);
  }

  static ProxyNode? _parseHysteria2(String link) {
    final uri = Uri.parse(link);
    final password = _dec(uri.userInfo);
    final host = uri.host;
    final port = uri.port;
    if (host.isEmpty || port <= 0) return null;
    final q = uri.queryParameters;
    final name = _fragmentName(uri, '$host:$port');
    final outbound = <String, dynamic>{
      'type': 'hysteria2',
      'tag': name,
      'server': host,
      'server_port': port,
      'password': password,
    };
    final tls = _buildTls(
      security: 'tls',
      server: host,
      sni: q['sni'] ?? q['peer'],
      insecure: _flag(q['insecure']) || _flag(q['allowInsecure']),
      alpn: q['alpn'],
      fp: q['fp'],
    );
    if (tls != null) outbound['tls'] = tls;
    final obfs = q['obfs'];
    if (obfs != null && obfs.isNotEmpty && obfs != 'none') {
      outbound['obfs'] = {
        'type': obfs,
        if ((q['obfs-password'] ?? '').isNotEmpty) 'password': q['obfs-password'],
      };
    }
    final pin = q['pinSHA256'];
    if (pin != null && pin.isNotEmpty) {
      // Certificate pinning is expressed as a base64 SHA-256 fingerprint.
      // sing-box expects base64; common links use hex or base64, pass through when plausible.
      outbound['tls'] = {
        ...(outbound['tls'] as Map<String, dynamic>? ?? {'enabled': true, 'server_name': q['sni'] ?? host}),
        'certificate_public_key_sha256': [pin],
      };
    }
    return ProxyNode.fromOutbound(outbound, rawLink: link);
  }

  static ProxyNode? _parseTuic(String link) {
    final uri = Uri.parse(link);
    final userInfo = _dec(uri.userInfo);
    final sep = userInfo.indexOf(':');
    if (sep <= 0) return null;
    final uuid = userInfo.substring(0, sep);
    final password = userInfo.substring(sep + 1);
    final host = uri.host;
    final port = uri.port;
    if (host.isEmpty || port <= 0) return null;
    final q = uri.queryParameters;
    final name = _fragmentName(uri, '$host:$port');
    final outbound = <String, dynamic>{
      'type': 'tuic',
      'tag': name,
      'server': host,
      'server_port': port,
      'uuid': uuid,
      'password': password,
    };
    final cc = q['congestion_control'] ?? q['congestion-controller'];
    if (cc != null && cc.isNotEmpty) outbound['congestion_control'] = cc;
    final udpMode = q['udp_relay_mode'] ?? q['udp-relay-mode'];
    if (udpMode != null && udpMode.isNotEmpty) outbound['udp_relay_mode'] = udpMode;
    if (_flag(q['reduce_rtt']) || _flag(q['reduce-rtt'])) {
      outbound['zero_rtt_handshake'] = true;
    }
    final tls = _buildTls(
      security: 'tls',
      server: host,
      sni: q['sni'] ?? q['peer'] ?? q['server_name'],
      insecure: _flag(q['allow_insecure']) || _flag(q['insecure']) || _flag(q['allowInsecure']),
      alpn: q['alpn'],
      fp: q['fp'],
    );
    if (tls != null) {
      if (_flag(q['disable_sni']) || _flag(q['disable-sni'])) {
        tls['disable_sni'] = true;
      }
      outbound['tls'] = tls;
    }
    return ProxyNode.fromOutbound(outbound, rawLink: link);
  }

  static ProxyNode? _parseAnyTls(String link) {
    final uri = Uri.parse(link);
    final password = _dec(uri.userInfo);
    final host = uri.host;
    final port = uri.port;
    if (host.isEmpty || port <= 0) return null;
    final q = uri.queryParameters;
    final name = _fragmentName(uri, '$host:$port');
    final outbound = <String, dynamic>{
      'type': 'anytls',
      'tag': name,
      'server': host,
      'server_port': port,
      'password': password,
    };
    final tls = _buildTls(
      security: 'tls',
      server: host,
      sni: q['sni'] ?? q['peer'],
      insecure: _flag(q['insecure']) || _flag(q['allowInsecure']),
      alpn: q['alpn'],
      fp: q['fp'],
    );
    if (tls != null) outbound['tls'] = tls;
    return ProxyNode.fromOutbound(outbound, rawLink: link);
  }

  static ProxyNode? _parseSocks(String link) {
    final normalized = link.replaceFirst(RegExp(r'^socks(5h?)?://', caseSensitive: false), 'socks://');
    final uri = Uri.parse(normalized);
    final host = uri.host;
    final port = uri.port;
    if (host.isEmpty || port <= 0) return null;
    final name = _fragmentName(uri, '$host:$port');
    String? username;
    String? password;
    final rawUser = uri.userInfo;
    if (rawUser.isNotEmpty) {
      final decoded = rawUser.contains(':') ? _dec(rawUser) : (_tryBase64(rawUser) ?? _dec(rawUser));
      final sep = decoded.indexOf(':');
      if (sep >= 0) {
        username = decoded.substring(0, sep);
        password = decoded.substring(sep + 1);
      } else {
        username = decoded;
      }
    }
    final outbound = <String, dynamic>{
      'type': 'socks',
      'tag': name,
      'server': host,
      'server_port': port,
      'version': '5',
      if (username != null && username.isNotEmpty) 'username': username,
      if (password != null && password.isNotEmpty) 'password': password,
    };
    return ProxyNode.fromOutbound(outbound, rawLink: link);
  }

  static String? _first(List<String> keys, Map<String, String> q) {
    for (final k in keys) {
      final v = q[k];
      if (v != null && v.trim().isNotEmpty) return v.trim();
    }
    return null;
  }

  static String _normalizeMieruLevel(String raw, String prefix) {
    final upper = raw.trim().toUpperCase().replaceAll('-', '_');
    if (upper.isEmpty) return '';
    const off = 'OFF';
    const middle = 'MIDDLE';
    if (upper == 'DEFAULT' || upper == off) return upper == off ? '$prefix$off' : '';
    if (upper.startsWith(prefix)) return upper;
    if (prefix == 'MULTIPLEXING_' && upper == 'MEDIUM') return '$prefix$middle';
    return '$prefix$upper';
  }

  static ProxyNode? _parseWireguard(String link) {
    final uri = Uri.parse(link);
    final q = uri.queryParameters;
    final privateKey = _dec(_first(const ['privatekey', 'private_key', 'privateKey', 'key'], q) ?? uri.userInfo);
    final publicKey = _first(const ['publickey', 'public_key', 'publicKey', 'peer_public_key', 'peer-public-key'], q) ?? '';
    final host = uri.host;
    final port = uri.port;
    if (host.isEmpty || port <= 0 || privateKey.isEmpty || publicKey.isEmpty) return null;
    final name = _fragmentName(uri, '$host:$port');
    final rawAddresses = _first(const ['address', 'ip', 'local_address', 'local-address'], q) ?? '172.16.0.2/32';
    final addresses = <String>[];
    for (final part in rawAddresses.split(',')) {
      final a = part.trim();
      if (a.isEmpty) continue;
      if (a.contains('/')) {
        addresses.add(a);
      } else {
        addresses.add(a.contains(':') ? '$a/128' : '$a/32');
      }
    }
    final out = <String, dynamic>{
      'type': 'wireguard',
      'tag': name,
      'server': host,
      'server_port': port,
      'local_address': addresses.isEmpty ? ['172.16.0.2/32'] : addresses,
      'private_key': privateKey,
      'peer_public_key': publicKey,
    };
    final preShared = _first(const ['presharedkey', 'pre_shared_key', 'pre-shared-key', 'preshared_key'], q);
    if (preShared != null) out['pre_shared_key'] = preShared;
    final mtu = int.tryParse(_first(const ['mtu'], q) ?? '');
    if (mtu != null && mtu > 0) out['mtu'] = mtu;
    final reserved = _first(const ['reserved'], q);
    if (reserved != null) {
      final parsed = reserved
          .split(RegExp(r'[,;-]'))
          .map((e) => int.tryParse(e.trim()))
          .whereType<int>()
          .toList();
      if (parsed.isNotEmpty) out['reserved'] = parsed;
    }
    // AmneziaWG extension fields (ignored by cores without AWG support).
    for (final key in const ['jc', 'jmin', 'jmax', 's1', 's2', 's3', 's4', 'h1', 'h2', 'h3', 'h4']) {
      final raw = _first([key], q);
      final parsed = raw == null ? null : int.tryParse(raw);
      if (parsed != null) out[key] = parsed;
    }
    return ProxyNode.fromOutbound(out, rawLink: link);
  }

  static ProxyNode? _parseMieru(String link) {
    final normalized = link.replaceFirst(RegExp(r'^mierus?://', caseSensitive: false), 'mieru://');
    final uri = Uri.parse(normalized);
    final host = uri.host;
    if (host.isEmpty) return null;
    final user = _dec(uri.userInfo);
    String username;
    String password;
    final sep = user.indexOf(':');
    if (sep > 0) {
      username = user.substring(0, sep);
      password = user.substring(sep + 1);
    } else {
      final decoded = _tryBase64(user);
      if (decoded == null) return null;
      final inner = decoded.indexOf(':');
      if (inner <= 0) return null;
      username = decoded.substring(0, inner);
      password = decoded.substring(inner + 1);
    }
    if (username.isEmpty || password.isEmpty) return null;

    final qa = uri.queryParametersAll;
    final ports = qa['port'] ?? const <String>[];
    final protocols = qa['protocol'] ?? const <String>[];
    final bindings = <Map<String, dynamic>>[];
    for (var i = 0; i < ports.length; i++) {
      final p = ports[i].trim();
      if (p.isEmpty) continue;
      final protoRaw = i < protocols.length ? protocols[i] : (protocols.isNotEmpty ? protocols.last : 'TCP');
      final protocol = protoRaw.trim().toUpperCase() == 'UDP' ? 'UDP' : 'TCP';
      if (p.contains('-')) {
        bindings.add({'protocol': protocol, 'portRange': p});
      } else {
        final pn = int.tryParse(p);
        if (pn != null && pn > 0) bindings.add({'protocol': protocol, 'port': pn});
      }
    }
    var port = uri.port;
    if (bindings.isEmpty && port > 0) {
      bindings.add({'protocol': 'TCP', 'port': port});
    }
    if (bindings.isEmpty) return null;
    if (port <= 0) {
      final first = bindings.first;
      port = (first['port'] as int?) ?? int.tryParse(first['portRange'].toString().split('-').first) ?? 0;
    }
    if (port <= 0) return null;
    final name = _fragmentName(uri, '$host:$port');
    final q = uri.queryParameters;
    final out = <String, dynamic>{
      'type': 'mieru',
      'tag': name,
      'server': host,
      'server_port': port,
      'portBindings': bindings,
      'username': username,
      'password': password,
    };
    final muxRaw = _first(const ['multiplexing'], q);
    if (muxRaw != null) {
      final mux = _normalizeMieruLevel(muxRaw, 'MULTIPLEXING_');
      if (mux.isNotEmpty) out['multiplexing'] = mux;
    }
    final hsRaw = _first(const ['handshake-mode', 'handshake_mode', 'handshakeMode'], q);
    if (hsRaw != null) {
      final hs = _normalizeMieruLevel(hsRaw, 'HANDSHAKE_');
      if (hs.isNotEmpty) out['handshake_mode'] = hs;
    }
    return ProxyNode.fromOutbound(out, rawLink: link);
  }

  static ProxyNode? _parseJuicity(String link) {
    final uri = Uri.parse(link);
    final userInfo = _dec(uri.userInfo);
    final sep = userInfo.indexOf(':');
    if (sep <= 0) return null;
    final uuid = userInfo.substring(0, sep);
    final password = userInfo.substring(sep + 1);
    final host = uri.host;
    final port = uri.port;
    if (host.isEmpty || port <= 0) return null;
    final q = uri.queryParameters;
    final name = _fragmentName(uri, '$host:$port');
    final out = <String, dynamic>{
      'type': 'juicity',
      'tag': name,
      'server': host,
      'server_port': port,
      'uuid': uuid,
      'password': password,
    };
    final cc = _first(const ['congestion_control', 'congestion-control', 'congestion_controller'], q);
    if (cc != null) out['congestion_control'] = cc;
    if (_flag(_first(const ['underlay'], q))) out['underlay'] = true;
    final pin = _first(const ['pinned_certchain_sha256', 'pinned-certchain-sha256'], q);
    final pins = pin
            ?.split(',')
            .map((e) => e.trim())
            .where((e) => e.isNotEmpty)
            .toList() ??
        const <String>[];
    if (pins.isNotEmpty) out['pinned_certchain_sha256'] = pins;
    final tls = _buildTls(
      security: 'tls',
      server: host,
      sni: q['sni'] ?? q['peer'] ?? q['server_name'],
      fp: q['fp'],
      alpn: q['alpn'],
      insecure: _flag(q['allow_insecure']) || _flag(q['insecure']) || _flag(q['allowInsecure']),
    );
    if (tls != null) {
      // A pinned certificate chain keeps the connection secure even when the
      // link also carries allow_insecure=1 (hiddify-core behavior).
      if (pins.isNotEmpty) tls.remove('insecure');
      out['tls'] = tls;
    }
    return ProxyNode.fromOutbound(out, rawLink: link);
  }

  static ProxyNode? _parseTrustTunnel(String link) {
    final uri = Uri.parse(link);
    final scheme = uri.scheme.toLowerCase();
    final looksLikeTlv = scheme == 'tt' || (uri.host.isEmpty && uri.query.isNotEmpty);
    if (looksLikeTlv) {
      final payload = uri.hasQuery ? uri.query : uri.path.replaceFirst(RegExp(r'^/+'), '');
      final clean = payload.split('&').first;
      final bytes = _decodeBase64Bytes(clean);
      if (bytes == null || bytes.isEmpty) return null;
      final fields = _parseTtTlv(bytes);
      if (fields == null) return null;
      final addresses = fields['addresses'] as List<String>? ?? const [];
      if (addresses.isEmpty) return null;
      final hp = _splitHostPort(addresses.first);
      if (hp == null) return null;
      final hostname = (fields['hostname'] as String?)?.trim();
      final username = (fields['username'] as String?) ?? '';
      final password = (fields['password'] as String?) ?? '';
      if (username.isEmpty || password.isEmpty) return null;
      final sni = (fields['custom_sni'] as String?)?.trim();
      final name = (fields['name'] as String?)?.trim();
      final http3 = fields['http3'] == true;
      final tls = <String, dynamic>{
        'enabled': true,
        'server_name': (sni != null && sni.isNotEmpty) ? sni : (hostname?.isNotEmpty == true ? hostname : hp.$1),
        if (fields['skip_verification'] == true) 'insecure': true,
        if (!http3) 'utls': {'enabled': true, 'fingerprint': 'chrome'},
      };
      final out = <String, dynamic>{
        'type': 'trusttunnel',
        'tag': (name != null && name.isNotEmpty) ? name : '${hostname ?? hp.$1}:${hp.$2}',
        'server': hp.$1,
        'server_port': hp.$2,
        'username': username,
        'password': password,
        'quic': http3,
        'tls': tls,
      };
      if (fields['has_ipv6'] == false) {
        out['domain_resolver'] = {'strategy': 'ipv4_only'};
      }
      return ProxyNode.fromOutbound(out, rawLink: link);
    }
    // URL-style fallback: trusttunnel://user:pass@host:port?sni=...
    final userInfo = _dec(uri.userInfo);
    final sep = userInfo.indexOf(':');
    if (sep <= 0 || uri.host.isEmpty || uri.port <= 0) return null;
    final username = userInfo.substring(0, sep);
    final password = userInfo.substring(sep + 1);
    final q = uri.queryParameters;
    final host = uri.host;
    final port = uri.port;
    final name = _fragmentName(uri, '$host:$port');
    final protocol = (_first(const ['protocol', 'upstream_protocol', 'upstream-protocol'], q) ?? 'http2').toLowerCase();
    final http3 = _flag(q['quic']) || protocol == 'http3' || protocol == 'h3';
    final tls = _buildTls(
      security: 'tls',
      server: host,
      sni: q['sni'] ?? q['server_name'] ?? host,
      fp: q['fp'],
      alpn: q['alpn'],
      insecure: _flag(q['insecure']) || _flag(q['skip_verification']) || _flag(q['allow_insecure']),
    );
    if (tls != null && http3) {
      tls.remove('utls');
    }
    final out = <String, dynamic>{
      'type': 'trusttunnel',
      'tag': name,
      'server': host,
      'server_port': port,
      'username': username,
      'password': password,
      'quic': http3,
      'tls': tls ?? {'enabled': true, 'server_name': host},
    };
    return ProxyNode.fromOutbound(out, rawLink: link);
  }

  static ProxyNode? _parseHttpProxy(String link, List<String> warnings) {
    final uri = Uri.parse(link);
    final host = uri.host;
    final port = uri.port;
    if (host.isEmpty || port <= 0) return null;
    if (uri.path.isNotEmpty && uri.path != '/') {
      warnings.add('skipped web URL: $host');
      return null;
    }
    final isHttps = uri.scheme.toLowerCase() == 'https';
    // Bare `http(s)://example.com` links without credentials or an explicit
    // port are websites, not proxy nodes. Dart's Uri drops default ports
    // (:443 / :80), so detect an explicit port from the raw authority.
    final schemeEnd = link.indexOf('://');
    final authority = (schemeEnd >= 0 ? link.substring(schemeEnd + 3) : link).split(RegExp(r'[/?#]')).first;
    final hasExplicitPort = authority.lastIndexOf(':') > authority.lastIndexOf(']');
    final looksLikeWebsite = uri.userInfo.isEmpty && !hasExplicitPort;
    if (looksLikeWebsite) {
      warnings.add('skipped web URL: $host');
      return null;
    }
    final name = _fragmentName(uri, '$host:$port');
    final out = <String, dynamic>{
      'type': 'http',
      'tag': name,
      'server': host,
      'server_port': port,
    };
    if (uri.userInfo.isNotEmpty) {
      final decoded = _dec(uri.userInfo);
      final sep = decoded.indexOf(':');
      if (sep >= 0) {
        final u = decoded.substring(0, sep);
        final pw = decoded.substring(sep + 1);
        if (u.isNotEmpty) out['username'] = u;
        if (pw.isNotEmpty) out['password'] = pw;
      } else if (decoded.isNotEmpty) {
        out['username'] = decoded;
      }
    }
    if (isHttps) {
      out['tls'] = {'enabled': true, 'server_name': host};
    }
    return ProxyNode.fromOutbound(out, rawLink: link);
  }

  static List<int>? _decodeBase64Bytes(String input) {
    var s = input.trim().replaceAll(RegExp(r'\s+'), '').replaceAll('-', '+').replaceAll('_', '/');
    if (s.isEmpty) return null;
    final pad = (4 - s.length % 4) % 4;
    s = s + ('=' * pad);
    try {
      return base64.decode(s);
    } catch (_) {
      return null;
    }
  }

  static (int, int)? _readTlsVarint(List<int> bytes, int offset) {
    if (offset >= bytes.length) return null;
    final first = bytes[offset];
    final length = 1 << (first >> 6);
    if (offset + length > bytes.length) return null;
    var value = first & 0x3F;
    for (var i = 1; i < length; i++) {
      value = (value << 8) | bytes[offset + i];
    }
    return (value, offset + length);
  }

  static Map<String, dynamic>? _parseTtTlv(List<int> bytes) {
    final fields = <String, dynamic>{};
    final addresses = <String>[];
    var offset = 0;
    String text(List<int> slice) => utf8.decode(slice, allowMalformed: true);
    while (offset < bytes.length) {
      final tagRes = _readTlsVarint(bytes, offset);
      if (tagRes == null) break;
      final tag = tagRes.$1;
      final lenRes = _readTlsVarint(bytes, tagRes.$2);
      if (lenRes == null) break;
      final len = lenRes.$1;
      final start = lenRes.$2;
      if (start + len > bytes.length) break;
      final value = bytes.sublist(start, start + len);
      offset = start + len;
      switch (tag) {
        case 0x01:
          fields['hostname'] = text(value);
        case 0x02:
          addresses.add(text(value));
        case 0x03:
          fields['custom_sni'] = text(value);
        case 0x04:
          fields['has_ipv6'] = value.isNotEmpty && value.first != 0;
        case 0x05:
          fields['username'] = text(value);
        case 0x06:
          fields['password'] = text(value);
        case 0x07:
          fields['skip_verification'] = value.isNotEmpty && value.first != 0;
        case 0x08:
          // DER certificate chain is intentionally skipped by the share-link parser.
          break;
        case 0x09:
          fields['http3'] = value.isNotEmpty && value.last == 2;
        case 0x0A:
          fields['anti_dpi'] = value.isNotEmpty && value.first != 0;
        case 0x0B:
          fields['client_random_prefix'] = text(value);
        case 0x0C:
          fields['name'] = text(value);
        case 0x0E:
          fields['subscription_url'] = text(value);
      }
    }
    fields['addresses'] = addresses;
    return fields;
  }

  // ---------------------------------------------------------------------------
  // Shared helpers
  // ---------------------------------------------------------------------------

  static Map<String, dynamic>? _buildTls({
    required String security,
    required String server,
    String? sni,
    String? fp,
    String? pbk,
    String? sid,
    String? spx,
    String? alpn,
    bool insecure = false,
  }) {
    final sec = security.toLowerCase();
    if (sec != 'tls' && sec != 'reality' && sec != 'xtls') return null;
    final serverName = (sni != null && sni.isNotEmpty) ? sni : server;
    final tls = <String, dynamic>{'enabled': true, 'server_name': serverName};
    if (insecure) tls['insecure'] = true;
    if (alpn != null && alpn.isNotEmpty) {
      tls['alpn'] = alpn.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
    }
    final fingerprint = (fp != null && fp.isNotEmpty) ? fp : null;
    if (sec == 'reality' && pbk != null && pbk.isNotEmpty) {
      tls['reality'] = {
        'enabled': true,
        'public_key': pbk,
        'short_id': sid ?? '',
        if (spx != null && spx.isNotEmpty) 'spx': spx,
      };
      tls['utls'] = {'enabled': true, 'fingerprint': fingerprint ?? 'chrome'};
    } else if (fingerprint != null) {
      tls['utls'] = {'enabled': true, 'fingerprint': fingerprint};
    }
    return tls;
  }

  static Map<String, dynamic>? _buildTransport({
    String? type,
    String? host,
    String? path,
    String? serviceName,
    String? mode,
    String? extra,
    String? headerType,
    String? earlyData,
    String? earlyDataHeader,
  }) {
    final t = (type ?? 'tcp').toLowerCase();
    final p = (path != null && path.isNotEmpty) ? path : '/';
    switch (t) {
      case 'ws':
      case 'websocket':
        final m = <String, dynamic>{'type': 'ws', 'path': p};
        if (host != null && host.isNotEmpty) {
          m['headers'] = {'Host': host};
        }
        final ed = int.tryParse(earlyData ?? '');
        if (ed != null && ed > 0) {
          m['max_early_data'] = ed;
          m['early_data_header_name'] = (earlyDataHeader != null && earlyDataHeader.isNotEmpty)
              ? earlyDataHeader
              : 'Sec-WebSocket-Protocol';
        }
        return m;
      case 'grpc':
      case 'gun':
        final service = (serviceName != null && serviceName.isNotEmpty) ? serviceName : (path == '/' ? '' : p);
        return <String, dynamic>{'type': 'grpc', 'service_name': service};
      case 'http':
      case 'h2':
        final m = <String, dynamic>{'type': 'http', 'path': p};
        if (host != null && host.isNotEmpty) {
          m['host'] = host.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
        }
        return m;
      case 'httpupgrade':
        final m = <String, dynamic>{'type': 'httpupgrade', 'path': p};
        if (host != null && host.isNotEmpty) m['host'] = host;
        return m;
      case 'xhttp':
      case 'splithttp':
        final effectiveMode = (mode == null || mode.isEmpty) ? _extraXhttpMode(extra) : mode;
        return _buildXhttpTransport(host: host, path: p, mode: effectiveMode, extra: extra);
      case 'kcp':
      case 'mkcp':
        final m = <String, dynamic>{'type': 'kcp'};
        if (headerType != null && headerType.isNotEmpty) m['header_type'] = headerType;
        if (path != null && path.isNotEmpty && path != '/') m['seed'] = path;
        return m;
      case 'tcp':
      case 'raw':
      default:
        return null;
    }
  }

  static Map<String, dynamic> _buildXhttpTransport({
    String? host,
    required String path,
    String? mode,
    String? extra,
  }) {
    const allowedModes = {'auto', 'packet-up', 'stream-up', 'stream-one'};
    var resolvedMode = (mode ?? '').toLowerCase();
    if (!allowedModes.contains(resolvedMode)) resolvedMode = 'auto';
    final m = <String, dynamic>{'type': 'xhttp', 'path': path, 'mode': resolvedMode};
    if (host != null && host.isNotEmpty) m['host'] = host;
    if (extra != null && extra.isNotEmpty) {
      try {
        final decoded = jsonDecode(extra);
        if (decoded is Map) {
          decoded.forEach((key, value) {
            final k = key.toString();
            if (k == 'headers' && value is Map) {
              final headers = <String, String>{};
              value.forEach((hk, hv) {
                if (hk.toString().toLowerCase() == 'host') return;
                headers[hk.toString()] = hv.toString();
              });
              if (headers.isNotEmpty) m['headers'] = headers;
            } else if (k == 'mode' || k == 'path' || k == 'host' || k == 'extra') {
              // host/path/mode already resolved from top-level query parameters.
            } else {
              m[k] = value;
            }
          });
        }
      } catch (_) {
        // Malformed extra parameter is ignored; core defaults still apply.
      }
    }
    return m;
  }

  static String? _extraXhttpMode(String? extra) {
    if (extra == null || extra.isEmpty) return null;
    try {
      final decoded = jsonDecode(extra);
      if (decoded is Map && decoded['mode'] != null) return decoded['mode'].toString();
    } catch (_) {}
    return null;
  }

  static bool _flag(Object? value) {
    if (value == null) return false;
    final s = value.toString().toLowerCase();
    return s == '1' || s == 'true' || s == 'yes';
  }

  static String _dec(String value) {
    if (value.isEmpty) return value;
    try {
      return Uri.decodeComponent(value);
    } catch (_) {
      return value;
    }
  }

  static String _fragmentName(Uri uri, String fallback) {
    if (uri.fragment.isEmpty) return fallback;
    final decoded = _dec(uri.fragment).trim();
    return decoded.isEmpty ? fallback : decoded;
  }

  static (String, int)? _splitHostPort(String input) {
    final s = input.trim();
    if (s.startsWith('[')) {
      final end = s.indexOf(']');
      if (end < 0) return null;
      final host = s.substring(1, end);
      final rest = s.substring(end + 1);
      if (!rest.startsWith(':')) return null;
      final port = int.tryParse(rest.substring(1));
      if (port == null) return null;
      return (host, port);
    }
    final colon = s.lastIndexOf(':');
    if (colon < 0) return null;
    final port = int.tryParse(s.substring(colon + 1));
    if (port == null) return null;
    return (s.substring(0, colon), port);
  }

  static bool _looksLikeBase64(String input) {
    final cleaned = input.replaceAll(RegExp(r'\s+'), '');
    if (cleaned.length < 16) return false;
    return RegExp(r'^[A-Za-z0-9+/=_-]+$').hasMatch(cleaned);
  }

  static bool _looksLikeClashYaml(String text) {
    if (RegExp(r'^\s*(proxies|proxy-providers)\s*:', multiLine: true).hasMatch(text)) {
      return true;
    }
    // Bare YAML list returned by some Clash proxy providers (e.g. "- name: HK\n  type: ss").
    if (RegExp(r'^\s*-\s*\{.*["\x27]?type["\x27]?\s*:', multiLine: true).hasMatch(text)) {
      return true;
    }
    if (RegExp(r'^\s*-\s+name\s*:', multiLine: true).hasMatch(text) &&
        RegExp(r'^\s*type\s*:', multiLine: true).hasMatch(text)) {
      return true;
    }
    return false;
  }

  static int _asInt(Object? value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value.trim()) ?? 0;
    return 0;
  }

  static String? _tryBase64(String input) {
    var s = input.replaceAll(RegExp(r'\s+'), '').replaceAll('-', '+').replaceAll('_', '/');
    if (s.isEmpty) return null;
    final mod = s.length % 4;
    if (mod == 1) return null;
    if (mod > 0) s = s.padRight(s.length + (4 - mod), '=');
    try {
      return utf8.decode(base64.decode(s), allowMalformed: true);
    } catch (_) {
      return null;
    }
  }

  // ---------------------------------------------------------------------------
  // Clash / Mihomo YAML (including proxy-providers)
  // ---------------------------------------------------------------------------

  static Object? _plain(Object? value) {
    if (value is YamlMap) {
      final map = <String, dynamic>{};
      value.forEach((k, v) => map[k.toString()] = _plain(v));
      return map;
    }
    if (value is YamlList) return value.map(_plain).toList();
    return value;
  }

  static ParseResult? _tryClashYaml(String text, List<String> warnings) {
    try {
      final doc = _plain(loadYaml(text));
      final nodes = <ProxyNode>[];
      final providerRefs = <ProviderRef>[];
      var isProviderFormat = false;

      void addClashList(List<dynamic> list, {String prefix = '', String suffix = ''}) {
        for (final item in list) {
          if (item is! Map) continue;
          final map = Map<String, dynamic>.from(item);
          try {
            final outbound = _clashProxyToOutbound(map, warnings);
            if (outbound == null) continue;
            var node = ProxyNode.fromOutbound(outbound);
            if (prefix.isNotEmpty || suffix.isNotEmpty) {
              node = node.withName('$prefix${node.name}$suffix');
            }
            nodes.add(node);
          } catch (e) {
            warnings.add('skipped proxy "${map['name']}": $e');
          }
        }
      }

      if (doc is List) {
        isProviderFormat = true;
        addClashList(doc);
        return ParseResult(nodes, warnings, SubscriptionFormat.clashProvider, providerRefs);
      }

      if (doc is! Map) return null;

      final proxies = doc['proxies'];
      if (proxies is List) {
        addClashList(proxies);
      }

      final providers = doc['proxy-providers'];
      if (providers is Map) {
        isProviderFormat = true;
        providers.forEach((rawKey, rawVal) {
          if (rawVal is! Map) return;
          final key = rawKey.toString();
          final pMap = Map<String, dynamic>.from(rawVal);
          final override = pMap['override'];
          final prefix = override is Map ? (override['additional-prefix'] ?? '').toString() : '';
          final suffix = override is Map ? (override['additional-suffix'] ?? '').toString() : '';

          // Inline provider payload list (Mihomo supports `type: inline` with `payload:`).
          final inlinePayload = pMap['payload'];
          if (inlinePayload is List) {
            addClashList(inlinePayload, prefix: prefix, suffix: suffix);
          } else if (inlinePayload is String && inlinePayload.trim().isNotEmpty) {
            final nested = _parseInternal(inlinePayload, depth: 1);
            for (final n in nested.nodes) {
              nodes.add((prefix.isNotEmpty || suffix.isNotEmpty) ? n.withName('$prefix${n.name}$suffix') : n);
            }
            warnings.addAll(nested.warnings);
          }

          // Remote HTTP/HTTPS provider reference.
          final url = (pMap['url'] ?? '').toString().trim();
          final uri = Uri.tryParse(url);
          if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
            providerRefs.add(ProviderRef(name: key, url: url, prefix: prefix, suffix: suffix));
          }
        });
      }

      final hasFullClashKeys = doc.containsKey('proxy-groups') ||
          doc.containsKey('rules') ||
          doc.containsKey('mode') ||
          doc.containsKey('mixed-port') ||
          doc.containsKey('port');
      final format = isProviderFormat
          ? SubscriptionFormat.clashProvider
          : (hasFullClashKeys ? SubscriptionFormat.clash : SubscriptionFormat.clashProvider);

      final groups = <ClashGroupSpec>[];
      final rawGroups = doc['proxy-groups'];
      if (rawGroups is List) {
        for (final raw in rawGroups) {
          if (raw is! Map) continue;
          final map = Map<String, dynamic>.from(raw);
          final name = (map['name'] ?? '').toString().trim();
          if (name.isEmpty) continue;
          final type = (map['type'] ?? 'select').toString().toLowerCase();
          final members = (map['proxies'] as List?)?.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList() ?? const <String>[];
          final tolRaw = map['tolerance'];
          final tolerance = tolRaw is num ? tolRaw.toInt() : int.tryParse('$tolRaw');
          groups.add(ClashGroupSpec(
            name: name,
            type: type,
            proxies: members,
            url: (map['url'] ?? '').toString(),
            interval: map['interval']?.toString(),
            tolerance: tolerance,
          ));
        }
      }
      final rules = <ClashRuleSpec>[];
      final rawRules = doc['rules'];
      if (rawRules is List) {
        for (final raw in rawRules) {
          final line = raw?.toString().trim() ?? '';
          if (line.isEmpty) continue;
          final parts = line.split(',').map((e) => e.trim()).toList();
          if (parts.isEmpty) continue;
          final type = parts[0].toUpperCase();
          if (type == 'MATCH') {
            if (parts.length >= 2) rules.add(ClashRuleSpec(type: type, payload: '', target: parts[1]));
            continue;
          }
          if (parts.length >= 3) {
            rules.add(ClashRuleSpec(type: type, payload: parts[1], target: parts[2]));
          }
        }
      }
      final profile = (groups.isNotEmpty || rules.isNotEmpty)
          ? ClashProfileSpec(groups: groups, rules: rules)
          : null;
      return ParseResult(nodes, warnings, format, providerRefs, false, profile);
    } catch (e) {
      warnings.add('failed to parse Clash YAML: $e');
      return null;
    }
  }

  static Map<String, dynamic>? _clashProxyToOutbound(Map<String, dynamic> p, List<String> warnings) {
    final rawType = (p['type'] ?? '').toString().toLowerCase();
    final server = (p['server'] ?? '').toString();
    final port = _asInt(p['port']);
    final name = (p['name'] ?? '$server:$port').toString();
    if (server.isEmpty || port <= 0) return null;

    switch (rawType) {
      case 'ss':
      case 'shadowsocks':
        final out = <String, dynamic>{
          'type': 'shadowsocks',
          'tag': name,
          'server': server,
          'server_port': port,
          'method': (p['cipher'] ?? 'aes-128-gcm').toString(),
          'password': (p['password'] ?? '').toString(),
        };
        final plugin = (p['plugin'] ?? '').toString();
        final opts = p['plugin-opts'];
        if (plugin == 'obfs' && opts is Map) {
          out['plugin'] = 'obfs-local';
          final parts = <String>['obfs=${opts['mode'] ?? 'http'}'];
          if (opts['host'] != null) parts.add('obfs-host=${opts['host']}');
          out['plugin_opts'] = parts.join(';');
        } else if (plugin == 'v2ray-plugin' && opts is Map) {
          out['plugin'] = 'v2ray-plugin';
          final parts = <String>['mode=${opts['mode'] ?? 'websocket'}'];
          if (opts['host'] != null) parts.add('host=${opts['host']}');
          if (opts['path'] != null) parts.add('path=${opts['path']}');
          if (opts['tls'] == true) parts.add('tls');
          if (opts['mux'] == true) parts.add('mux=1');
          out['plugin_opts'] = parts.join(';');
        } else if (plugin.isNotEmpty) {
          out['plugin'] = plugin;
          if (opts is Map && opts.isNotEmpty) {
            out['plugin_opts'] = opts.entries.map((e) => '${e.key}=${e.value}').join(';');
          }
        }
        return out;
      case 'vmess': {
        final out = <String, dynamic>{
          'type': 'vmess',
          'tag': name,
          'server': server,
          'server_port': port,
          'uuid': (p['uuid'] ?? '').toString(),
          'security': (p['cipher'] ?? 'auto').toString(),
          'alter_id': (p['alterId'] as num?)?.toInt() ?? (p['alter-id'] as num?)?.toInt() ?? 0,
          'packet_encoding': (p['packet-encoding'] ?? 'xudp').toString(),
        };
        final tls = _clashTls(p, server: server, defaultTls: false);
        if (tls != null) out['tls'] = tls;
        final transport = _clashTransport(p, warnings);
        if (transport != null) out['transport'] = transport;
        return out;
      }
      case 'vless': {
        final out = <String, dynamic>{
          'type': 'vless',
          'tag': name,
          'server': server,
          'server_port': port,
          'uuid': (p['uuid'] ?? '').toString(),
          'packet_encoding': (p['packet-encoding'] ?? 'xudp').toString(),
        };
        if (p['flow'] != null && p['flow'].toString().isNotEmpty) out['flow'] = p['flow'].toString();
        if (p['encryption'] != null &&
            p['encryption'].toString().isNotEmpty &&
            p['encryption'].toString() != 'none') {
          out['encryption'] = p['encryption'].toString();
        }
        final tls = _clashTls(p, server: server, defaultTls: false);
        if (tls != null) out['tls'] = tls;
        final transport = _clashTransport(p, warnings);
        if (transport != null) out['transport'] = transport;
        return out;
      }
      case 'trojan': {
        final out = <String, dynamic>{
          'type': 'trojan',
          'tag': name,
          'server': server,
          'server_port': port,
          'password': (p['password'] ?? '').toString(),
        };
        final tls = _clashTls(p, server: server, defaultTls: true);
        if (tls != null) out['tls'] = tls;
        final transport = _clashTransport(p, warnings);
        if (transport != null) out['transport'] = transport;
        return out;
      }
      case 'hysteria2':
      case 'hy2': {
        final out = <String, dynamic>{
          'type': 'hysteria2',
          'tag': name,
          'server': server,
          'server_port': port,
          'password': (p['password'] ?? p['auth'] ?? '').toString(),
        };
        final tls = _clashTls(p, server: server, defaultTls: true);
        if (tls != null) out['tls'] = tls;
        final obfs = p['obfs'];
        if (obfs != null && obfs.toString().isNotEmpty && obfs.toString() != 'none') {
          out['obfs'] = {
            'type': obfs.toString(),
            if (p['obfs-password'] != null) 'password': p['obfs-password'].toString(),
          };
        }
        return out;
      }
      case 'tuic': {
        final out = <String, dynamic>{
          'type': 'tuic',
          'tag': name,
          'server': server,
          'server_port': port,
          'uuid': (p['uuid'] ?? '').toString(),
          'password': (p['password'] ?? '').toString(),
        };
        final cc = p['congestion-controller'] ?? p['congestion_control'];
        if (cc != null && cc.toString().isNotEmpty) out['congestion_control'] = cc.toString();
        final udpMode = p['udp-relay-mode'] ?? p['udp_relay_mode'];
        if (udpMode != null && udpMode.toString().isNotEmpty) out['udp_relay_mode'] = udpMode.toString();
        if (p['reduce-rtt'] == true) out['zero_rtt_handshake'] = true;
        final tls = _clashTls(p, server: server, defaultTls: true);
        if (tls != null) out['tls'] = tls;
        return out;
      }
      case 'anytls': {
        final out = <String, dynamic>{
          'type': 'anytls',
          'tag': name,
          'server': server,
          'server_port': port,
          'password': (p['password'] ?? '').toString(),
        };
        final tls = _clashTls(p, server: server, defaultTls: true);
        if (tls != null) out['tls'] = tls;
        return out;
      }
      case 'wireguard': {
        final ip = p['ip'];
        final ipv6 = p['ipv6'];
        final addresses = <String>[];
        if (ip != null) {
          addresses.addAll(ip.toString().split(',').map((e) => e.trim()).where((e) => e.isNotEmpty));
        }
        if (ipv6 != null) {
          addresses.addAll(ipv6.toString().split(',').map((e) => e.trim()).where((e) => e.isNotEmpty));
        }
        for (var i = 0; i < addresses.length; i++) {
          if (!addresses[i].contains('/')) {
            addresses[i] = addresses[i].contains(':') ? '${addresses[i]}/128' : '${addresses[i]}/32';
          }
        }
        final out = <String, dynamic>{
          'type': 'wireguard',
          'tag': name,
          'server': server,
          'server_port': port,
          'local_address': addresses.isEmpty ? ['172.16.0.2/32'] : addresses,
          'private_key': (p['private-key'] ?? '').toString(),
          'peer_public_key': (p['public-key'] ?? '').toString(),
        };
        if (p['pre-shared-key'] != null && p['pre-shared-key'].toString().isNotEmpty) {
          out['pre_shared_key'] = p['pre-shared-key'].toString();
        }
        if (p['mtu'] != null) out['mtu'] = (p['mtu'] as num).toInt();
        if (p['reserved'] is List) {
          out['reserved'] = (p['reserved'] as List).map((e) => (e as num).toInt()).toList();
        }
        return out;
      }
      case 'socks5':
      case 'socks': {
        final out = <String, dynamic>{
          'type': 'socks',
          'tag': name,
          'server': server,
          'server_port': port,
          'version': '5',
        };
        if (p['username'] != null) out['username'] = p['username'].toString();
        if (p['password'] != null) out['password'] = p['password'].toString();
        final tls = _clashTls(p, server: server, defaultTls: false);
        if (tls != null) out['tls'] = tls;
        return out;
      }
      case 'http': {
        final out = <String, dynamic>{
          'type': 'http',
          'tag': name,
          'server': server,
          'server_port': port,
        };
        if (p['username'] != null) out['username'] = p['username'].toString();
        if (p['password'] != null) out['password'] = p['password'].toString();
        final tls = _clashTls(p, server: server, defaultTls: false);
        if (tls != null) out['tls'] = tls;
        return out;
      }
      case 'hysteria':
        warnings.add('skipped "$name": Hysteria v1 is not supported');
        return null;
      case 'mieru': {
        final transport = (p['transport'] ?? 'TCP').toString().toUpperCase() == 'UDP' ? 'UDP' : 'TCP';
        final bindings = <Map<String, dynamic>>[];
        final portRange = p['port-range']?.toString().trim() ?? '';
        if (portRange.isNotEmpty) {
          bindings.add({'protocol': transport, 'portRange': portRange});
        } else {
          bindings.add({'protocol': transport, 'port': port});
        }
        final out = <String, dynamic>{
          'type': 'mieru',
          'tag': name,
          'server': server,
          'server_port': port,
          'portBindings': bindings,
          'username': (p['username'] ?? '').toString(),
          'password': (p['password'] ?? '').toString(),
        };
        final muxRaw = (p['multiplexing'] ?? '').toString().trim();
        if (muxRaw.isNotEmpty) {
          final mux = _normalizeMieruLevel(muxRaw, 'MULTIPLEXING_');
          if (mux.isNotEmpty) out['multiplexing'] = mux;
        }
        final hsRaw = (p['handshake-mode'] ?? p['handshake_mode'] ?? '').toString().trim();
        if (hsRaw.isNotEmpty) {
          final hs = _normalizeMieruLevel(hsRaw, 'HANDSHAKE_');
          if (hs.isNotEmpty) out['handshake_mode'] = hs;
        }
        return out;
      }
      case 'juicity': {
        final out = <String, dynamic>{
          'type': 'juicity',
          'tag': name,
          'server': server,
          'server_port': port,
          'uuid': (p['uuid'] ?? '').toString(),
          'password': (p['password'] ?? '').toString(),
        };
        final cc = p['congestion-controller'] ?? p['congestion_control'];
        if (cc != null && cc.toString().isNotEmpty) out['congestion_control'] = cc.toString();
        final pin = p['pinned-certchain-sha256'] ?? p['pinned_certchain_sha256'];
        if (pin is List && pin.isNotEmpty) {
          out['pinned_certchain_sha256'] = pin.map((e) => e.toString()).toList();
        } else if (pin != null && pin.toString().isNotEmpty) {
          out['pinned_certchain_sha256'] = pin.toString().split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
        }
        final tls = _clashTls(p, server: server, defaultTls: true);
        if (tls != null) {
          if (out['pinned_certchain_sha256'] != null) tls.remove('insecure');
          out['tls'] = tls;
        }
        return out;
      }
      case 'trusttunnel': {
        final out = <String, dynamic>{
          'type': 'trusttunnel',
          'tag': name,
          'server': server,
          'server_port': port,
          'username': (p['username'] ?? '').toString(),
          'password': (p['password'] ?? '').toString(),
        };
        final protocol = (p['protocol'] ?? p['upstream-protocol'] ?? 'http2').toString().toLowerCase();
        final http3 = p['quic'] == true || protocol == 'http3' || protocol == 'h3';
        out['quic'] = http3;
        final tls = _clashTls(p, server: server, defaultTls: true) ?? {'enabled': true, 'server_name': server};
        if (http3) tls.remove('utls');
        out['tls'] = tls;
        return out;
      }
      case 'snell':
      case 'ssh':
        warnings.add('skipped "$name": $rawType import is not implemented yet');
        return null;
      default:
        warnings.add('skipped "$name": unsupported proxy type $rawType');
        return null;
    }
  }

  static Map<String, dynamic>? _clashTls(Map<String, dynamic> p, {required String server, required bool defaultTls}) {
    final ro = p['reality-opts'];
    final hasReality = ro is Map && (ro['public-key'] != null || ro['public_key'] != null);
    final tlsOn = p['tls'] == true || defaultTls || hasReality;
    if (!tlsOn) return null;
    final sni = (p['servername'] ?? p['sni'] ?? server).toString();
    final tls = <String, dynamic>{'enabled': true, 'server_name': sni};
    if (p['skip-cert-verify'] == true) tls['insecure'] = true;
    final alpn = p['alpn'];
    if (alpn is List && alpn.isNotEmpty) tls['alpn'] = alpn.map((e) => e.toString()).toList();
    final fp = (p['client-fingerprint'] ?? p['fingerprint'])?.toString();
    if (hasReality) {
      tls['reality'] = {
        'enabled': true,
        'public_key': (ro['public-key'] ?? ro['public_key']).toString(),
        'short_id': (ro['short-id'] ?? ro['short_id'] ?? '').toString(),
      };
      tls['utls'] = {'enabled': true, 'fingerprint': (fp != null && fp.isNotEmpty) ? fp : 'chrome'};
    } else if (fp != null && fp.isNotEmpty) {
      tls['utls'] = {'enabled': true, 'fingerprint': fp};
    }
    return tls;
  }

  static Map<String, dynamic>? _clashTransport(Map<String, dynamic> p, List<String> warnings) {
    final network = (p['network'] ?? 'tcp').toString().toLowerCase();
    switch (network) {
      case 'ws': {
        final opts = p['ws-opts'];
        final m = <String, dynamic>{'type': 'ws', 'path': '/'};
        if (opts is Map) {
          if (opts['path'] != null) m['path'] = opts['path'].toString();
          final headers = opts['headers'];
          if (headers is Map && headers.isNotEmpty) {
            final h = <String, String>{};
            headers.forEach((k, v) => h[k.toString()] = v.toString());
            m['headers'] = h;
          }
          final ed = (opts['max-early-data'] as num?)?.toInt();
          if (ed != null && ed > 0) {
            m['max_early_data'] = ed;
            final hn = opts['early-data-header-name'];
            if (hn != null && hn.toString().isNotEmpty) m['early_data_header_name'] = hn.toString();
          }
        }
        return m;
      }
      case 'grpc': {
        final opts = p['grpc-opts'];
        final service = opts is Map ? (opts['grpc-service-name'] ?? '').toString() : '';
        return <String, dynamic>{'type': 'grpc', 'service_name': service};
      }
      case 'h2': {
        final opts = p['h2-opts'];
        final m = <String, dynamic>{'type': 'http', 'path': '/'};
        if (opts is Map) {
          if (opts['path'] != null) m['path'] = opts['path'].toString();
          final host = opts['host'];
          if (host is List) {
            m['host'] = host.map((e) => e.toString()).toList();
          } else if (host != null) {
            m['host'] = [host.toString()];
          }
        }
        return m;
      }
      case 'http': {
        final opts = p['http-opts'];
        final m = <String, dynamic>{'type': 'http', 'path': '/'};
        if (opts is Map) {
          final path = opts['path'];
          if (path is List && path.isNotEmpty) m['path'] = path.first.toString();
          if (path is String && path.isNotEmpty) m['path'] = path;
          final host = opts['host'];
          if (host is List) {
            m['host'] = host.map((e) => e.toString()).toList();
          } else if (host != null) {
            m['host'] = [host.toString()];
          }
        }
        return m;
      }
      case 'httpupgrade': {
        final opts = p['http-upgrade-opts'] ?? p['httpupgrade-opts'];
        final m = <String, dynamic>{'type': 'httpupgrade', 'path': '/'};
        if (opts is Map) {
          if (opts['path'] != null) m['path'] = opts['path'].toString();
          if (opts['host'] != null) m['host'] = opts['host'].toString();
          final headers = opts['headers'];
          if (headers is Map && headers.isNotEmpty) {
            final h = <String, String>{};
            headers.forEach((k, v) => h[k.toString()] = v.toString());
            m['headers'] = h;
          }
        }
        return m;
      }
      case 'xhttp': {
        final opts = p['xhttp-opts'];
        final m = <String, dynamic>{'type': 'xhttp', 'path': '/', 'mode': 'auto'};
        if (opts is Map) {
          if (opts['path'] != null) m['path'] = opts['path'].toString();
          if (opts['host'] != null) m['host'] = opts['host'].toString();
          if (opts['mode'] != null) m['mode'] = opts['mode'].toString();
          final headers = opts['headers'];
          if (headers is Map && headers.isNotEmpty) {
            final h = <String, String>{};
            headers.forEach((k, v) {
              if (k.toString().toLowerCase() == 'host') return;
              h[k.toString()] = v.toString();
            });
            if (h.isNotEmpty) m['headers'] = h;
          }
          final extra = opts['extra'];
          if (extra is Map) {
            extra.forEach((k, v) {
              if (k.toString() != 'headers' && !m.containsKey(k.toString())) m[k.toString()] = v;
            });
          }
        }
        return m;
      }
      case 'kcp':
        warnings.add('KCP transport is experimental in the bundled core');
        return <String, dynamic>{'type': 'kcp'};
      case 'tcp':
      case 'raw':
      default:
        return null;
    }
  }

  // ---------------------------------------------------------------------------
  // Native sing-box JSON (full config, outbounds object/array, single outbound, endpoints, providers)
  // ---------------------------------------------------------------------------

  static ParseResult? _trySingBoxJson(String text, List<String> warnings) {
    try {
      final decoded = jsonDecode(text);
      final nodes = <ProxyNode>[];
      final providerRefs = <ProviderRef>[];

      void addOutbounds(List<dynamic> list) {
        for (final item in list) {
          if (item is! Map) continue;
          final map = Map<String, dynamic>.from(item);
          final type = map['type']?.toString().toLowerCase() ?? '';
          if (!ProxyNode.isNodeOutboundType(type)) continue;
          nodes.add(ProxyNode.fromOutbound(map));
        }
      }

      // Bare JSON array of sing-box outbounds: [{"type": "vless", ...}, ...]
      if (decoded is List) {
        addOutbounds(decoded);
        if (nodes.isEmpty) warnings.add('sing-box outbounds array contains no outbound nodes');
        return ParseResult(nodes, warnings, SubscriptionFormat.singboxOutbounds);
      }

      if (decoded is! Map) return null;
      final root = Map<String, dynamic>.from(decoded);

      final outbounds = root['outbounds'];
      final endpoints = root['endpoints'];
      final providers = root['providers'];
      final hasConfigEnvelope = root.containsKey('inbounds') ||
          root.containsKey('route') ||
          root.containsKey('dns') ||
          root.containsKey('log') ||
          root.containsKey('experimental');

      if (outbounds is List) {
        addOutbounds(outbounds);
      }
      if (endpoints is List) {
        addOutbounds(endpoints);
      }
      if (providers is List) {
        for (final item in providers) {
          if (item is! Map) continue;
          final p = Map<String, dynamic>.from(item);
          final url = (p['url'] ?? p['download_url'] ?? '').toString().trim();
          final uri = Uri.tryParse(url);
          if (uri != null && (uri.scheme == 'http' || uri.scheme == 'https')) {
            providerRefs.add(ProviderRef(
              name: (p['tag'] ?? p['name'] ?? uri.host).toString(),
              url: url,
            ));
          }
        }
      }

      // Single outbound object: {"type": "vless", "server": "...", "server_port": 443, ...}
      if (outbounds == null && endpoints == null && providers == null) {
        final singleType = root['type']?.toString().toLowerCase() ?? '';
        if (ProxyNode.isNodeOutboundType(singleType) && root.containsKey('server')) {
          nodes.add(ProxyNode.fromOutbound(root));
          return ParseResult(nodes, warnings, SubscriptionFormat.singboxOutbounds);
        }
        return null;
      }

      if (nodes.isEmpty && providerRefs.isEmpty) {
        warnings.add('sing-box JSON contains no outbound nodes');
      }
      final format = hasConfigEnvelope ? SubscriptionFormat.singbox : SubscriptionFormat.singboxOutbounds;
      return ParseResult(nodes, warnings, format, providerRefs);
    } catch (e) {
      warnings.add('failed to parse sing-box JSON: $e');
      return null;
    }
  }
}
