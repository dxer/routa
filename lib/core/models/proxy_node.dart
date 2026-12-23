import 'dart:math';

import '../l10n.dart';
final Random _rng = Random();
int _idCounter = 0;

/// Generates a locally unique, sortable identifier without external dependencies.
String newId(String prefix) {
  _idCounter++;
  final micros = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
  final rand = _rng.nextInt(1 << 32).toRadixString(36).padLeft(7, '0');
  return '${prefix}_$micros${_idCounter.toRadixString(36)}$rand';
}

class RegionInfo {
  const RegionInfo(this.code, this.labelZh, this.labelEn);
  final String code;
  final String labelZh;
  final String labelEn;

  String label(bool isZh) {
    final l = L10n.resolve(isZh);
    return switch (code) {
      'hk' => l.region_hk,
      'jp' => l.region_jp,
      'us' => l.region_us,
      'sg' => l.region_sg,
      'tw' => l.region_tw,
      'kr' => l.region_kr,
      'gb' => l.region_gb,
      'de' => l.region_de,
      'fr' => l.region_fr,
      'ca' => l.region_ca,
      'au' => l.region_au,
      'nl' => l.region_nl,
      'ru' => l.region_ru,
      'tr' => l.region_tr,
      'in' => l.region_in,
      _ => l.region_other,
    };
  }
}

/// Regions are derived from node names (emoji, country codes and common aliases).
class Regions {
  static const other = RegionInfo('other', '其他', 'Other');
  static const all = <RegionInfo>[
    RegionInfo('hk', '香港', 'Hong Kong'),
    RegionInfo('jp', '日本', 'Japan'),
    RegionInfo('us', '美国', 'United States'),
    RegionInfo('sg', '新加坡', 'Singapore'),
    RegionInfo('tw', '台湾', 'Taiwan'),
    RegionInfo('kr', '韩国', 'South Korea'),
    RegionInfo('gb', '英国', 'United Kingdom'),
    RegionInfo('de', '德国', 'Germany'),
    RegionInfo('fr', '法国', 'France'),
    RegionInfo('ca', '加拿大', 'Canada'),
    RegionInfo('au', '澳大利亚', 'Australia'),
    RegionInfo('nl', '荷兰', 'Netherlands'),
    RegionInfo('ru', '俄罗斯', 'Russia'),
    RegionInfo('tr', '土耳其', 'Turkey'),
    RegionInfo('in', '印度', 'India'),
    RegionInfo('other', '其他', 'Other'),
  ];

  static final Map<String, RegionInfo> _byCode = {for (final r in all) r.code: r};

  static RegionInfo byCode(String code) => _byCode[code] ?? other;

  static const Map<String, List<String>> _keywords = {
    'hk': ['香港', '港', 'hong kong', 'hongkong', '🇭🇰', ' hk', 'hk ', '(hk)', 'HK'],
    'jp': ['日本', '东京', '大阪', '埼玉', 'japan', 'tokyo', 'osaka', '🇯🇵', ' jp', 'jp '],
    'us': ['美国', '洛杉矶', '圣何塞', '硅谷', '西雅图', '纽约', '芝加哥', '达拉斯', '凤凰城', 'united states', 'america', 'usa', 'los angeles', 'san jose', 'seattle', 'new york', '🇺🇸', ' us', 'us '],
    'sg': ['新加坡', '狮城', 'singapore', '🇸🇬', ' sg', 'sg '],
    'tw': ['台湾', '台北', '新北', '彰化', 'taiwan', 'taipei', '🇹🇼', ' tw', 'tw '],
    'kr': ['韩国', '首尔', '春川', 'korea', 'seoul', '🇰🇷', ' kr', 'kr '],
    'gb': ['英国', '伦敦', 'united kingdom', 'england', 'london', '🇬🇧', ' uk', 'uk '],
    'de': ['德国', '法兰克福', 'germany', 'frankfurt', '🇩🇪', ' de', 'de '],
    'fr': ['法国', '巴黎', 'france', 'paris', '🇫🇷', ' fr', 'fr '],
    'ca': ['加拿大', '多伦多', '温哥华', 'canada', 'toronto', 'vancouver', '🇨🇦'],
    'au': ['澳大利亚', '澳洲', '悉尼', 'australia', 'sydney', '🇦🇺'],
    'nl': ['荷兰', '阿姆斯特丹', 'netherlands', 'amsterdam', '🇳🇱'],
    'ru': ['俄罗斯', '莫斯科', 'russia', 'moscow', '🇷🇺'],
    'tr': ['土耳其', '伊斯坦布尔', 'turkey', 'istanbul', '🇹🇷'],
    'in': ['印度', '孟买', 'india', 'mumbai', '🇮🇳'],
  };

  static RegionInfo detect(String name) {
    final lower = name.toLowerCase();
    // Regex-free scan keeps this cheap and tolerant of arbitrary provider naming.
    for (final entry in _keywords.entries) {
      for (final kw in entry.value) {
        if (kw.startsWith(' ') || kw.endsWith(' ') || kw.startsWith('(')) {
          if (lower.contains(kw.toLowerCase())) return byCode(entry.key);
        } else if (lower.contains(kw.toLowerCase())) {
          return byCode(entry.key);
        }
      }
    }
    return other;
  }
}

/// A single proxy outbound expressed in canonical sing-box JSON.
///
/// The [outbound] map is the single source of truth for protocol details; the
/// top-level fields are denormalized for fast UI rendering and indexing.
class ProxyNode {
  ProxyNode({
    required this.id,
    required this.name,
    required this.type,
    required this.server,
    required this.port,
    required this.outbound,
    this.rawLink,
    this.badge,
    this.tags = const [],
  }) : region = Regions.detect(name);

