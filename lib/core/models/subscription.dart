import 'proxy_node.dart';

class SubscriptionTraffic {
  const SubscriptionTraffic({this.upload = 0, this.download = 0, this.total = 0, this.expire});
  final int upload;
  final int download;
  final int total;
  final int? expire;

  int get used => upload + download;
  bool get hasQuota => total > 0;
  double get ratio => total > 0 ? (used / total).clamp(0.0, 1.0) : 0.0;
  DateTime? get expireAt => expire == null || expire == 0 ? null : DateTime.fromMillisecondsSinceEpoch(expire! * 1000);

  bool get expired => expireAt != null && expireAt!.isBefore(DateTime.now());

  Map<String, dynamic> toJson() => {
        'upload': upload,
        'download': download,
        'total': total,
        if (expire != null) 'expire': expire,
      };

  factory SubscriptionTraffic.fromJson(Map<String, dynamic> json) => SubscriptionTraffic(
        upload: (json['upload'] as num?)?.toInt() ?? 0,
        download: (json['download'] as num?)?.toInt() ?? 0,
        total: (json['total'] as num?)?.toInt() ?? 0,
        expire: (json['expire'] as num?)?.toInt(),
      );

  /// Parses the de-facto standard `subscription-userinfo` response header.
  static SubscriptionTraffic? tryParseHeader(String? header) {
    if (header == null || header.trim().isEmpty) return null;
    final values = <String, int>{};
    for (final part in header.split(';')) {
      final kv = part.split('=');
      if (kv.length != 2) continue;
      final v = int.tryParse(kv[1].trim());
      if (v != null) values[kv[0].trim().toLowerCase()] = v;
    }
    if (values.isEmpty) return null;
    return SubscriptionTraffic(
      upload: values['upload'] ?? 0,
      download: values['download'] ?? 0,
      total: values['total'] ?? 0,
      expire: values['expire'],
    );
  }
}

enum SubscriptionKind { remote, imported, demo, manual }

class Subscription {
  Subscription({
    required this.id,
    required this.name,
    required this.kind,
    required this.nodes,
    required this.updatedAt,
    this.url,
    this.enabled = true,
    this.traffic,
  });

  final String id;
  final String name;
  final SubscriptionKind kind;
  final String? url;
  final List<ProxyNode> nodes;
  final DateTime updatedAt;
  final bool enabled;
  final SubscriptionTraffic? traffic;

  Subscription copyWith({
    String? name,
    List<ProxyNode>? nodes,
    DateTime? updatedAt,
    bool? enabled,
    SubscriptionTraffic? traffic,
    String? url,
  }) {
    return Subscription(
      id: id,
      name: name ?? this.name,
      kind: kind,
      url: url ?? this.url,
      nodes: nodes ?? this.nodes,
      updatedAt: updatedAt ?? this.updatedAt,
      enabled: enabled ?? this.enabled,
      traffic: traffic ?? this.traffic,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'kind': kind.name,
        if (url != null) 'url': url,
        'nodes': nodes.map((e) => e.toJson()).toList(),
        'updatedAt': updatedAt.toIso8601String(),
        'enabled': enabled,
        if (traffic != null) 'traffic': traffic!.toJson(),
      };

  factory Subscription.fromJson(Map<String, dynamic> json) {
    final kindName = json['kind'] as String? ?? 'remote';
    return Subscription(
      id: json['id'] as String? ?? newId('sub'),
      name: json['name'] as String? ?? 'Subscription',
      kind: SubscriptionKind.values.firstWhere(
        (e) => e.name == kindName,
        orElse: () => SubscriptionKind.remote,
      ),
      url: json['url'] as String?,
      nodes: (json['nodes'] as List? ?? const [])
          .map((e) => ProxyNode.fromJson(Map<String, dynamic>.from(e as Map)))
          .toList(),
      updatedAt: DateTime.tryParse(json['updatedAt'] as String? ?? '') ?? DateTime.now(),
      enabled: json['enabled'] as bool? ?? true,
      traffic: json['traffic'] == null
          ? null
          : SubscriptionTraffic.fromJson(Map<String, dynamic>.from(json['traffic'] as Map)),
    );
  }
}
