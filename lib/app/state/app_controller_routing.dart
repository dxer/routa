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
    final missing = _neededRuleSetIds()
        .where((id) => !_ruleSets.isAvailable(id))
        .toSet();
    if (missing.isEmpty) return;
    await updateRuleSets(only: missing, notify: false);
  }

  @override
  Future<void> _ensureCoreRuleSetsOnConnect() async {
    if (_coreRuleSetsCheckedOnConnect) return;
    if (!state.settings.useRuleSets ||
        state.settings.proxyMode != ProxyMode.rule) {
      return;
    }
    final needed = _neededRuleSetIds();
    final missing = const [
      'geosite-cn',
      'geoip-cn',
    ].where((id) => needed.contains(id) && !_ruleSets.isAvailable(id)).toSet();
    if (missing.isEmpty) {
      _coreRuleSetsCheckedOnConnect = true;
      return;
    }
    _coreRuleSetsCheckedOnConnect = true;
    await updateRuleSets(only: missing, notify: false);
  }

  @override
  Future<void> updateRuleSets({Set<String>? only, bool notify = true}) async {
    if (_updatingRuleSets) {
      if (only != null) _pendingRuleSetUpdates.addAll(only);
      if (notify) _notify(_t('规则集正在更新中…', 'Rule-sets are already updating…'));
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
              ? _ta('规则集更新完成：{0} 个', 'Rule-sets updated: {0}', [
                  result.downloaded.length,
                ])
              : _ta(
                  '规则集更新完成：成功 {0}，失败 {1}',
                  'Rule-sets updated: {0} ok, {1} failed',
                  [result.downloaded.length, result.failed.length],
                ),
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
        _t('请输入有效的 http(s) 规则集链接', 'Enter a valid http(s) rule-set URL'),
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
    _notify(_t('已删除自定义规则集', 'Custom rule-set removed'));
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
        _t('该连接没有可用的域名或 IP', 'This connection has no domain or IP'),
        error: true,
      );
      return;
    }
    final dup = state.customRules.any(
      (r) => r.matcher == matcher && r.target == target,
    );
    if (dup) {
      _notify(_t('相同规则已存在', 'An identical rule already exists'));
      return;
    }
    final rule = CustomRule(
      id: newId('rule'),
      enabled: true,
      matcher: matcher,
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
      _ta('已添加规则：{0} → {1}', 'Rule added: {0} → {1}', [
        matcher.value,
        targetLabel,
      ]),
    );
  }

  // ---------------------------------------------------------------------------
  // Custom node groups & per-app routing helpers
  // ---------------------------------------------------------------------------

  void addCustomGroup(CustomNodeGroup group) {
    state = state.copyWith(customGroups: [...state.customGroups, group]);
    _persist();
    _scheduleRuntimeApply();
    _notify(_ta('已新建节点组「{0}」', 'Created group "{0}"', [group.name]));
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
    _notify(_ta('已更新节点组「{0}」', 'Updated group "{0}"', [group.name]));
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
    _notify(_t('已删除节点组', 'Group deleted'));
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
          r.matcher.kind == kind &&
          r.matcher.value.toLowerCase() == trimmed.toLowerCase(),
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
        matcher: RuleMatcher(kind, trimmed),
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
      _ta('已设置应用分流：{0} → {1}', 'App rule set: {0} → {1}', [
        note.isNotEmpty ? note : trimmed,
        label,
      ]),
    );
  }

  void addMatcherToScene(String sceneId, ConnectionInfo c) {
    final scene = state.sceneById(sceneId);
    if (scene == null) return;
    final matcher = _matcherForConnection(c);
    if (matcher == null) {
      _notify(
        _t('该连接没有可用的域名或 IP', 'This connection has no domain or IP'),
        error: true,
      );
      return;
    }
    if (scene.matchers.contains(matcher)) {
      _notify(
        _ta('该域名已在场景「{0}」中', 'Domain already exists in "{0}"', [
          scene.title(_isZh),
        ]),
      );
      return;
    }
    updateScene(scene.copyWith(matchers: [...scene.matchers, matcher]));
    _notify(
      _ta('已将 {0} 归入「{1}」', 'Added {0} to "{1}"', [
        matcher.value,
        scene.title(_isZh),
      ]),
    );
  }
}
