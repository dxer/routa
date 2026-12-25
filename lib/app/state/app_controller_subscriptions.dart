part of 'app_controller.dart';

List<ProxyNode> _effectiveNodes(
  List<Subscription> subs,
  List<CustomNodeGroup> groups,
) {
  final out = <ProxyNode>[];
  final seen = <String>{};
  for (final sub in subs) {
    if (!sub.enabled) continue;
    for (final n in sub.nodes) {
      if (seen.add(n.tag)) out.add(n);
    }
  }
  final explicit = <String>{for (final g in groups) ...g.nodeTags};
  if (explicit.isNotEmpty) {
    for (final sub in subs) {
      if (sub.enabled) continue;
      for (final n in sub.nodes) {
        if (explicit.contains(n.tag) && seen.add(n.tag)) out.add(n);
      }
    }
  }
  return out;
}

RouteTarget _rewriteTarget(
  RouteTarget target,
  Map<String, String> renamed,
  Set<String> removed,
) {
  if (target.kind != TargetKind.node) return target;
  final value = target.value;
  if (value == null) return target;
  final mapped = renamed[value];
  if (mapped != null) return RouteTarget.node(mapped);
  if (removed.contains(value)) return RouteTarget.proxy;
  return target;
}

mixin _AppControllerSubscriptions on _AppControllerBase {
  // ---------------------------------------------------------------------------
  // Subscriptions
  // ---------------------------------------------------------------------------

  String _uniqueSubscriptionName(String desired) {
    final names = state.subscriptions.map((s) => s.name).toSet();
    if (!names.contains(desired)) return desired;
    var i = 2;
    while (names.contains('$desired ($i)')) {
      i++;
    }
    return '$desired ($i)';
  }

  List<ProxyNode> _dedupeNodeNames(
    List<ProxyNode> incoming, {
    String? excludeSubscriptionId,
  }) {
    final used = <String>{};
    for (final sub in state.subscriptions) {
      if (sub.id == excludeSubscriptionId) continue;
      for (final n in sub.nodes) {
        used.add(n.name);
      }
    }
    final out = <ProxyNode>[];
    for (final node in incoming) {
      var name = node.name.trim().isEmpty
          ? '${node.type}-${node.server}:${node.port}'
          : node.name.trim();
      if (used.contains(name)) {
        var i = 2;
        while (used.contains('$name ($i)')) {
          i++;
        }
        name = '$name ($i)';
      }
      used.add(name);
      out.add(name == node.name ? node : node.withName(name));
    }
    return out;
  }

  void _appendSubscription(Subscription sub) {
    state = state.copyWith(subscriptions: [...state.subscriptions, sub]);
    _persist();
  }

  Future<ParseResult> _parseWithProviders(
    String payload, {
    String? rootUrl,
    Set<String>? visited,
    int depth = 0,
  }) async {
    final result = SubscriptionParser.parse(payload);
    if (!result.hasRemoteProviders || depth >= 2) return result;
    final seen =
        visited ?? <String>{if (rootUrl != null && rootUrl.isNotEmpty) rootUrl};
    final nodes = List<ProxyNode>.of(result.nodes);
    final warnings = List<String>.of(result.warnings);
    const maxProviders = 10;
    var fetchedCount = 0;

    for (final provider in result.providerRefs) {
      if (fetchedCount >= maxProviders) {
        warnings.add('skipped remaining providers (limit $maxProviders)');
        break;
      }
      if (!seen.add(provider.url)) continue;
      fetchedCount++;
      try {
        final remote = await SubscriptionFetcher.fetch(provider.url);
        final nested = await _parseWithProviders(
          remote.payload,
          rootUrl: provider.url,
          visited: seen,
          depth: depth + 1,
        );
        for (final node in nested.nodes) {
          final renamed =
              (provider.prefix.isNotEmpty || provider.suffix.isNotEmpty)
              ? node.withName(
                  '${provider.prefix}${node.name}${provider.suffix}',
                )
              : node;
          nodes.add(renamed);
        }
        warnings.addAll(nested.warnings);
      } catch (e) {
        warnings.add('provider "${provider.name}" failed: $e');
      }
    }
    return ParseResult(
      nodes,
      warnings,
      result.format,
      result.providerRefs,
      result.isBase64,
    );
  }

  Future<(FetchedSubscription, ParseResult)> _fetchAndParseSubscription(
    String url, {
    String? userAgent,
    Map<String, String>? headers,
  }) async {
    FetchedSubscription? lastFetched;
    ParseResult? lastResult;
    final customUa = userAgent?.trim() ?? '';
    final candidates = customUa.isNotEmpty
        ? [customUa]
        : SubscriptionFetcher.userAgents;
    for (final ua in candidates) {
      try {
        final fetched = await SubscriptionFetcher.fetch(
          url,
          userAgent: ua,
          headers: headers,
        );
        lastFetched = fetched;
        final result = await _parseWithProviders(fetched.payload, rootUrl: url);
        lastResult = result;
        if (result.nodes.isNotEmpty) return (fetched, result);
      } on SubscriptionFetchException catch (e) {
        if (e.message.contains('HTTP 401') || e.message.contains('HTTP 404')) {
          rethrow;
        }
        if (customUa.isNotEmpty) rethrow;
        if (ua == candidates.last && lastFetched == null) {
          rethrow;
        }
      }
    }
    if (lastFetched != null && lastResult != null) {
      return (lastFetched, lastResult);
    }
    throw SubscriptionFetchException('Failed to fetch subscription');
  }

  Future<bool> addSubscriptionFromUrl(
    String rawUrl, {
    String? customName,
    String? userAgent,
    Map<String, String>? headers,
  }) async {
    final url = rawUrl.trim();
    if (url.isEmpty) return false;
    if (state.importing) return false;
    final ua = userAgent?.trim() ?? '';
    final extraHeaders = Map<String, String>.unmodifiable(
      headers ?? const <String, String>{},
    );
    state = state.copyWith(importing: true);
    try {
      final (fetched, result) = await _fetchAndParseSubscription(
        url,
        userAgent: ua,
        headers: extraHeaders,
      );
      if (result.nodes.isEmpty) {
        final detail = result.warnings.take(2).join('; ');
        _notify(
          _l10n.subscription_parse_failed_arg0(
            detail.isEmpty ? '' : (_isZh ? '：$detail' : ': $detail'),
          ),
          error: true,
        );
        return false;
      }
      final host = Uri.tryParse(url)?.host ?? url;
      final fetchedTitle = fetched.title?.trim();
      final rawName = (customName != null && customName.trim().isNotEmpty)
          ? customName.trim()
          : ((fetchedTitle != null && fetchedTitle.isNotEmpty)
                ? fetchedTitle
                : host);
      final name = _uniqueSubscriptionName(rawName);
      final storedNodes = _dedupeNodeNames(result.nodes);
      final sub = Subscription(
        id: newId('sub'),
        name: name,
        kind: SubscriptionKind.remote,
        url: url,
        nodes: storedNodes,
        updatedAt: DateTime.now(),
        traffic: fetched.traffic,
        userAgent: ua,
        extraHeaders: extraHeaders,
      );
      _appendSubscription(sub);
      final fmt = result.format.label(_isZh);
      _notify(
        _l10n.added_arg0_arg1_arg2_nodes_arg3_b4d7c1(l10nArg(name), l10nArg(fmt), l10nArg(sub.nodes.length), l10nArg('')),
      );
      return true;
    } on SubscriptionFetchException catch (e) {
      _notify(
        _l10n.download_failed_arg0_e74afd(l10nArg(e.message)),
        error: true,
      );
      return false;
    } catch (e) {
      _notify(_l10n.import_failed_arg0_7ac73f(l10nArg(e)), error: true);
      return false;
    } finally {
      state = state.copyWith(importing: false);
    }
  }

  Future<bool> importPayload(String payload, {String? customName}) async {
    if (payload.trim().isEmpty) {
      _notify(_l10n.payload_is_empty_a347a8, error: true);
      return false;
    }
    if (state.importing) return false;
    state = state.copyWith(importing: true);
    try {
      final result = await _parseWithProviders(payload);
      if (result.nodes.isEmpty) {
        final detail = result.warnings.take(2).join('; ');
        _notify(
          _l10n.no_supported_nodes_arg0(
            detail.isEmpty ? '' : (_isZh ? '：$detail' : ': $detail'),
          ),
          error: true,
        );
        return false;
      }
      final now = DateTime.now();
      final stamp =
          '${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
      final rawName = (customName != null && customName.trim().isNotEmpty)
          ? customName.trim()
          : _l10n.imported_arg0_0b8e4d(l10nArg(stamp));
      final name = _uniqueSubscriptionName(rawName);
      final storedNodes = _dedupeNodeNames(result.nodes);
      final sub = Subscription(
        id: newId('sub'),
        name: name,
        kind: SubscriptionKind.imported,
        nodes: storedNodes,
        updatedAt: now,
      );
      _appendSubscription(sub);
      final fmt = result.format.label(_isZh);
      final skipped = result.warnings.length;
      final warnText = skipped == 0
          ? ''
          : _l10n.arg0_skipped_3e89df(l10nArg(skipped));
      _notify(
        _l10n.imported_arg0_arg1_arg2_nodes_arg3_a_8ca514(l10nArg(name), l10nArg(fmt), l10nArg(sub.nodes.length), l10nArg(''), l10nArg(warnText)),
      );
      return true;
    } finally {
      state = state.copyWith(importing: false);
    }
  }

  /// Loads a small offline demo subscription so the UI and routing engine can be
  /// explored without real credentials. Demo nodes are clearly labelled and will
  /// not connect to anything.
  void loadDemoData() {
    final existing = state.subscriptions.any(
      (s) => s.kind == SubscriptionKind.demo,
    );
    if (existing) {
      _notify(_l10n.demo_subscription_already_exists_b3bf4c);
      return;
    }
    final links = <String>[
      'vless://11111111-2222-3333-4444-555555555555@demo-hk.example.com:443?encryption=none&security=reality&sni=www.example.com&fp=chrome&pbk=Z84nExamplePublicKeyPlaceholder000000000000000000000&sid=ab12&type=xhttp&host=cdn.example.com&path=%2Fxhttp&mode=auto#%F0%9F%87%AD%F0%9F%87%B0%20%E9%A6%99%E6%B8%AF%20Demo%20XHTTP',
      'vless://11111111-2222-3333-4444-555555555555@demo-jp.example.com:443?encryption=none&security=tls&sni=jp.example.com&type=ws&host=jp.example.com&path=%2Fws&fp=chrome#%F0%9F%87%AF%F0%9F%87%B5%20%E6%97%A5%E6%9C%AC%20Demo%20WS',
      'trojan://demo-password@demo-sg.example.com:443?sni=sg.example.com&type=grpc&serviceName=grpc#%F0%9F%87%B8%F0%9F%87%AC%20%E6%96%B0%E5%8A%A0%E5%9D%A1%20Demo%20GRPC',
      'hy2://demo-password@demo-us.example.com:8443?sni=us.example.com&insecure=1&obfs=salamander&obfs-password=demo#%F0%9F%87%BA%F0%9F%87%B8%20%E7%BE%8E%E5%9B%BD%20Demo%20HY2',
    ];
    final result = SubscriptionParser.parse(links.join('\n'));
    final nodes = _dedupeNodeNames(result.nodes)
        .map((n) => n.withName('${n.name} · Offline'))
        .toList();
    final sub = Subscription(
      id: newId('sub'),
      name: _uniqueSubscriptionName(_l10n.demo_nodes_offline_e3ba1c),
      kind: SubscriptionKind.demo,
      nodes: nodes,
      updatedAt: DateTime.now(),
    );
    _appendSubscription(sub);
    _notify(
      _l10n.demo_data_loaded_ui_and_routing_prev_c36f6e,
    );
  }

  Future<void> removeSubscription(String id) async {
    _latencyTests.cancel();
    final removedSub = state.subscriptions.where((s) => s.id == id).firstOrNull;
    final next = state.subscriptions.where((s) => s.id != id).toList();
    final removedTags = <String>{
      for (final n in removedSub?.nodes ?? const <ProxyNode>[]) n.tag,
    };
    final rewritten = _rewriteNodeReferences(
      subscriptions: next,
      rules: state.customRules,
      scenes: state.scenes,
      groups: state.customGroups,
      settings: state.settings,
      renamed: const {},
      removed: removedTags,
    );
    state = state.copyWith(
      subscriptions: next,
      customRules: rewritten.rules,
      scenes: rewritten.scenes,
      customGroups: rewritten.groups,
      settings: rewritten.settings,
      latencies: Map<String, int?>.of(state.latencies)
        ..removeWhere((tag, _) => removedTags.contains(tag)),
      health: Map<String, List<bool>>.of(state.health)
        ..removeWhere((tag, _) => removedTags.contains(tag)),
    );
    _latencyMeasuredAt.removeWhere((tag, _) => removedTags.contains(tag));
    _persist();
    unawaited(_persistLatencyCache());
    _scheduleRuntimeApply();
    _notify(_l10n.subscription_removed_337f96);
  }

  /// Effective node pool for an arbitrary persisted configuration snapshot.

  String _scopeContainsNode(
    String scopeKey,
    String nodeTag,
    List<Subscription> subs,
    List<CustomNodeGroup> groups,
  ) {
    if (scopeKey.startsWith('sub:')) {
      final id = scopeKey.substring('sub:'.length);
      final sub = subs.where((s) => s.id == id).firstOrNull;
      return sub != null &&
              sub.enabled &&
              sub.nodes.any((n) => n.tag == nodeTag)
          ? scopeKey
          : '';
    }
    if (scopeKey.startsWith('grp:')) {
      final id = scopeKey.substring('grp:'.length);
      final group = groups.where((g) => g.id == id).firstOrNull;
      if (group == null) return '';
      final nodes = _effectiveNodes(subs, groups);
      return group.resolveMembers(nodes).contains(nodeTag) ? scopeKey : '';
    }
    return '';
  }

  String? _inferScopeFromData(
    String nodeTag,
    List<Subscription> subs,
    List<CustomNodeGroup> groups,
  ) {
    for (final sub in subs) {
      if (!sub.enabled) continue;
      if (sub.nodes.any((n) => n.tag == nodeTag)) return 'sub:${sub.id}';
    }
    final nodes = _effectiveNodes(subs, groups);
    for (final group in groups) {
      if (group.resolveMembers(nodes).contains(nodeTag)) {
        return 'grp:${group.id}';
      }
    }
    return null;
  }

  @override
  AppSettings _sanitizeSelectedNode(
    AppSettings settings,
    List<Subscription> subs, [
    List<CustomNodeGroup>? groups,
  ]) {
    final groupList = groups ?? state.customGroups;
    final nodes = _effectiveNodes(subs, groupList);
    final tag = settings.selectedNodeTag;
    final currentScope = settings.selectedScope.trim();
    if (tag == null || tag.isEmpty) {
      return currentScope.isEmpty
          ? settings
          : settings.copyWith(selectedScope: '');
    }

    String? infer(String nodeTag) => _inferScopeFromData(
      nodeTag,
      subs,
      groupList,
    );

    // Legacy global auto / group-as-exit / region exit selections migrate to
    // a concrete node and remember its subscription or group scope.
    if (tag == SingboxConfigCompiler.autoTag) {
      final pick = nodes.firstOrNull;
      if (pick == null) {
        return settings.copyWith(clearSelectedNode: true);
      }
      return settings.copyWith(
        selectedNodeTag: pick.tag,
        selectedScope: infer(pick.tag) ?? '',
      );
    }
    if (tag.startsWith('region-')) {
      final code = tag.substring('region-'.length);
      final pick = nodes.where((n) => n.region.code == code).firstOrNull;
      if (pick == null) {
        return settings.copyWith(clearSelectedNode: true);
      }
      return settings.copyWith(
        selectedNodeTag: pick.tag,
        selectedScope: infer(pick.tag) ?? '',
      );
    }
    if (tag.startsWith('group-')) {
      final id = tag.substring('group-'.length);
      final group = groupList.where((g) => g.id == id).firstOrNull;
      final memberTags =
          group?.resolveMembers(nodes) ?? const <String>[];
      final pick = memberTags.isEmpty
          ? null
          : nodes.where((n) => n.tag == memberTags.first).firstOrNull;
      if (pick == null) {
        return settings.copyWith(clearSelectedNode: true);
      }
      return settings.copyWith(
        selectedNodeTag: pick.tag,
        selectedScope: 'grp:$id',
      );
    }

    // Current exit must be a concrete node; groups only act as scopes/targets.
    final exists = nodes.any((n) => n.tag == tag);
    if (!exists) {
      return settings.copyWith(clearSelectedNode: true);
    }
    if (currentScope.isNotEmpty &&
        _scopeContainsNode(currentScope, tag, subs, groupList) ==
            currentScope) {
      return settings;
    }
    final inferred = infer(tag) ?? '';
    return inferred == currentScope
        ? settings
        : settings.copyWith(selectedScope: inferred);
  }

  ({
    List<CustomRule> rules,
    List<SceneCard> scenes,
    List<CustomNodeGroup> groups,
    AppSettings settings,
  })
  _rewriteNodeReferences({
    required List<Subscription> subscriptions,
    required List<CustomRule> rules,
    required List<SceneCard> scenes,
    required List<CustomNodeGroup> groups,
    required AppSettings settings,
    required Map<String, String> renamed,
    required Set<String> removed,
  }) {
    final nextRules = rules.map((r) {
      final t = _rewriteTarget(r.target, renamed, removed);
      return t == r.target ? r : r.copyWith(target: t);
    }).toList();
    final nextScenes = scenes.map((s) {
      final t = _rewriteTarget(s.target, renamed, removed);
      return t == s.target ? s : s.copyWith(target: t);
    }).toList();
    final nextGroups = groups.map((g) {
      final mapped = <String>[];
      final seen = <String>{};
      for (final tag in g.nodeTags) {
        if (removed.contains(tag)) continue;
        final next = renamed[tag] ?? tag;
        if (seen.add(next)) mapped.add(next);
      }
      final unchanged =
          mapped.length == g.nodeTags.length &&
          List.generate(
            mapped.length,
            (i) => mapped[i] == g.nodeTags[i],
          ).every((e) => e);
      return unchanged ? g : g.copyWith(nodeTags: mapped);
    }).toList();
    var nextSettings = settings;
    final selected = settings.selectedNodeTag;
    if (selected != null) {
      if (renamed.containsKey(selected)) {
        nextSettings = nextSettings.copyWith(
          selectedNodeTag: renamed[selected],
        );
      } else if (removed.contains(selected)) {
        nextSettings = nextSettings.copyWith(clearSelectedNode: true);
      }
    }
    final finalTarget = _rewriteTarget(settings.finalTarget, renamed, removed);
    if (finalTarget != settings.finalTarget) {
      nextSettings = nextSettings.copyWith(finalTarget: finalTarget);
    }
    nextSettings = _sanitizeSelectedNode(
      nextSettings,
      subscriptions,
      nextGroups,
    );
    return (
      rules: nextRules,
      scenes: nextScenes,
      groups: nextGroups,
      settings: nextSettings,
    );
  }

  Future<void> renameSubscription(String id, String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final next = state.subscriptions
        .map((s) => s.id == id ? s.copyWith(name: trimmed) : s)
        .toList();
    state = state.copyWith(subscriptions: next);
    _persist();
  }

  Future<void> toggleSubscription(String id, bool enabled) async {
    final next = state.subscriptions
        .map((s) => s.id == id ? s.copyWith(enabled: enabled) : s)
        .toList();
    final nextSettings = _sanitizeSelectedNode(state.settings, next);
    state = state.copyWith(subscriptions: next, settings: nextSettings);
    _persist();
    _scheduleRuntimeApply();
  }

  Future<bool> updateSubscription(
    String id, {
    bool silent = false,
    bool apply = true,
  }) async {
    final sub = state.subscriptions.where((s) => s.id == id).firstOrNull;
    if (sub == null) return false;
    if (sub.url == null) {
      if (!silent) {
        _notify(
          _l10n.locally_imported_subscriptions_canno_a2de45,
          error: true,
        );
      }
      return false;
    }
    try {
      final (fetched, result) = await _fetchAndParseSubscription(
        sub.url!,
        userAgent: sub.userAgent,
        headers: sub.extraHeaders,
      );
      if (result.nodes.isEmpty) {
        const detail = 'no supported nodes';
        _markSubscriptionUpdateFailure(id, detail);
        if (!silent) {
          _notify(
            _l10n.update_failed_no_supported_nodes_18e4a8,
            error: true,
          );
        }
        return false;
      }
      if (!state.subscriptions.any((s) => s.id == id)) return false;
      final nodes = _dedupeNodeNames(result.nodes, excludeSubscriptionId: id);
      // Match old nodes to refreshed nodes by stable connection parameters so
      // renamed nodes keep their group / rule / scene / exit references.
      final oldNodes = sub.nodes;
      final oldByKey = <String, List<String>>{};
      for (final old in oldNodes) {
        oldByKey.putIfAbsent(_nodeIdentity(old), () => []).add(old.tag);
      }
      final usedOld = <String>{};
      final renamed = <String, String>{};
      for (final node in nodes) {
        final candidates = oldByKey[_nodeIdentity(node)];
        if (candidates == null) continue;
        String? matched;
        for (final candidate in candidates) {
          if (usedOld.add(candidate)) {
            matched = candidate;
            break;
          }
        }
        if (matched != null && matched != node.tag) renamed[matched] = node.tag;
      }
      final removed = <String>{
        for (final old in oldNodes)
          if (!usedOld.contains(old.tag)) old.tag,
      };
      final next = state.subscriptions
          .map(
            (s) => s.id == id
                ? s.copyWith(
                    nodes: nodes,
                    updatedAt: DateTime.now(),
                    traffic: fetched.traffic ?? s.traffic,
                    clearUpdateError: true,
                  )
                : s,
          )
          .toList();
      final rewritten = _rewriteNodeReferences(
        subscriptions: next,
        rules: state.customRules,
        scenes: state.scenes,
        groups: state.customGroups,
        settings: state.settings,
        renamed: renamed,
        removed: removed,
      );
      // The refresh replaced/renamed node tags; any probe still in flight for
      // the old nodes must not write stale latency into the new subscription.
      _latencyTests.cancel();
      state = state.copyWith(
        subscriptions: next,
        customRules: rewritten.rules,
        scenes: rewritten.scenes,
        customGroups: rewritten.groups,
        settings: rewritten.settings,
      );
      _persist();
      if (!silent) {
        _notify(
          _l10n.updated_arg0_arg1_nodes_951851(l10nArg(sub.name), l10nArg(nodes.length)),
        );
      }
      if (apply) _scheduleRuntimeApply();
      return true;
    } catch (e) {
      final message = e.toString();
      _markSubscriptionUpdateFailure(id, message);
      if (!silent) {
        _notify(_l10n.update_failed_arg0_c53be5(l10nArg(e)), error: true);
      } else {
        _engine.appendLog(
          'warning',
          'Auto-update failed for "${sub.name}": $e',
          'app',
        );
      }
      return false;
    }
  }

  /// Keeps the existing nodes of a subscription when a refresh fails, but
  /// records why so the UI can flag it until the next success.
  void _markSubscriptionUpdateFailure(String id, String message) {
    if (!state.subscriptions.any((s) => s.id == id)) return;
    final trimmed = message.length > 200 ? message.substring(0, 200) : message;
    final next = state.subscriptions
        .map((s) => s.id == id ? s.copyWith(lastUpdateError: trimmed) : s)
        .toList();
    state = state.copyWith(subscriptions: next);
    _persist();
  }

  /// Edits a subscription's display name, URL or fetch behaviour.
  void editSubscription(
    String id, {
    String? name,
    String? url,
    String? userAgent,
    Map<String, String>? extraHeaders,
    int? autoUpdateMinutes,
  }) {
    final sub = state.subscriptions.where((s) => s.id == id).firstOrNull;
    if (sub == null) return;
    final trimmedName = name?.trim();
    final trimmedUrl = url?.trim();
    final next = state.subscriptions
        .map(
          (s) => s.id == id
              ? s.copyWith(
                  name: (trimmedName != null && trimmedName.isNotEmpty)
                      ? trimmedName
                      : s.name,
                  url: (trimmedUrl != null && trimmedUrl.isNotEmpty)
                      ? trimmedUrl
                      : s.url,
                  userAgent: userAgent?.trim(),
                  extraHeaders: extraHeaders == null
                      ? null
                      : Map<String, String>.unmodifiable(extraHeaders),
                  autoUpdateMinutes: autoUpdateMinutes == null
                      ? null
                      : (autoUpdateMinutes < 0 ? 0 : autoUpdateMinutes),
                  clearUpdateError: true,
                )
              : s,
        )
        .toList();
    state = state.copyWith(subscriptions: next);
    _persist();
  }

  String _uniqueNodeName(String desired, {String? excludeTag}) {
    final used = <String>{};
    for (final sub in state.subscriptions) {
      for (final n in sub.nodes) {
        if (excludeTag != null && n.tag == excludeTag) continue;
        used.add(n.tag);
      }
    }
    var name = desired.trim();
    if (name.isEmpty) name = 'node';
    if (!used.contains(name)) return name;
    var i = 2;
    while (used.contains('$name ($i)')) {
      i++;
    }
    return '$name ($i)';
  }

  /// Adds a manually-created or edited node into the dedicated manual subscription.
  void addManualNode(ProxyNode node) {
    final desired = node.name.trim().isEmpty
        ? '${node.type}-${node.server}:${node.port}'
        : node.name.trim();
    final name = _uniqueNodeName(desired);
    final prepared = name == node.name ? node : node.withName(name);
    final subs = List<Subscription>.of(state.subscriptions);
    final idx = subs.indexWhere((s) => s.kind == SubscriptionKind.manual);
    if (idx < 0) {
      subs.add(
        Subscription(
          id: newId('sub'),
          name: _uniqueSubscriptionName(_l10n.manual_nodes_6fa609),
          kind: SubscriptionKind.manual,
          nodes: [prepared],
          updatedAt: DateTime.now(),
        ),
      );
    } else {
      subs[idx] = subs[idx].copyWith(
        nodes: [...subs[idx].nodes, prepared],
        updatedAt: DateTime.now(),
      );
    }
    state = state.copyWith(subscriptions: subs);
    _persist();
    _scheduleRuntimeApply();
    _notify(_l10n.node_arg0_added_5c8f2f(l10nArg(name)));
  }

  /// Replaces an existing node (by tag) while keeping its subscription slot and
  /// rewriting any routing/group references when the node gets renamed.
  void updateNode(String originalTag, ProxyNode updated) {
    _latencyTests.cancel();
    var replaced = false;
    var renamedTo = originalTag;
    final subs = state.subscriptions.map((s) {
      final i = s.nodes.indexWhere((n) => n.tag == originalTag);
      if (i < 0) return s;
      replaced = true;
      final desired = updated.name.trim().isEmpty
          ? originalTag
          : updated.name.trim();
      final name = _uniqueNodeName(desired, excludeTag: originalTag);
      final prepared = name == updated.name ? updated : updated.withName(name);
      renamedTo = prepared.tag;
      final nodes = List<ProxyNode>.of(s.nodes)..[i] = prepared;
      return s.copyWith(nodes: nodes, updatedAt: DateTime.now());
    }).toList();
    if (!replaced) {
      addManualNode(updated);
      return;
    }
    final renamed = renamedTo != originalTag;
    final rewritten = _rewriteNodeReferences(
      subscriptions: subs,
      rules: state.customRules,
      scenes: state.scenes,
      groups: state.customGroups,
      settings: state.settings,
      renamed: renamed ? {originalTag: renamedTo} : const {},
      removed: const {},
    );
    final latencies = Map<String, int?>.of(state.latencies)
      ..remove(originalTag)
      ..remove(renamedTo);
    final health = Map<String, List<bool>>.of(state.health)
      ..remove(originalTag)
      ..remove(renamedTo);
    final selections = renamed
        ? {
            for (final entry in state.groupSelections.entries)
              entry.key: entry.value == originalTag ? renamedTo : entry.value,
          }
        : state.groupSelections;
    state = state.copyWith(
      subscriptions: subs,
      customRules: rewritten.rules,
      scenes: rewritten.scenes,
      customGroups: rewritten.groups,
      settings: rewritten.settings,
      latencies: latencies,
      health: health,
      groupSelections: selections,
    );
    _latencyMeasuredAt
      ..remove(originalTag)
      ..remove(renamedTo);
    _persist();
    unawaited(_persistLatencyCache());
    _scheduleRuntimeApply();
    _notify(_l10n.node_arg0_updated_8676cb(l10nArg(renamedTo)));
  }

  /// Removes a single node from its subscription. Empty manual subscriptions
  /// are removed together with the node; references are rewritten safely.
  void removeNode(String tag) {
    _latencyTests.cancel();
    final sub = state.subscriptions
        .where((s) => s.nodes.any((n) => n.tag == tag))
        .firstOrNull;
    if (sub == null) return;
    final remaining = sub.nodes.where((n) => n.tag != tag).toList();
    final nextSubs = <Subscription>[];
    for (final s in state.subscriptions) {
      if (s.id != sub.id) {
        nextSubs.add(s);
      } else if (s.kind == SubscriptionKind.manual && remaining.isEmpty) {
        // Drop an empty manual subscription entirely.
      } else {
        nextSubs.add(s.copyWith(nodes: remaining, updatedAt: DateTime.now()));
      }
    }
    final rewritten = _rewriteNodeReferences(
      subscriptions: nextSubs,
      rules: state.customRules,
      scenes: state.scenes,
      groups: state.customGroups,
      settings: state.settings,
      renamed: const {},
      removed: {tag},
    );
    state = state.copyWith(
      subscriptions: nextSubs,
      customRules: rewritten.rules,
      scenes: rewritten.scenes,
      customGroups: rewritten.groups,
      settings: rewritten.settings,
      latencies: Map<String, int?>.of(state.latencies)..remove(tag),
      health: Map<String, List<bool>>.of(state.health)..remove(tag),
      groupSelections: {
        for (final entry in state.groupSelections.entries)
          if (entry.value != tag) entry.key: entry.value,
      },
    );
    _latencyMeasuredAt.remove(tag);
    _persist();
    unawaited(_persistLatencyCache());
    _scheduleRuntimeApply();
    _notify(_l10n.node_arg0_removed_43274a(l10nArg(tag)));
  }

  Future<void> updateAllSubscriptions() async {
    if (_updatingAllSubs) return;
    final remote = state.subscriptions.where((s) => s.url != null).toList();
    if (remote.isEmpty) {
      _notify(
        _l10n.no_remote_subscriptions_to_update_7d8fbf,
        error: true,
      );
      return;
    }
    _updatingAllSubs = true;
    var ok = 0;
    var failed = 0;
    try {
      for (final sub in remote) {
        final updated = await updateSubscription(
          sub.id,
          silent: true,
          apply: false,
        );
        if (updated) {
          ok++;
        } else {
          failed++;
        }
      }
    } finally {
      _updatingAllSubs = false;
    }
    _scheduleRuntimeApply();
    _notify(
      failed == 0
          ? _l10n.updated_arg0_subscriptions_6d5a50(l10nArg(ok))
          : _l10n.updated_arg0_failed_arg1_b7d60b(l10nArg(ok), l10nArg(failed)),
      error: ok == 0,
    );
  }

  @override
  Future<void> checkAutoUpdateSubscriptions() async {
    if (_autoUpdatingSubs) return;
    final now = DateTime.now();
    final stale = state.subscriptions.where((s) {
      if (s.url == null || !s.enabled) return false;
      final minutes = s.autoUpdateMinutes;
      if (minutes <= 0) return false;
      return now.difference(s.updatedAt) > Duration(minutes: minutes);
    }).toList();
    if (stale.isEmpty) return;
    _autoUpdatingSubs = true;
    var changed = false;
    try {
      for (final sub in stale) {
        final before = state.subscriptions
            .where((s) => s.id == sub.id)
            .firstOrNull;
        if (before == null) continue;
        final beforeStamp = before.updatedAt;
        await updateSubscription(sub.id, silent: true, apply: false);
        final after = state.subscriptions
            .where((s) => s.id == sub.id)
            .firstOrNull;
        if (after != null && after.updatedAt != beforeStamp) changed = true;
      }
      if (changed) {
        _engine.appendLog('info', 'Subscriptions auto-updated', 'app');
        _scheduleRuntimeApply();
      }
    } finally {
      _autoUpdatingSubs = false;
    }
  }

}
