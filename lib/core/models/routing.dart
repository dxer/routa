import 'dart:convert';

import 'proxy_node.dart';

import '../l10n.dart';
enum TargetKind { direct, proxy, auto, reject, region, group, node }

/// Destination of a routing decision. Resolution to a sing-box outbound tag is
/// performed by the compiler from stable tag conventions.
class RouteTarget {
  const RouteTarget(this.kind, [this.value]);

  final TargetKind kind;
  final String? value;

  static const direct = RouteTarget(TargetKind.direct);
  static const proxy = RouteTarget(TargetKind.proxy);
  static const auto = RouteTarget(TargetKind.auto);
  static const reject = RouteTarget(TargetKind.reject);

  factory RouteTarget.region(String code) => RouteTarget(TargetKind.region, code);
  factory RouteTarget.group(String id) => RouteTarget(TargetKind.group, id);
  factory RouteTarget.node(String tag) => RouteTarget(TargetKind.node, tag);

  bool get isReject => kind == TargetKind.reject;

  Map<String, dynamic> toJson() => {'kind': kind.name, if (value != null) 'value': value};

  factory RouteTarget.fromJson(Map<String, dynamic>? json) {
    if (json == null) return RouteTarget.proxy;
    final kindName = json['kind'] as String? ?? 'proxy';
    final kind = TargetKind.values.firstWhere(
      (e) => e.name == kindName,
      orElse: () => TargetKind.proxy,
    );
    return RouteTarget(kind, json['value'] as String?);
  }

  @override
  bool operator ==(Object other) => other is RouteTarget && other.kind == kind && other.value == value;

  @override
  int get hashCode => Object.hash(kind, value);
}

enum MatchKind { domainSuffix, domain, domainKeyword, domainRegex, ipCidr, port, processName, packageName }

class RuleMatcher {
  const RuleMatcher(this.kind, this.value);

  final MatchKind kind;
  final String value;

  Map<String, dynamic> toJson() => {'kind': kind.name, 'value': value};

  factory RuleMatcher.fromJson(Map<String, dynamic> json) {
    final kindName = json['kind'] as String? ?? 'domainSuffix';
    final kind = MatchKind.values.firstWhere(
      (e) => e.name == kindName,
      orElse: () => MatchKind.domainSuffix,
    );
    return RuleMatcher(kind, (json['value'] ?? '').toString());
  }

  @override
  bool operator ==(Object other) => other is RuleMatcher && other.kind == kind && other.value == value;

  @override
  int get hashCode => Object.hash(kind, value);
}

class CustomRule {
  CustomRule({
    required this.id,
    required this.enabled,
    List<RuleMatcher>? matchers,
    RuleMatcher? matcher,
    required this.target,
    this.note = '',
  })  : assert(matchers != null || matcher != null),
        matchers = List<RuleMatcher>.unmodifiable(
          matchers ?? [matcher!],
        );

  final String id;
  final bool enabled;

  /// One or more matchers combined using sing-box rule semantics:
  /// different kinds are AND, multiple values of the same kind are OR.
  final List<RuleMatcher> matchers;
  final RouteTarget target;
  final String note;

  /// Legacy single-matcher view retained for older call sites/tests.
  RuleMatcher get matcher => matchers.isEmpty
      ? const RuleMatcher(MatchKind.domainSuffix, '')
      : matchers.first;

  CustomRule copyWith({
    bool? enabled,
    RuleMatcher? matcher,
    List<RuleMatcher>? matchers,
    RouteTarget? target,
    String? note,
  }) {
    return CustomRule(
      id: id,
      enabled: enabled ?? this.enabled,
      matchers: matchers ?? (matcher != null ? [matcher] : this.matchers),
      target: target ?? this.target,
      note: note ?? this.note,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'enabled': enabled,
        'matcher': matcher.toJson(),
        'matchers': matchers.map((e) => e.toJson()).toList(),
        'target': target.toJson(),
        'note': note,
      };

  factory CustomRule.fromJson(Map<String, dynamic> json) {
    final rawMatchers = json['matchers'];
    final parsed = <RuleMatcher>[];
    if (rawMatchers is List) {
      for (final raw in rawMatchers) {
        if (raw is Map) {
          parsed.add(
            RuleMatcher.fromJson(Map<String, dynamic>.from(raw)),
          );
        }
      }
    }
    if (parsed.isEmpty) {
      parsed.add(
        RuleMatcher.fromJson(
          Map<String, dynamic>.from(json['matcher'] as Map? ?? const {}),
        ),
      );
    }
    return CustomRule(
      id: json['id'] as String? ?? newId('rule'),
      enabled: json['enabled'] as bool? ?? true,
      matchers: parsed,
      target: RouteTarget.fromJson(
        Map<String, dynamic>.from(json['target'] as Map? ?? const {}),
      ),
      note: json['note'] as String? ?? '',
    );
  }
}

/// A user-facing routing scenario. The scene-first routing model is the core
/// product differentiator: scenes persist independently from subscriptions.
class SceneCard {
  SceneCard({
    required this.id,
    required this.titleZh,
    required this.titleEn,
    required this.descriptionZh,
    required this.descriptionEn,
    required this.emoji,
    required this.builtin,
    required this.enabled,
    required this.target,
    List<RuleMatcher>? matchers,
    List<String>? ruleSetIds,
  })  : matchers = matchers ?? [],
        ruleSetIds = ruleSetIds ?? const [];