  final String id;
  final String name;
  final String type;
  final String server;
  final int port;
  final Map<String, dynamic> outbound;
  final String? rawLink;
  final String? badge;
  final List<String> tags;
  final RegionInfo region;

  String get tag => name;
  String get endpoint => '$server:$port';

  String displayBadge() {
    if (badge != null && badge!.isNotEmpty) return badge!;
    return _computeBadge(type, outbound);
  }

  List<String> displayTags() {
    if (tags.isNotEmpty) return tags;
    return _computeTags(type, outbound);
  }

  ProxyNode withName(String newName) {
    final next = Map<String, dynamic>.from(outbound);
    next['tag'] = newName;
    return ProxyNode(
      id: id,
      name: newName,
      type: type,
      server: server,
      port: port,
      outbound: next,
      rawLink: rawLink,
      badge: badge,
      tags: tags,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type,
        'server': server,
        'port': port,
        'outbound': outbound,
        'rawLink': rawLink,
        'badge': badge,
        'tags': tags,
      };

  factory ProxyNode.fromJson(Map<String, dynamic> json) {
    final outbound = Map<String, dynamic>.from(json['outbound'] as Map? ?? const {});
    final name = json['name'] as String? ?? outbound['tag'] as String? ?? 'Unnamed';
    outbound['tag'] = name;
    return ProxyNode(
      id: json['id'] as String? ?? newId('node'),
      name: name,
      type: json['type'] as String? ?? outbound['type'] as String? ?? 'unknown',
      server: json['server'] as String? ?? outbound['server'] as String? ?? '',
      port: (json['port'] as num?)?.toInt() ?? (outbound['server_port'] as num?)?.toInt() ?? 0,
      outbound: outbound,
      rawLink: json['rawLink'] as String?,
      badge: json['badge'] as String?,
      tags: (json['tags'] as List?)?.map((e) => e.toString()).toList() ?? const [],
    );
  }

  /// Reconstructs a node from a sing-box outbound object (e.g. native JSON import).
  factory ProxyNode.fromOutbound(Map<String, dynamic> raw, {String? rawLink}) {
    final outbound = Map<String, dynamic>.from(raw);
    final name = outbound['tag'] as String? ?? '${outbound['server']}:${outbound['server_port']}';
    outbound['tag'] = name;
    final type = outbound['type'] as String? ?? 'unknown';
    return ProxyNode(
      id: newId('node'),
      name: name,
      type: type,
      server: outbound['server'] as String? ?? '',
      port: (outbound['server_port'] as num?)?.toInt() ?? 0,
      outbound: outbound,
      rawLink: rawLink,
      badge: _computeBadge(type, outbound),
      tags: _computeTags(type, outbound),
    );
  }

  static bool isNodeOutboundType(String type) {
    return const {
      'vless',
      'vmess',
      'trojan',
      'shadowsocks',
      'hysteria2',
      'hysteria',
      'tuic',
      'anytls',
      'wireguard',
      'socks',
      'http',
      'ssh',
      'shadowtls',
      'mieru',
      'juicity',
      'trusttunnel',
      'snell',
    }.contains(type);
  }
}

String _computeBadge(String type, Map<String, dynamic> outbound) {
  final base = switch (type) {
    'shadowsocks' => 'SS',
    'hysteria2' => 'HY2',
    'wireguard' => 'WG',
    'anytls' => 'ANYTLS',
    'vless' => 'VLESS',
    'vmess' => 'VMESS',
    'trojan' => 'TROJAN',
    'tuic' => 'TUIC',
    'socks' => 'SOCKS',
    'http' => 'HTTP',
    _ => type.toUpperCase(),
  };
  final transport = outbound['transport'];
  String? extra;
  if (transport is Map) {
    final t = transport['type']?.toString();
    if (t == 'xhttp') {
      extra = 'XHTTP';
    } else if (t == 'ws') {
      extra = 'WS';
    } else if (t == 'grpc') {
      extra = 'GRPC';
    } else if (t == 'httpupgrade') {
      extra = 'UPGRADE';
    } else if (t == 'http') {
      extra = 'H2';
    } else if (t == 'kcp') {
      extra = 'MKCP';
    }
  }
  return extra == null ? base : '$base · $extra';
}

List<String> _computeTags(String type, Map<String, dynamic> outbound) {
  final tags = <String>[];
  final tls = outbound['tls'];
  if (tls is Map) {
    final reality = tls['reality'];
    if (reality is Map && reality['enabled'] == true) {
      tags.add('REALITY');
    } else if (tls['enabled'] == true) {
      tags.add('TLS');
    }
  }
  final transport = outbound['transport'];
  if (transport is Map) {
    final t = transport['type']?.toString();
    switch (t) {
      case 'xhttp':
        tags.add('XHTTP');
      case 'ws':
        tags.add('WS');
      case 'grpc':
        tags.add('GRPC');
      case 'httpupgrade':
        tags.add('UPGRADE');
      case 'kcp':
        tags.add('MKCP');
      case 'http':
        tags.add('H2');
    }
  }
  if (type == 'wireguard') tags.add('WG');
  if (type == 'hysteria2') tags.add('QUIC');
  if (type == 'tuic') tags.add('QUIC');
  final enc = outbound['encryption'];
  if (enc is String && enc.isNotEmpty && enc != 'none') tags.add('ENC');
  return tags;
}
