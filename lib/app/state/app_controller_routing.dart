part of 'app_controller.dart';

mixin _AppControllerRouting on _AppControllerBase {
  // ---------------------------------------------------------------------------
  // Rule sets
  // ---------------------------------------------------------------------------

  @override
  void _refreshRuleSetAvailability() {
    final map = <String, String>{
      for (final entry in RuleSetCatalog.entries)
        entry.id: _ruleSets.isAvailable(entry.id) ? 'ok' : 'idle',
      for (final c in state.customRuleSets)
        c.id: _ruleSets.isAvailable(c.id) ? 'ok' : 'idle',
    };
    state = state.copyWith(ruleSetStatus: map);
  }

  Set<String> _neededRuleSetIds() {
    return <String>{
      for (final scene in state.scenes)
        if (scene.enabled) ...scene.ruleSetIds,
    };
  }

  @override
  Future<void> _prefetchMissingRuleSets() async {
    if (!state.settings.useRuleSets) return;
    // On a cold start without an active proxy, rule-set CDNs are often
    // unreachable. Wait for a connection and download through the tunnel
    // instead of burning timeouts on direct requests.
    if (state.engineStatus != EngineStatus.connected) return;
    final missing = _neededRuleSetIds()
        .where((id) => !_ruleSets.isAvailable(id))
        .toSet();
    if (missing.isEmpty) return;
    await updateRuleSets(only: missing, notify: false);
  }

  @override
  Future<void> _ensureRuleSetsOnConnect() async {
    if (_coreRuleSetsCheckedOnConnect) return;
    if (!state.settings.useRuleSets) return;
    _coreRuleSetsCheckedOnConnect = true;
    final allNeeded = _neededRuleSetIds();
    final needed = state.settings.proxyMode == ProxyMode.rule
        ? allNeeded
        : allNeeded.intersection(const {'geosite-cn', 'geoip-cn'});
    final missing = needed
        .where((id) => !_ruleSets.isAvailable(id))
        .toSet();
    if (missing.isEmpty) return;
    // Now that the local mixed port is active, retry every missing rule-set
    // needed by enabled scenes (not only the CN pair) through the proxy.
    await updateRuleSets(only: missing, notify: false);
  }

  @override
  Future<void> updateRuleSets({Set<String>? only, bool notify = true}) async {
    if (_updatingRuleSets) {
      if (only != null) _pendingRuleSetUpdates.addAll(only);
      if (notify) _notify(_l10n.rule_sets_are_already_updating_97c7ed);
      return;
    }
    _updatingRuleSets = true;
    _refreshRuleSetAvailability();
    try {
      final result = await _ruleSets.updateAll(
        only: only,
        customRuleSets: state.customRuleSets,
        onProgress: (id, status) {
          state = state.copyWith(
            ruleSetStatus: {...state.ruleSetStatus, id: status},
          );
        },
      );
      state = state.copyWith(lastRuleSetUpdate: DateTime.now());
      _refreshRuleSetAvailability();
      if (notify) {
        _notify(
          result.failed.isEmpty
              ? _l10n.rule_sets_updated_arg0_7923fb(l10nArg(result.downloaded.length))
              : _l10n.rule_sets_updated_arg0_ok_arg1_faile_85372b(l10nArg(result.downloaded.length), l10nArg(result.failed.length)),
          error: result.downloaded.isEmpty && result.failed.isNotEmpty,
        );
      }
      if (result.downloaded.isNotEmpty) {
        await _applyRuntimeChanges();
      }
    } finally {
      _updatingRuleSets = false;
      if (_pendingRuleSetUpdates.isNotEmpty) {
        final pending = Set<String>.of(_pendingRuleSetUpdates);
        _pendingRuleSetUpdates.clear();
        unawaited(updateRuleSets(only: pending, notify: true));
      }
    }
  }

  Future<void> addCustomRuleSet({
    required String name,
    required String url,
  }) async {
    final trimmedUrl = url.trim();
    final uri = Uri.tryParse(trimmedUrl);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      _notify(
        _l10n.enter_a_valid_http_s_rule_set_url_19d391,
        error: true,
      );
      return;
    }
    final trimmedName = name.trim();
    final rs = CustomRuleSet(
      id: newId('rs'),
      name: trimmedName.isEmpty ? (uri.host) : trimmedName,
      url: trimmedUrl,
    );
    state = state.copyWith(customRuleSets: [...state.customRuleSets, rs]);
    _persist();
    _refreshRuleSetAvailability();
    await updateRuleSets(only: {rs.id}, notify: true);
  }

  void removeCustomRuleSet(String id) {
    _ruleSets.remove(id);
    final nextScenes = state.scenes
        .map(
          (s) => s.ruleSetIds.contains(id)
              ? s.copyWith(
                  ruleSetIds: s.ruleSetIds.where((e) => e != id).toList(),
                )
              : s,
        )
        .toList();
    state = state.copyWith(
      customRuleSets: state.customRuleSets.where((c) => c.id != id).toList(),
      scenes: nextScenes,
    );
    _persist();
    _refreshRuleSetAvailability();
    _scheduleRuntimeApply();
    _notify(_l10n.custom_rule_set_removed_6f3cab);
  }

  // ---------------------------------------------------------------------------
  // Scenes, custom rules, final policy
  // ---------------------------------------------------------------------------

  void updateScene(SceneCard scene) {
    state = state.copyWith(
      scenes: state.scenes.map((s) => s.id == scene.id ? scene : s).toList(),
    );
    _persist();
    _scheduleRuntimeApply();
    if (scene.enabled && state.settings.useRuleSets) {
      final missing = scene.ruleSetIds
          .where((id) => !_ruleSets.isAvailable(id))
          .toSet();
      if (missing.isNotEmpty) {
        unawaited(updateRuleSets(only: missing, notify: false));
      }
    }
  }

  void toggleScene(String id) {
    final scene = state.sceneById(id);
    if (scene == null) return;
    updateScene(scene.copyWith(enabled: !scene.enabled));
  }

  void addScene(SceneCard scene) {
    state = state.copyWith(scenes: [...state.scenes, scene]);
    _persist();
    _scheduleRuntimeApply();
    if (scene.enabled && state.settings.useRuleSets) {
      final missing = scene.ruleSetIds
          .where((id) => !_ruleSets.isAvailable(id))
          .toSet();
      if (missing.isNotEmpty) {
        unawaited(updateRuleSets(only: missing, notify: false));
      }
    }
  }

  void deleteScene(String id) {
    final scene = state.sceneById(id);
    if (scene == null || scene.builtin) return;
    state = state.copyWith(
      scenes: state.scenes.where((s) => s.id != id).toList(),
    );
    _persist();
    _scheduleRuntimeApply();
  }

  void setFinalTarget(RouteTarget target) {
    if (state.settings.finalTarget == target) return;
    state = state.copyWith(
      settings: state.settings.copyWith(finalTarget: target),
    );
    _persist();
    _scheduleRuntimeApply();
  }

  void addCustomRule(CustomRule rule) {
    state = state.copyWith(customRules: [...state.customRules, rule]);
    _persist();
    _scheduleRuntimeApply();
  }

  void updateCustomRule(CustomRule rule) {
    state = state.copyWith(
      customRules: state.customRules
          .map((r) => r.id == rule.id ? rule : r)
          .toList(),
    );
    _persist();
    _scheduleRuntimeApply();
  }

  void toggleCustomRule(String id) {
    final rule = state.customRules.where((r) => r.id == id).firstOrNull;
    if (rule == null) return;
    updateCustomRule(rule.copyWith(enabled: !rule.enabled));
  }

  void deleteCustomRule(String id) {
    state = state.copyWith(
      customRules: state.customRules.where((r) => r.id != id).toList(),
    );
    _persist();
    _scheduleRuntimeApply();
  }

  /// [newIndex] follows the modern `onReorderItem` contract: it is already
  /// adjusted for the removed item.
  void reorderCustomRules(int oldIndex, int newIndex) {
    if (oldIndex < 0 || oldIndex >= state.customRules.length) return;
    final next = List<CustomRule>.of(state.customRules);
    final item = next.removeAt(oldIndex);
    final target = newIndex.clamp(0, next.length);
    next.insert(target, item);
    state = state.copyWith(customRules: next);
    _persist();
    _scheduleRuntimeApply();
  }

  void setCustomRuleOrder(List<CustomRule> ordered) {
    state = state.copyWith(customRules: ordered);
    _persist();
    _scheduleRuntimeApply();
  }

  // ---------------------------------------------------------------------------
  // One-tap routing from live connections
  // ---------------------------------------------------------------------------

  RuleMatcher? _matcherForConnection(ConnectionInfo c) {
    final host = (c.host.isNotEmpty ? c.host : c.destinationIp)
        .trim()
        .toLowerCase();
    if (host.isEmpty) return null;
    if (RouteInspector.isIpLiteral(host)) {
      return RuleMatcher(
        MatchKind.ipCidr,
        host.contains(':') ? '$host/128' : '$host/32',
      );
    }
    return RuleMatcher(MatchKind.domainSuffix, host);
  }

  void addRuleForConnection(ConnectionInfo c, RouteTarget target) {
    final matcher = _matcherForConnection(c);
    if (matcher == null) {
      _notify(
        _l10n.this_connection_has_no_domain_or_ip_24f598,
        error: true,
      );
      return;
    }
    final dup = state.customRules.any(
      (r) => r.matchers.contains(matcher) && r.target == target,
    );
    if (dup) {
      _notify(_l10n.an_identical_rule_already_exists_dd2c68);
      return;
    }
    final rule = CustomRule(
      id: newId('rule'),
      enabled: true,
      matchers: [matcher],
      target: target,
      note: c.processLabel,
    );
    // Newest "always" rule goes to the top so it takes precedence immediately.
    state = state.copyWith(customRules: [rule, ...state.customRules]);
    _persist();
    _scheduleRuntimeApply();
    final targetLabel = MatchKindLabels.targetLabel(
      target,
      isZh: _isZh,
      regionLabel: (code) => Regions.byCode(code).label(_isZh),
      groupLabel: (id) => state.groupById(id)?.name ?? id,
    );
    _notify(
      _l10n.rule_added_arg0_arg1_252f6b(l10nArg(matcher.value), l10nArg(targetLabel)),
    );
  }

  // ---------------------------------------------------------------------------
  // Custom node groups & per-app routing helpers
  // ---------------------------------------------------------------------------

  void addCustomGroup(CustomNodeGroup group) {
    state = state.copyWith(customGroups: [...state.customGroups, group]);
    _persist();
    _scheduleRuntimeApply();
    _notify(_l10n.created_group_arg0_a12e6e(l10nArg(group.name)));
  }

  void updateCustomGroup(CustomNodeGroup group) {
    final next = state.customGroups
        .map((g) => g.id == group.id ? group : g)
        .toList();
    final effective = _effectiveNodes(state.subscriptions, next);
    final edited = next.where((g) => g.id == group.id).firstOrNull;
    final hasMembers =
        edited != null && edited.resolveMembers(effective).isNotEmpty;
    var nextSettings = state.settings;
    if (!hasMembers &&
        nextSettings.finalTarget.kind == TargetKind.group &&
        nextSettings.finalTarget.value == group.id) {
      nextSettings = nextSettings.copyWith(finalTarget: RouteTarget.proxy);
    }
    nextSettings = _sanitizeSelectedNode(
      nextSettings,
      state.subscriptions,
      next,
    );
    state = state.copyWith(customGroups: next, settings: nextSettings);
    _persist();
    _scheduleRuntimeApply();
    _notify(_l10n.updated_group_arg0_9601e6(l10nArg(group.name)));
  }

  void deleteCustomGroup(String id) {
    final nextGroups = state.customGroups.where((g) => g.id != id).toList();
    // Clean up any scene/rule/finalTarget that referenced this group so nothing dangles.
    final nextScenes = state.scenes
        .map(
          (s) => (s.target.kind == TargetKind.group && s.target.value == id)
              ? s.copyWith(target: RouteTarget.proxy)
              : s,
        )
        .toList();
    final nextRules = state.customRules
        .map(
          (r) => (r.target.kind == TargetKind.group && r.target.value == id)
              ? r.copyWith(target: RouteTarget.proxy)
              : r,
        )
        .toList();
    var nextSettings =
        (state.settings.finalTarget.kind == TargetKind.group &&
            state.settings.finalTarget.value == id)
        ? state.settings.copyWith(finalTarget: RouteTarget.proxy)
        : state.settings;
    if (state.settings.selectedNodeTag != null) {
      nextSettings = _sanitizeSelectedNode(
        nextSettings,
        state.subscriptions,
        nextGroups,
      );
    }
    state = state.copyWith(
      customGroups: nextGroups,
      scenes: nextScenes,
      customRules: nextRules,
      settings: nextSettings,
    );
    _persist();
    _scheduleRuntimeApply();
    _notify(_l10n.group_deleted_2baea1);
  }

  /// Adds or updates a per-app routing rule (Android `package_name` / Windows
  /// `process_name`) targeting a node, custom node group, region, direct, or reject.
  void upsertAppRule({
    required String identifier,
    required RouteTarget target,
    required MatchKind kind,
    String note = '',
  }) {
    final trimmed = identifier.trim();
    if (trimmed.isEmpty) return;
    final invalid = RouteInspector.validateMatcher(kind, trimmed, isZh: _isZh);
    if (invalid != null) {
      _notify(invalid, error: true);
      return;
    }
    final idx = state.customRules.indexWhere(
      (r) =>
          r.matchers.length == 1 &&
          r.matchers.first.kind == kind &&
          r.matchers.first.value.toLowerCase() == trimmed.toLowerCase(),
    );
    if (idx >= 0) {
      final updated = state.customRules[idx].copyWith(
        enabled: true,
        target: target,
        note: note.isNotEmpty ? note : state.customRules[idx].note,
      );
      final next = List<CustomRule>.of(state.customRules)..[idx] = updated;
      state = state.copyWith(customRules: next);
    } else {
      final rule = CustomRule(
        id: newId('rule'),
        enabled: true,
        matchers: [RuleMatcher(kind, trimmed)],
        target: target,
        note: note,
      );
      // Place per-app routes at the top so they take effect immediately.
      state = state.copyWith(customRules: [rule, ...state.customRules]);
    }
    _persist();
    _scheduleRuntimeApply();
    final label = MatchKindLabels.targetLabel(
      target,
      isZh: _isZh,
      regionLabel: (code) => Regions.byCode(code).label(_isZh),
      groupLabel: (id) => state.groupById(id)?.name ?? id,
    );
    _notify(
      _l10n.app_rule_set_arg0_arg1_6b7004(l10nArg(note.isNotEmpty ? note : trimmed), l10nArg(label)),
    );
  }

  void addMatcherToScene(String sceneId, ConnectionInfo c) {
    final scene = state.sceneById(sceneId);
    if (scene == null) return;
    final matcher = _matcherForConnection(c);
    if (matcher == null) {
      _notify(
        _l10n.this_connection_has_no_domain_or_ip_24f598,
        error: true,
      );
      return;
    }
    if (scene.matchers.contains(matcher)) {
      _notify(
        _l10n.domain_already_exists_in_arg0_6f70eb(l10nArg(scene.title(_isZh))),
      );
      return;
    }
    updateScene(scene.copyWith(matchers: [...scene.matchers, matcher]));
    _notify(
      _l10n.added_arg0_to_arg1_502fe6(l10nArg(matcher.value), l10nArg(scene.title(_isZh))),
    );
  }
}