  final String id;
  final String titleZh;
  final String titleEn;
  final String descriptionZh;
  final String descriptionEn;
  final String emoji;
  final bool builtin;
  final bool enabled;
  final RouteTarget target;
  final List<RuleMatcher> matchers;
  final List<String> ruleSetIds;

  String title(bool isZh) {
    final l = L10n.resolve(isZh);
    return switch (id) {
      'ai' => l.scene_ai_title,
      'dev' => l.scene_dev_title,
      'streaming' => l.scene_streaming_title,
      'cn-lan' => l.scene_cn_lan_title,
      'ads' => l.scene_ads_title,
      _ => isZh ? titleZh : titleEn,
    };
  }

  String description(bool isZh) {
    final l = L10n.resolve(isZh);
    return switch (id) {
      'ai' => l.scene_ai_desc,
      'dev' => l.scene_dev_desc,
      'streaming' => l.scene_streaming_desc,
      'cn-lan' => l.scene_cn_lan_desc,
      'ads' => l.scene_ads_desc,
      _ => isZh ? descriptionZh : descriptionEn,
    };
  }

  SceneCard copyWith({
    String? titleZh,
    String? titleEn,
    String? descriptionZh,
    String? descriptionEn,
    String? emoji,
    bool? enabled,
    RouteTarget? target,
    List<RuleMatcher>? matchers,
    List<String>? ruleSetIds,
  }) {
    return SceneCard(
      id: id,
      titleZh: titleZh ?? this.titleZh,
      titleEn: titleEn ?? this.titleEn,
      descriptionZh: descriptionZh ?? this.descriptionZh,
      descriptionEn: descriptionEn ?? this.descriptionEn,
      emoji: emoji ?? this.emoji,
      builtin: builtin,
      enabled: enabled ?? this.enabled,
      target: target ?? this.target,
      matchers: matchers ?? this.matchers,
      ruleSetIds: ruleSetIds ?? this.ruleSetIds,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'titleZh': titleZh,
        'titleEn': titleEn,
        'descriptionZh': descriptionZh,
        'descriptionEn': descriptionEn,
        'emoji': emoji,
        'builtin': builtin,
        'enabled': enabled,
        'target': target.toJson(),
        'matchers': matchers.map((e) => e.toJson()).toList(),
        'ruleSetIds': ruleSetIds,
      };

  factory SceneCard.fromJson(Map<String, dynamic> json) => SceneCard(
        id: json['id'] as String? ?? newId('scene'),
        titleZh: json['titleZh'] as String? ?? '',
        titleEn: json['titleEn'] as String? ?? '',
        descriptionZh: json['descriptionZh'] as String? ?? '',
        descriptionEn: json['descriptionEn'] as String? ?? '',
        emoji: json['emoji'] as String? ?? '🧩',
        builtin: json['builtin'] as bool? ?? false,
        enabled: json['enabled'] as bool? ?? true,
        target: RouteTarget.fromJson(Map<String, dynamic>.from(json['target'] as Map? ?? const {})),
        matchers: (json['matchers'] as List? ?? const [])
            .map((e) => RuleMatcher.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        ruleSetIds: (json['ruleSetIds'] as List? ?? const []).map((e) => e.toString()).toList(),
      );
}

String prettyJson(Object? value) => const JsonEncoder.withIndent('  ').convert(value);

/// A user-provided remote binary rule-set (`.srs`) bound to scenes by [id].
class CustomRuleSet {
  CustomRuleSet({required this.id, required this.name, required this.url});

  final String id;
  final String name;
  final String url;

  CustomRuleSet copyWith({String? name, String? url}) =>
      CustomRuleSet(id: id, name: name ?? this.name, url: url ?? this.url);

  Map<String, dynamic> toJson() => {'id': id, 'name': name, 'url': url};

  factory CustomRuleSet.fromJson(Map<String, dynamic> json) => CustomRuleSet(
        id: json['id'] as String? ?? newId('rs'),
        name: (json['name'] ?? '').toString(),
        url: (json['url'] ?? '').toString(),
      );
}

enum NodeGroupKind { selector, urltest, fallback }

/// A user-defined proxy group (manual selector or automatic URLTest) whose
/// members can be picked explicitly and/or matched dynamically by region/keyword.
/// Persists independently from subscriptions just like scenes and custom rules.
class CustomNodeGroup {
  CustomNodeGroup({
    required this.id,
    required this.name,
    required this.kind,
    List<String>? nodeTags,
    List<String>? regionCodes,
    this.keyword = '',
    this.interval = '10m',
    this.tolerance = 50,
  })  : nodeTags = nodeTags ?? const [],
        regionCodes = regionCodes ?? const [];

  final String id;
  final String name;
  final NodeGroupKind kind;
  final List<String> nodeTags;
  final List<String> regionCodes;
  final String keyword;
  final String interval;
  final int tolerance;

  /// Resolves member tags against the current enabled node list, preserving order
  /// and deduplicating.
  List<String> resolveMembers(List<ProxyNode> nodes, [List<String>? canonicalTags]) {
    final tags = canonicalTags ?? nodes.map((n) => n.tag).toList(growable: false);
    final seen = <String>{};
    final out = <String>[];

    // 1. Explicitly selected nodes.
    final wanted = nodeTags.toSet();
    for (final t in tags) {
      if (wanted.contains(t) && seen.add(t)) out.add(t);
    }

    // 2. Dynamic region / keyword matching.
    final regions = regionCodes.toSet();
    final kw = keyword.trim().toLowerCase();
    if (regions.isNotEmpty || kw.isNotEmpty) {
      for (var i = 0; i < nodes.length; i++) {
        final node = nodes[i];
        final tag = tags[i];
        final regionHit = regions.isEmpty || regions.contains(node.region.code);
        final kwHit = kw.isEmpty ||
            node.name.toLowerCase().contains(kw) ||
            node.server.toLowerCase().contains(kw) ||
            node.type.toLowerCase().contains(kw);
        if (regionHit && kwHit && seen.add(tag)) {
          out.add(tag);
        }
      }
    }
    return out;
  }

  CustomNodeGroup copyWith({
    String? name,
    NodeGroupKind? kind,
    List<String>? nodeTags,
    List<String>? regionCodes,
    String? keyword,
    String? interval,
    int? tolerance,
  }) {
    return CustomNodeGroup(
      id: id,
      name: name ?? this.name,
      kind: kind ?? this.kind,
      nodeTags: nodeTags ?? this.nodeTags,
      regionCodes: regionCodes ?? this.regionCodes,
      keyword: keyword ?? this.keyword,
      interval: interval ?? this.interval,
      tolerance: tolerance ?? this.tolerance,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'kind': kind.name,
        'nodeTags': nodeTags,
        'regionCodes': regionCodes,
        'keyword': keyword,
        'interval': interval,
        'tolerance': tolerance,
      };

  factory CustomNodeGroup.fromJson(Map<String, dynamic> json) {
    final kindName = json['kind'] as String? ?? 'selector';
    return CustomNodeGroup(
      id: json['id'] as String? ?? newId('grp'),
      name: (json['name'] ?? '').toString(),
      kind: NodeGroupKind.values.firstWhere(
        (e) => e.name == kindName,
        orElse: () => NodeGroupKind.selector,
      ),
      nodeTags: (json['nodeTags'] as List?)?.map((e) => e.toString()).toList() ?? const [],
      regionCodes: (json['regionCodes'] as List?)?.map((e) => e.toString()).toList() ?? const [],
      keyword: (json['keyword'] ?? '').toString(),
      interval: (json['interval'] ?? '10m').toString(),
      tolerance: (json['tolerance'] as num?)?.toInt() ?? 50,
    );
  }
}
