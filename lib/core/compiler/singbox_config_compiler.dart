import '../models/app_settings.dart';
import '../models/proxy_node.dart';
import '../models/routing.dart';

class GroupInfo {
  const GroupInfo({
    required this.tag,
    required this.kind,
    required this.members,
    this.regionCode,
  });
  final String tag;
  final String kind; // selector | urltest
  final List<String> members;
  final String? regionCode;
}

class CompileResult {
  const CompileResult({
    required this.config,
    required this.warnings,
    required this.groups,
    required this.nodeTags,
    required this.usedRuleSets,
  });

  final Map<String, dynamic> config;
  final List<String> warnings;
  final List<GroupInfo> groups;
  final List<String> nodeTags;
  final List<String> usedRuleSets;
}

/// Compiles Routa's decoupled domain model (node pool + scenes + custom rules +
/// network settings) into a standards-compliant sing-box JSON document.
class SingboxConfigCompiler {
  static const autoTag = 'auto';
  static const proxyTag = 'proxy';
  static const directTag = 'direct';

  static String regionTag(String code) => 'region-$code';
  static String customGroupTag(String id) => 'group-$id';

  static CompileResult compile({
    required AppSettings settings,
    required List<ProxyNode> nodes,
    required List<SceneCard> scenes,
    required List<CustomRule> customRules,
    required RouteTarget finalTarget,
    List<CustomNodeGroup> customGroups = const [],
    Map<String, String> ruleSetPaths = const {},
    String? cacheFilePath,
    String? clashApiSecret,
    bool forceTun = false,
  }) {
    final warnings = <String>[];
    final outbounds = <Map<String, dynamic>>[];
    final nodeTags = <String>[];
    final seenTags = <String>{};
    final groups = <GroupInfo>[];

    // Sanitize tags defensively. Imports already deduplicate names, but stored
    // data may come from an older backup.
    for (var i = 0; i < nodes.length; i++) {
      final node = nodes[i];
      var tag = node.name.trim();
      if (tag.isEmpty) tag = '${node.type}-${node.server}:${node.port}';
      if (seenTags.contains(tag)) {
        var n = 2;
        while (seenTags.contains('$tag ($n)')) {
          n++;
        }
        tag = '$tag ($n)';
        warnings.add('duplicate node name renamed to "$tag"');
      }
      seenTags.add(tag);
      nodeTags.add(tag);
      final out = Map<String, dynamic>.from(node.outbound);
      out['tag'] = tag;
      // Remove nulls to keep config tidy.
      out.removeWhere((key, value) => value == null);
      outbounds.add(out);
    }

    // Region buckets in stable catalog order.
    final regionBuckets = <String, List<String>>{};
    for (var i = 0; i < nodes.length; i++) {
      regionBuckets
          .putIfAbsent(nodes[i].region.code, () => [])
          .add(nodeTags[i]);
    }
    final regionTags = <String>[];
    for (final region in Regions.all) {
      final members = regionBuckets[region.code];
      if (members == null || members.isEmpty) continue;
      final tag = regionTag(region.code);
      regionTags.add(tag);
      outbounds.add({
        'type': 'selector',
        'tag': tag,
        'outbounds': members,
        'default': members.first,
      });
      groups.add(
        GroupInfo(
          tag: tag,
          kind: 'selector',
          members: List.of(members),
          regionCode: region.code,
        ),
      );
    }

    // Custom user-defined node groups (selector / urltest).
    final customGroupTags = <String>[];
    for (final group in customGroups) {
      final members = group.resolveMembers(nodes, nodeTags);
      if (members.isEmpty) {
        warnings.add(
          'custom group "${group.name}" has no matching nodes and was skipped',
        );
        continue;
      }
      final tag = customGroupTag(group.id);
      customGroupTags.add(tag);
      if (group.kind == NodeGroupKind.urltest) {
        outbounds.add({
          'type': 'urltest',
          'tag': tag,
          'outbounds': members,
          'url': settings.delayTestUrl,
          'interval': group.interval.isEmpty ? '30m' : group.interval,
          'tolerance': group.tolerance > 0 ? group.tolerance : 50,
          'idle_timeout': '30m',
        });
        groups.add(
          GroupInfo(tag: tag, kind: 'urltest', members: List.of(members)),
        );
      } else if (group.kind == NodeGroupKind.fallback) {
        outbounds.add({
          'type': 'fallback',
          'tag': tag,
          'outbounds': members,
          'url': settings.delayTestUrl,
          'interval': group.interval.isEmpty ? '30m' : group.interval,
          'idle_timeout': '30m',
        });
        groups.add(
          GroupInfo(tag: tag, kind: 'fallback', members: List.of(members)),
        );
      } else {
        outbounds.add({
          'type': 'selector',
          'tag': tag,
          'outbounds': members,
          'default': members.first,
        });
        groups.add(
          GroupInfo(tag: tag, kind: 'selector', members: List.of(members)),
        );
      }
    }

    if (nodeTags.isNotEmpty) {
      outbounds.add({
        'type': 'urltest',
        'tag': autoTag,
        'outbounds': nodeTags,
        'url': settings.delayTestUrl,
        'interval': '30m',
        'tolerance': 50,
        'idle_timeout': '30m',
      });
      groups.add(
        GroupInfo(tag: autoTag, kind: 'urltest', members: List.of(nodeTags)),
      );

      final proxyMembers = _unique(<String>[
        autoTag,
        ...customGroupTags,
        ...regionTags,
        ...nodeTags,
      ]);
      final selected = settings.selectedNodeTag;
      final defaultProxy = (selected != null && proxyMembers.contains(selected))
          ? selected
          : autoTag;
      outbounds.add({
        'type': 'selector',
        'tag': proxyTag,
        'outbounds': proxyMembers,
        'default': defaultProxy,
      });
      groups.add(
        GroupInfo(tag: proxyTag, kind: 'selector', members: proxyMembers),
      );
    } else {
      outbounds.add({
        'type': 'selector',
        'tag': proxyTag,
        'outbounds': [directTag],
        'default': directTag,
      });
      groups.add(
        const GroupInfo(tag: proxyTag, kind: 'selector', members: [directTag]),
      );
      warnings.add('no enabled nodes: proxy group falls back to direct');
    }
    outbounds.add({'type': 'direct', 'tag': directTag});

    String resolveTag(RouteTarget target) {
      switch (target.kind) {
        case TargetKind.direct:
          return directTag;
        case TargetKind.proxy:
        case TargetKind.auto:
          return nodeTags.isEmpty
              ? directTag
              : (target.kind == TargetKind.auto ? autoTag : proxyTag);
        case TargetKind.region:
          final tag = regionTag(target.value ?? 'other');
          return regionTags.contains(tag)
              ? tag
              : (nodeTags.isEmpty ? directTag : proxyTag);
        case TargetKind.group:
          final tag = customGroupTag(target.value ?? '');
          return customGroupTags.contains(tag)
              ? tag
              : (nodeTags.isEmpty ? directTag : proxyTag);
        case TargetKind.node:
          final tag = target.value;
          return (tag != null && nodeTags.contains(tag))
              ? tag
              : (nodeTags.isEmpty ? directTag : proxyTag);
        case TargetKind.reject:
          return nodeTags.isEmpty ? directTag : proxyTag;
      }
    }

    // Sanitize region groups created above to append after groups (order above
    // intentionally places region selectors before nodes; sing-box does not care).
    final inbounds = <Map<String, dynamic>>[
      {
        'type': 'mixed',
        'tag': 'mixed-in',
        'listen': settings.allowLan ? '0.0.0.0' : '127.0.0.1',
        'listen_port': settings.mixedPort,
      },
    ];
    final tunActive = settings.tunEnabled || forceTun;
    if (tunActive) {
      final addresses = <String>['172.19.0.1/30'];
      if (settings.ipv6) addresses.add('fdfe:dcba:9876::1/126');
      final mtu = settings.tunMtu.clamp(1280, 9000);
      inbounds.add({
        'type': 'tun',
        'tag': 'tun-in',
        'interface_name': 'Routa',
        'address': addresses,
        'auto_route': true,
        'strict_route': settings.tunStrictRoute,
        'mtu': mtu,
      });
    }

    // --- DNS -----------------------------------------------------------------
    final dnsServers = <Map<String, dynamic>>[];
    if (settings.remoteDnsId == 'custom') {
      final remote = _buildCustomDns(
        'dns-remote',
        settings.remoteDnsCustom,
        fallback: 'https://1.1.1.1/dns-query',
      );
      if (remote['type'] != 'local' && nodeTags.isNotEmpty) {
        remote['detour'] = proxyTag;
      }
      dnsServers.add(remote);
    } else {
      final remoteHost = DnsPresets.hostOfRemote(settings.remoteDnsId);
      dnsServers.add({
        'type': 'https',
        'tag': 'dns-remote',
        'server': remoteHost,
        if (nodeTags.isNotEmpty) 'detour': proxyTag,
      });
    }
    if (settings.directDnsId == 'custom') {
      dnsServers.add(
        _buildCustomDns(
          'dns-direct',
          settings.directDnsCustom,
          fallback: 'system',
        ),
      );
    } else {
      final directHost = DnsPresets.hostOfDirect(settings.directDnsId);
      if (directHost == 'system') {
        dnsServers.add({'type': 'local', 'tag': 'dns-direct'});
      } else {
        dnsServers.add({
          'type': 'https',
          'tag': 'dns-direct',
          'server': directHost,
        });
      }
    }
    final fakeIpActive = settings.fakeIp && tunActive;
    if (fakeIpActive) {
      dnsServers.add({
        'type': 'fakeip',
        'tag': 'dns-fakeip',
        'inet4_range': '198.18.0.0/15',
        if (settings.ipv6) 'inet6_range': 'fc00::/18',
      });
    }

    final ruleSetDefs = <Map<String, dynamic>>[];
    final usedRuleSets = <String>[];

    void registerRuleSet(String id) {
      if (usedRuleSets.contains(id)) return;
      final path = ruleSetPaths[id];
      if (path == null || path.isEmpty) return;
      usedRuleSets.add(id);
      ruleSetDefs.add({
        'tag': 'rs-$id',
        'type': 'local',
        'format': 'binary',
        'path': path.replaceAll('\\', '/'),
      });
    }

    final dnsRules = <Map<String, dynamic>>[];
    if (!settings.ipv6) {
      // Return NODATA for AAAA instead of letting IPv6 lookups leak or wait
      // on resolvers when IPv6 is disabled.
      dnsRules.add({
        'query_type': ['AAAA'],
        'action': 'predefined',
        'rcode': 'NOERROR',
      });
    }
    if (!settings.strictDns) {
      dnsRules.add({
        'domain_suffix': ['.cn'],
        'action': 'route',
        'server': 'dns-direct',
      });
      if (settings.useRuleSets && ruleSetPaths.containsKey('geosite-cn')) {
        registerRuleSet('geosite-cn');
        dnsRules.add({
          'rule_set': ['rs-geosite-cn'],
          'action': 'route',
          'server': 'dns-direct',
        });
      }
    }
    if (settings.useRuleSets && ruleSetPaths.containsKey('geoip-cn')) {
      // geoip rule-sets are only valid in route rules, not DNS rules.
    }
    if (fakeIpActive) {
      dnsRules.add({
        'query_type': settings.ipv6 ? ['A', 'AAAA'] : ['A'],
        'action': 'route',
        'server': 'dns-fakeip',
      });
    }

    final dns = <String, dynamic>{
      'servers': dnsServers,
      'rules': dnsRules,
      'final': settings.proxyMode == ProxyMode.direct
          ? 'dns-direct'
          : 'dns-remote',
      'strategy': settings.ipv6 ? 'prefer_ipv4' : 'ipv4_only',
      // Serve expired cache briefly while refreshing in the background; paired
      // with cache_file.store_dns persist across restarts.
      'optimistic': {'enabled': true, 'timeout': '1h'},
    };

    // --- Routing rules -------------------------------------------------------
    final rules = <Map<String, dynamic>>[
      {
        // Only sniff what routing/hijack-dns actually needs; the default
        // sniffer set also parses STUN/WireGuard/BitTorrent/SSH/RDP/NTP.
        'action': 'sniff',
        'sniffer': const ['http', 'tls', 'quic', 'dns'],
      },
    ];
    if (tunActive) {
      rules.add({'action': 'hijack-dns', 'protocol': 'dns'});
    }
    if (settings.tailscaleEnabled) {
      // Tailnet CGNAT range is routed through the Tailscale endpoint so tailnet
      // peers / accepted subnet routes stay reachable in every proxy mode.
      rules.add({
        'ip_cidr': ['100.64.0.0/10'],
        'action': 'route',
        'outbound': 'tailscale',
      });
    }
    if (!settings.ipv6) {
      rules.add({'ip_version': 6, 'action': 'reject'});
    }

    Map<String, dynamic> actionFor(RouteTarget target) {
      if (target.isReject) {
        return {'action': 'reject'};
      }
      return {'action': 'route', 'outbound': resolveTag(target)};
    }

    void appendMatchers(
      Map<String, dynamic> rule,
      List<RuleMatcher> matchers,
      List<String> localWarnings,
    ) {
      final suffixes = <String>[];
      final domains = <String>[];
      final keywords = <String>[];
      final regexes = <String>[];
      final cidrs = <String>[];
      final ports = <int>[];
      final portRanges = <String>[];
      final processes = <String>[];
      final packages = <String>[];
      for (final m in matchers) {
        final v = m.value.trim();
        if (v.isEmpty) continue;
        switch (m.kind) {
          case MatchKind.domainSuffix:
            suffixes.add(v);
          case MatchKind.domain:
            domains.add(v);
          case MatchKind.domainKeyword:
            keywords.add(v);
          case MatchKind.domainRegex:
            regexes.add(v);
          case MatchKind.ipCidr:
            cidrs.add(v);
          case MatchKind.port:
            final normalized = v.replaceAll('-', ':');
            final asInt = int.tryParse(normalized);
            if (asInt != null) {
              ports.add(asInt);
            } else if (RegExp(r'^\d+:\d+$').hasMatch(normalized)) {
              portRanges.add(normalized);
            } else {
              localWarnings.add('invalid port matcher "$v" ignored');
            }
          case MatchKind.processName:
            processes.add(v);
          case MatchKind.packageName:
            packages.add(v);
        }
      }
      if (suffixes.isNotEmpty) rule['domain_suffix'] = suffixes;
      if (domains.isNotEmpty) rule['domain'] = domains;
      if (keywords.isNotEmpty) rule['domain_keyword'] = keywords;
      if (regexes.isNotEmpty) rule['domain_regex'] = regexes;
      if (cidrs.isNotEmpty) rule['ip_cidr'] = cidrs;
      if (ports.isNotEmpty) rule['port'] = ports;
      if (portRanges.isNotEmpty) rule['port_range'] = portRanges;
      if (processes.isNotEmpty) rule['process_name'] = processes;
      if (packages.isNotEmpty) rule['package_name'] = packages;
    }

    RouteTarget resolvedFinal = finalTarget;
    // Guard: cannot route to a node/region which no longer exists.
    if (resolvedFinal.kind == TargetKind.node) {
      final tag = resolvedFinal.value;
      if (tag == null || !nodeTags.contains(tag)) {
        warnings.add(
          'final node "$tag" not found, falling back to default proxy',
        );
        resolvedFinal = const RouteTarget(TargetKind.proxy);
      }
    } else if (resolvedFinal.kind == TargetKind.region) {
      final tag = regionTag(resolvedFinal.value ?? 'other');
      if (!regionTags.contains(tag)) {
        warnings.add(
          'final region "${resolvedFinal.value}" has no nodes, falling back to default proxy',
        );
        resolvedFinal = const RouteTarget(TargetKind.proxy);
      }
    } else if (resolvedFinal.kind == TargetKind.group) {
      final tag = customGroupTag(resolvedFinal.value ?? '');
      if (!customGroupTags.contains(tag)) {
        warnings.add(
          'final custom group "${resolvedFinal.value}" has no matching nodes, falling back to default proxy',
        );
        resolvedFinal = const RouteTarget(TargetKind.proxy);
      }
    }

    if (settings.proxyMode == ProxyMode.rule) {
      // 1) Custom rules: highest priority, top to bottom.
      for (final rule in customRules) {
        if (!rule.enabled) continue;
        final entry = <String, dynamic>{};
        appendMatchers(entry, [rule.matcher], warnings);
        if (entry.isEmpty) continue;
        entry.addAll(actionFor(rule.target));
        rules.add(entry);
      }

      // 2) Scene cards: inline matchers + downloaded binary rule-sets.
      for (final scene in scenes) {
        if (!scene.enabled) continue;
        final inline = <String, dynamic>{};
        appendMatchers(inline, scene.matchers, warnings);
        if (inline.isNotEmpty) {
          inline.addAll(actionFor(scene.target));
          rules.add(inline);
        }
        final rsRefs = <String>[];
        for (final rsId in scene.ruleSetIds) {
          final path = ruleSetPaths[rsId];
          if (path == null || path.isEmpty) continue;
          registerRuleSet(rsId);
          rsRefs.add('rs-$rsId');
        }
        if (rsRefs.isNotEmpty) {
          final entry = <String, dynamic>{'rule_set': rsRefs};
          entry.addAll(actionFor(scene.target));
          rules.add(entry);
        }
      }

      // 3) Catch-all rejection if final policy is reject.
      if (resolvedFinal.isReject) {
        rules.add({'action': 'reject'});
      }
    }

    final finalTag = settings.proxyMode == ProxyMode.global
        ? (nodeTags.isEmpty ? directTag : proxyTag)
        : settings.proxyMode == ProxyMode.direct
        ? directTag
        : (resolvedFinal.isReject ? directTag : resolveTag(resolvedFinal));

    final route = <String, dynamic>{
      'auto_detect_interface': true,
      'default_domain_resolver': {'server': 'dns-direct'},
      'final': finalTag,
      'rules': rules,
      if (ruleSetDefs.isNotEmpty) 'rule_set': ruleSetDefs,
    };

    final endpoints = <Map<String, dynamic>>[];
    if (settings.tailscaleEnabled) {
      final stateDir = _tailscaleStateDir(cacheFilePath);
      final endpoint = <String, dynamic>{
        'type': 'tailscale',
        'tag': 'tailscale',
        'state_directory': stateDir,
        'hostname': settings.tailscaleHostname.trim().isEmpty
            ? 'routa'
            : settings.tailscaleHostname.trim(),
        'accept_routes': settings.tailscaleAcceptRoutes,
      };
      final authKey = settings.tailscaleAuthKey.trim();
      if (authKey.isNotEmpty) endpoint['auth_key'] = authKey;
      final controlUrl = settings.tailscaleControlUrl.trim();
      if (controlUrl.isNotEmpty) endpoint['control_url'] = controlUrl;
      final exitNode = settings.tailscaleExitNode.trim();
      if (exitNode.isNotEmpty) endpoint['exit_node'] = exitNode;
      endpoints.add(endpoint);
    }

    final config = <String, dynamic>{
      'log': {'level': 'warn', 'timestamp': true},
      'dns': dns,
      'inbounds': inbounds,
      'outbounds': outbounds,
      if (endpoints.isNotEmpty) 'endpoints': endpoints,
      'route': route,
      'experimental': {
        'debug': {
          'procs': {'enabled': true},
        },
        'clash_api': {
          'external_controller': '127.0.0.1:${settings.clashApiPort}',
          if (clashApiSecret != null && clashApiSecret.isNotEmpty)
            'secret': clashApiSecret,
        },
        'cache_file': {
          'enabled': true,
          // Persist DNS cache across restarts/reconnects, batching disk writes
          // every 30s so store_dns does not cause per-query I/O.
          'store_dns': true,
          'flush_interval': '30s',
          if (cacheFilePath != null)
            'path': cacheFilePath.replaceAll('\\', '/'),
        },
        'unified_delay': {'enabled': true},
      },
    };

    return CompileResult(
      config: config,
      warnings: warnings,
      groups: groups,
      nodeTags: nodeTags,
      usedRuleSets: usedRuleSets,
    );
  }

  static String _tailscaleStateDir(String? cacheFilePath) {
    if (cacheFilePath == null || cacheFilePath.isEmpty) return 'tailscale';
    final normalized = cacheFilePath.replaceAll('\\', '/');
    final idx = normalized.lastIndexOf('/');
    if (idx <= 0) return 'tailscale';
    return '${normalized.substring(0, idx)}/tailscale';
  }

  static bool isValidCustomDns(String raw) =>
      _tryBuildCustomDns('dns', raw) != null;

  /// Builds a sing-box DNS server object from a user-supplied definition.
  ///
  /// Recognizes `https://host[:port][/path]`, `tls://`, `quic://`, `udp://`,
  /// `tcp://`, `system` / `dhcp://`, and bare IP[:port] / host[:port] values.
  /// Returns null when [raw] is not a valid DNS definition.
  static Map<String, dynamic>? _tryBuildCustomDns(String tag, String raw) {
    final value = raw.trim();
    if (value.isEmpty || value.contains(RegExp(r'\s'))) return null;
    final lower = value.toLowerCase();
    if (lower == 'system' || lower == 'local') {
      return {'type': 'local', 'tag': tag};
    }
    if (lower == 'dhcp' || lower.startsWith('dhcp://')) {
      return {'type': 'dhcp', 'tag': tag};
    }
    final schemeMatch = RegExp(r'^([a-zA-Z][a-zA-Z0-9+.-]*)://')
        .firstMatch(value);
    if (schemeMatch != null) {
      final scheme = schemeMatch.group(1)!.toLowerCase();
      const allowed = {'https', 'h3', 'tls', 'quic', 'tcp', 'udp'};
      if (!allowed.contains(scheme)) return null;
      final uri = Uri.tryParse(value);
      final host = uri?.host ?? '';
      if (uri == null || host.isEmpty) return null;
      final port = uri.hasPort && uri.port > 0 && uri.port <= 65535
          ? uri.port
          : null;
      final type = scheme == 'h3' ? 'https' : scheme;
      final path = uri.path;
      if (type == 'https') {
        return {
          'type': 'https',
          'tag': tag,
          'server': host,
          'server_port': ?port,
          if (path.isNotEmpty && path != '/') 'path': path,
        };
      }
      return {'type': type, 'tag': tag, 'server': host, 'server_port': ?port};
    }
    // Bare IP / host with optional :port (accepts [IPv6]:port).
    if (value.contains(RegExp(r'[/?#@]'))) return null;
    final uri = Uri.tryParse('udp://$value');
    final host = uri?.host ?? '';
    if (uri == null || host.isEmpty) return null;
    final port = uri.hasPort && uri.port > 0 && uri.port <= 65535
        ? uri.port
        : null;
    return {'type': 'udp', 'tag': tag, 'server': host, 'server_port': ?port};
  }

  static Map<String, dynamic> _buildCustomDns(
    String tag,
    String raw, {
    String? fallback,
  }) {
    final parsed = _tryBuildCustomDns(tag, raw);
    if (parsed != null) return parsed;
    final fb = _tryBuildCustomDns(tag, fallback ?? 'system');
    return fb ?? {'type': 'local', 'tag': tag};
  }

  static List<String> _unique(List<String> input) {
    final seen = <String>{};
    final out = <String>[];
    for (final v in input) {
      if (seen.add(v)) out.add(v);
    }
    return out;
  }
}
