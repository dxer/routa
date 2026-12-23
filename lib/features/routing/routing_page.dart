import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/l10n.dart';
import '../../app/state/app_controller.dart';
import '../../app/theme/routa_theme.dart';
import '../../app/widgets/dialogs.dart';
import '../../app/widgets/routa_widgets.dart';
import '../../app/widgets/scene_icon.dart';
import '../../core/models/routing.dart';
import '../../core/routing/catalogs.dart';
import '../../core/routing/route_inspector.dart';

class RoutingPage extends ConsumerStatefulWidget {
  const RoutingPage({super.key});

  @override
  ConsumerState<RoutingPage> createState() => _RoutingPageState();
}

class _RoutingPageState extends ConsumerState<RoutingPage> {
  final _inspectCtrl = TextEditingController();
  String _inspectQuery = '';
  String _ruleFilter = 'all';

  @override
  void dispose() {
    _inspectCtrl.dispose();
    super.dispose();
  }

  void _runInspect([String? value]) {
    final q = (value ?? _inspectCtrl.text).trim();
    setState(() => _inspectQuery = q);
  }

  bool _isAppRule(CustomRule r) =>
      r.matcher.kind == MatchKind.packageName ||
      r.matcher.kind == MatchKind.processName;

  void _reorderRules(
    List<CustomRule> all,
    List<CustomRule> visible,
    int oldIndex,
    int newIndex,
    AppController controller,
  ) {
    if (_ruleFilter == 'all') {
      controller.reorderCustomRules(oldIndex, newIndex);
      return;
    }
    if (oldIndex < 0 || oldIndex >= visible.length) return;
    final moved = visible[oldIndex];
    final remaining = List<CustomRule>.of(visible)..removeAt(oldIndex);
    final target = newIndex.clamp(0, remaining.length);
    final full = List<CustomRule>.of(all)..removeWhere((r) => r.id == moved.id);
    if (remaining.isEmpty || target >= remaining.length) {
      if (remaining.isEmpty) {
        full.add(moved);
      } else {
        final lastIdx = full.indexWhere((r) => r.id == remaining.last.id);
        full.insert(lastIdx < 0 ? full.length : lastIdx + 1, moved);
      }
    } else {
      final nextIdx = full.indexWhere((r) => r.id == remaining[target].id);
      full.insert(nextIdx < 0 ? full.length : nextIdx, moved);
    }
    controller.setCustomRuleOrder(full);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appControllerProvider);
    final controller = ref.read(appControllerProvider.notifier);
    final p = context.palette;
    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 960;
    final hPad = wide ? 32.0 : 16.0;
    final enabledScenes = state.scenes.where((s) => s.enabled).length;
    final enabledRules = state.customRules.where((r) => r.enabled).length;
    final filteredRules = state.customRules.where((r) {
      switch (_ruleFilter) {
        case 'domain':
          return !_isAppRule(r);
        case 'app':
          return _isAppRule(r);
        default:
          return true;
      }
    }).toList();

    return Scaffold(
      backgroundColor: p.bg,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(hPad, wide ? 14 : 6, hPad, 36),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1120),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  RoutaPageBar(
                    leading: Navigator.of(context).canPop()
                        ? IconButton(
                            tooltip: MaterialLocalizations.of(context)
                                .backButtonTooltip,
                            onPressed: () => Navigator.of(context).maybePop(),
                            icon: Icon(Icons.arrow_back_rounded, color: p.text),
                          )
                        : null,
                    title: tr('分流', 'Routing'),
                    actions: [
                      IconButton(
                        tooltip: tr('规则集 (.srs)', 'Rule-sets (.srs)'),
                        onPressed: () => _showRuleSetsDialog(context, ref),
                        icon: Icon(
                          Icons.dataset_outlined,
                          size: 20,
                          color: p.textSecondary,
                        ),
                      ),
                      IconButton(
                        tooltip: tr('应用分流', 'Per-app rule'),
                        onPressed: () => showAppRuleEditorSheet(context, ref),
                        icon: Icon(
                          Icons.apps_rounded,
                          size: 20,
                          color: p.textSecondary,
                        ),
                      ),
                      PopupMenuButton<String>(
                        tooltip: tr('新建', 'New'),
                        onSelected: (v) {
                          if (v == 'rule') {
                            showRuleEditorSheet(context, ref);
                          } else if (v == 'scene') {
                            showSceneEditorSheet(context, ref);
                          } else if (v == 'app') {
                            showAppRuleEditorSheet(context, ref);
                          }
                        },
                        icon: Icon(
                          Icons.add_rounded,
                          size: 22,
                          color: p.textSecondary,
                        ),
                        itemBuilder: (_) => [
                          PopupMenuItem(
                            value: 'rule',
                            child: Text(tr('新建自定义规则', 'New rule')),
                          ),
                          PopupMenuItem(
                            value: 'app',
                            child: Text(tr('新建应用分流', 'New app rule')),
                          ),
                          PopupMenuItem(
                            value: 'scene',
                            child: Text(tr('新建场景卡片', 'New scene')),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  _InspectorCard(
                    controller: _inspectCtrl,
                    query: _inspectQuery,
                    onInspect: _runInspect,
                    onClear: () {
                      _inspectCtrl.clear();
                      setState(() => _inspectQuery = '');
                    },
                    state: state,
                  ),
                  const SizedBox(height: 18),
                  SectionHeader(
                    title: trArgs('场景 ({0}/{1})', 'Scenes ({0}/{1})', [
                      enabledScenes,
                      state.scenes.length,
                    ]),
                    trailing: TextButton.icon(
                      onPressed: () => showSceneEditorSheet(context, ref),
                      style: TextButton.styleFrom(
                        foregroundColor: p.accent,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        minimumSize: const Size(0, 40),
                      ),
                      icon: const Icon(Icons.add_rounded, size: 16),
                      label: Text(
                        tr('新建', 'New'),
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final cols = constraints.maxWidth >= 900
                          ? 3
                          : (constraints.maxWidth >= 330 ? 2 : 1);
                      const spacing = 12.0;
                      final itemW =
                          (constraints.maxWidth - spacing * (cols - 1)) / cols;
                      return Wrap(
                        spacing: spacing,
                        runSpacing: spacing,
                        children: [
                          for (final scene in state.scenes)
                            SizedBox(
                              width: itemW,
                              child: _SceneCardTile(
                                scene: scene,
                                state: state,
                                onToggle: () =>
                                    controller.toggleScene(scene.id),
                                onEdit: () => showSceneEditorSheet(
                                  context,
                                  ref,
                                  scene: scene,
                                ),
                                onPickTarget: () async {
                                  final picked = await pickRouteTarget(
                                    context,
                                    ref,
                                    current: scene.target,
                                  );
                                  if (picked != null) {
                                    controller.updateScene(
                                      scene.copyWith(target: picked),
                                    );
                                  }
                                },
                              ),
                            ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 20),
                  SectionHeader(
                    title: trArgs('自定义规则 ({0}/{1})', 'Custom rules ({0}/{1})', [
                      enabledRules,
                      state.customRules.length,
                    ]),
                    trailing: TextButton.icon(
                      onPressed: () => showRuleEditorSheet(context, ref),
                      style: TextButton.styleFrom(
                        foregroundColor: p.accent,
                        visualDensity: VisualDensity.compact,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 2,
                        ),
                        minimumSize: Size.zero,
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      icon: const Icon(Icons.add_rounded, size: 16),
                      label: Text(
                        tr('添加', 'Add'),
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  if (state.customRules.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          _RuleFilterChip(
                            label: tr('全部', 'All'),
                            active: _ruleFilter == 'all',
                            onTap: () => setState(() => _ruleFilter = 'all'),
                          ),
                          const SizedBox(width: 6),
                          _RuleFilterChip(
                            label: tr('域名与 IP', 'Domain / IP'),
                            active: _ruleFilter == 'domain',
                            onTap: () => setState(() => _ruleFilter = 'domain'),
                          ),
                          const SizedBox(width: 6),
                          _RuleFilterChip(
                            label: tr('应用分流', 'Per-app'),
                            active: _ruleFilter == 'app',
                            onTap: () => setState(() => _ruleFilter = 'app'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  if (state.customRules.isEmpty)
                    RoutaCard(
                      padding: const EdgeInsets.all(16),
                      child: Row(
                        children: [
                          Icon(
                            Icons.playlist_add_rounded,
                            size: 20,
                            color: p.muted,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              tr('暂无自定义规则', 'No custom rules'),
                              style: TextStyle(
                                fontSize: 13.5,
                                color: p.textSecondary,
                              ),
                            ),
                          ),
                          RoutaButton(
                            label: tr('应用分流', 'App rule'),
                            variant: RoutaButtonVariant.outline,
                            compact: true,
                            onPressed: () =>
                                showAppRuleEditorSheet(context, ref),
                          ),
                        ],
                      ),
                    )
                  else if (filteredRules.isEmpty)
                    RoutaCard(
                      padding: const EdgeInsets.all(14),
                      child: Text(
                        tr('该筛选下暂无规则', 'No rules match this filter'),
                        style: TextStyle(fontSize: 13, color: p.muted),
                      ),
                    )
                  else
                    ReorderableListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      buildDefaultDragHandles: false,
                      itemCount: filteredRules.length,
                      onReorderItem: (oldIndex, newIndex) => _reorderRules(
                        state.customRules,
                        filteredRules,
                        oldIndex,
                        newIndex,
                        controller,
                      ),
                      proxyDecorator: (child, index, animation) => Material(
                        color: Colors.transparent,
                        elevation: 0,
                        child: child,
                      ),
                      itemBuilder: (context, index) {
                        final rule = filteredRules[index];
                        return Padding(
                          key: ValueKey(rule.id),
                          padding: const EdgeInsets.only(bottom: 7),
                          child: _RuleTile(
                            rule: rule,
                            index: index,
                            state: state,
                            onToggle: () =>
                                controller.toggleCustomRule(rule.id),
                            onEdit: () =>
                                showRuleEditorSheet(context, ref, rule: rule),
                            onDelete: () =>
                                controller.deleteCustomRule(rule.id),
                          ),
                        );
                      },
                    ),
                  const SizedBox(height: 12),
                  _FinalPolicyCard(
                    state: state,
                    onPick: () async {
                      final picked = await pickRouteTarget(
                        context,
                        ref,
                        current: state.settings.finalTarget,
                      );
                      if (picked != null) controller.setFinalTarget(picked);
                    },
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Compact route inspector
// -----------------------------------------------------------------------------

class _InspectorCard extends StatelessWidget {
  const _InspectorCard({
    required this.controller,
    required this.query,
    required this.onInspect,
    required this.onClear,
    required this.state,
  });

  final TextEditingController controller;
  final String query;
  final ValueChanged<String?> onInspect;
  final VoidCallback onClear;
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    RouteVerdict? verdict;
    if (query.isNotEmpty) {
      final parsed = RouteInspector.parseQuery(query);
      if (parsed.$1.isNotEmpty) {
        verdict = RouteInspector.inspect(
          query: query,
          settings: state.settings,
          scenes: state.scenes,
          customRules: state.customRules,
          finalTarget: state.settings.finalTarget,
          availableRuleSets: {
            for (final e in state.ruleSetStatus.entries)
              if (e.value == 'ok') e.key,
          },
          useRuleSets: state.settings.useRuleSets,
        );
      }
    }
    final invalid =
        query.isNotEmpty && (verdict == null || verdict.host.isEmpty);

    return RoutaCard(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: controller,
                  onSubmitted: onInspect,
                  onChanged: (v) {
                    if (v.trim().isEmpty) onClear();
                  },
                  style: TextStyle(
                    fontFamily: RoutaTheme.monoFont,
                    fontSize: 13,
                  ),
                  decoration: InputDecoration(
                    hintText: tr('输入域名或 IP 检测分流', 'Inspect domain or IP'),
                    prefixIcon: Icon(
                      Icons.travel_explore_rounded,
                      size: 18,
                      color: p.muted,
                    ),
                    suffixIcon: controller.text.isEmpty
                        ? null
                        : IconButton(
                            icon: Icon(
                              Icons.close_rounded,
                              size: 16,
                              color: p.muted,
                            ),
                            onPressed: onClear,
                          ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              RoutaButton(
                label: tr('检测', 'Test'),
                compact: true,
                onPressed: () => onInspect(controller.text),
              ),
            ],
          ),
          if (query.isEmpty && controller.text.trim().isEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final sample in const [
                  'openai.com',
                  'github.com',
                  'bilibili.com',
                ])
                  InkWell(
                    borderRadius: BorderRadius.circular(RoutaTheme.radiusSm),
                    onTap: () {
                      controller.text = sample;
                      onInspect(sample);
                    },
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        color: p.surfaceAlt,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.search_rounded, size: 12, color: p.muted),
                          const SizedBox(width: 4),
                          Text(
                            sample,
                            style: TextStyle(
                              fontSize: 11.5,
                              fontFamily: RoutaTheme.monoFont,
                              color: p.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ],
          if (invalid) ...[
            const SizedBox(height: 8),
            Text(
              tr('请输入有效域名或 IP', 'Enter a valid domain or IP'),
              style: TextStyle(fontSize: 12, color: p.danger),
            ),
          ] else if (verdict != null) ...[
            const SizedBox(height: 10),
            _RouteChain(verdict: verdict, state: state),
          ],
        ],
      ),
    );
  }
}

class _RouteChain extends StatelessWidget {
  const _RouteChain({required this.verdict, required this.state});
  final RouteVerdict verdict;
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isZh = context.isZh;
    final visual = targetVisual(context, verdict.target, state);

    final String matchText = switch (verdict.stage) {
      'custom' => tr('自定义规则', 'Custom rule'),
      'scene-inline' => verdict.scene?.title(isZh) ?? (tr('场景', 'Scene')),
      'scene-ruleset' => '${verdict.scene?.title(isZh) ?? ''} (.srs)',
      'runtime' => tr('应用/进程规则（运行时判定）', 'App/process rule (runtime)'),
      'final' => tr('兜底策略', 'Final'),
      'global' => tr('全局模式', 'Global'),
      _ => tr('直连模式', 'Direct'),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(RoutaTheme.radiusSm),
      ),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          RoutaPill(
            label:
                verdict.host + (verdict.port != null ? ':${verdict.port}' : ''),
            color: p.textSecondary,
            mono: true,
            maxWidth: 160,
          ),
          Icon(Icons.arrow_forward_rounded, size: 14, color: p.muted),
          RoutaPill(
            label: matchText,
            color:
                (verdict.stage == 'scene-ruleset' || verdict.stage == 'runtime')
                ? p.warning
                : p.accent,
            maxWidth: 190,
          ),
          Icon(Icons.arrow_forward_rounded, size: 14, color: p.muted),
          RoutaPill(
            label: targetLabel(context, state, verdict.target),
            color: visual.color,
            icon: visual.icon,
            maxWidth: 160,
          ),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Compact scene tile (FlClash-style Bento card)
// -----------------------------------------------------------------------------

class _SceneCardTile extends StatelessWidget {
  const _SceneCardTile({
    required this.scene,
    required this.state,
    required this.onToggle,
    required this.onEdit,
    required this.onPickTarget,
  });

  final SceneCard scene;
  final AppState state;
  final VoidCallback onToggle;
  final VoidCallback onEdit;
  final VoidCallback onPickTarget;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isZh = context.isZh;
    final visual = targetVisual(context, scene.target, state);
    final enabled = scene.enabled;
    final ruleCount = scene.matchers.length + scene.ruleSetIds.length;
    final readyRules = scene.ruleSetIds
        .where((id) => state.ruleSetStatus[id] == 'ok')
        .length;
    final allRulesReady =
        scene.ruleSetIds.isEmpty || readyRules == scene.ruleSetIds.length;

    return Opacity(
      opacity: enabled ? 1 : 0.65,
      child: RoutaCard(
        padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
        color: enabled ? null : p.surfaceAlt,
        onTap: onEdit,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                SceneIcon(scene: scene, size: 40),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    scene.title(isZh),
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 15,
                      color: p.text,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Transform.scale(
                  scale: 0.88,
                  alignment: Alignment.centerRight,
                  child: Switch(value: enabled, onChanged: (_) => onToggle()),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(RoutaTheme.radiusXs),
                      onTap: onPickTarget,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: visual.color.withValues(
                            alpha: p.isDark ? 0.16 : 0.11,
                          ),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(visual.icon, size: 12, color: visual.color),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                targetLabel(context, state, scene.target),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: visual.color,
                                ),
                              ),
                            ),
                            Icon(
                              Icons.arrow_drop_down_rounded,
                              size: 15,
                              color: visual.color,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                Tooltip(
                  message: scene.description(isZh),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: p.surfaceAlt,
                      borderRadius: BorderRadius.circular(RoutaTheme.radiusXs),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 5.5,
                          height: 5.5,
                          decoration: BoxDecoration(
                            color: allRulesReady ? p.success : p.muted,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          '$ruleCount',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: p.textSecondary,
                            fontFeatures: RoutaTheme.tabular,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Custom rules (overflow-safe)
// -----------------------------------------------------------------------------

class _RuleTile extends StatelessWidget {
  const _RuleTile({
    required this.rule,
    required this.index,
    required this.state,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
  });

  final CustomRule rule;
  final int index;
  final AppState state;
  final VoidCallback onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isZh = context.isZh;
    final visual = targetVisual(context, rule.target, state);
    return Opacity(
      opacity: rule.enabled ? 1 : 0.58,
      child: RoutaCard(
        padding: const EdgeInsets.fromLTRB(8, 10, 4, 10),
        borderRadius: BorderRadius.circular(20),
        color: rule.enabled ? null : p.surfaceAlt,
        onTap: onEdit,
        child: Row(
          children: [
            ReorderableDragStartListener(
              index: index,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                child: Icon(
                  Icons.drag_indicator_rounded,
                  size: 18,
                  color: p.borderStrong,
                ),
              ),
            ),
            InkWell(
              borderRadius: BorderRadius.circular(RoutaTheme.radiusMd),
              onTap: onToggle,
              child: Padding(
                padding: const EdgeInsets.all(4),
                child: Icon(
                  rule.enabled
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 18,
                  color: rule.enabled ? p.accent : p.muted,
                ),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      RoutaPill(
                        label: MatchKindLabels.label(rule.matcher.kind, isZh),
                        color: p.textSecondary,
                        fontSize: 10,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          rule.matcher.value,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            fontFamily: RoutaTheme.monoFont,
                            color: p.text,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Icon(
                        Icons.subdirectory_arrow_right_rounded,
                        size: 12,
                        color: visual.color,
                      ),
                      const SizedBox(width: 2),
                      Flexible(
                        child: Text(
                          targetLabel(context, state, rule.target),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: visual.color,
                          ),
                        ),
                      ),
                      if (rule.note.isNotEmpty) ...[
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            '· ${rule.note}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: 11, color: p.muted),
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            PopupMenuButton<String>(
              icon: Icon(Icons.more_vert_rounded, size: 18, color: p.muted),
              onSelected: (v) {
                if (v == 'edit') {
                  onEdit();
                } else if (v == 'delete') {
                  onDelete();
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(value: 'edit', child: Text(tr('编辑', 'Edit'))),
                PopupMenuItem(
                  value: 'delete',
                  child: Text(
                    tr('删除', 'Delete'),
                    style: TextStyle(color: p.danger),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RuleFilterChip extends StatelessWidget {
  const _RuleFilterChip({
    required this.label,
    required this.active,
    required this.onTap,
  });
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ChoiceChip(
      selected: active,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      label: Text(label),
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
        color: active ? p.accent : p.textSecondary,
      ),
      backgroundColor: p.surfaceAlt,
      selectedColor: p.accentSoft,
      side: const BorderSide(color: Colors.transparent),
      shape: const StadiumBorder(),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }
}

class _FinalPolicyCard extends StatelessWidget {
  const _FinalPolicyCard({required this.state, required this.onPick});
  final AppState state;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final target = state.settings.finalTarget;
    final visual = targetVisual(context, target, state);
    return RoutaCard(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      onTap: onPick,
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: p.accentSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.flag_outlined, size: 20, color: p.accent),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              tr('兜底策略', 'Final policy'),
              style: TextStyle(
                fontWeight: FontWeight.w500,
                fontSize: 15,
                color: p.text,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          RoutaPill(
            label: targetLabel(context, state, target),
            color: visual.color,
            icon: visual.icon,
            maxWidth: 160,
          ),
          const SizedBox(width: 2),
          Icon(Icons.chevron_right_rounded, size: 18, color: p.muted),
        ],
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Rule-set manager sheet
// -----------------------------------------------------------------------------

Future<void> _showRuleSetsDialog(BuildContext context, WidgetRef ref) {
  return showEditorPage<void>(context, (_) => const _RuleSetsSheet());
}

class _RuleSetsSheet extends ConsumerWidget {
  const _RuleSetsSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appControllerProvider);
    final controller = ref.read(appControllerProvider.notifier);
    final p = context.palette;
    final isZh = context.isZh;
    final entries = RuleSetCatalog.entries;
    final custom = state.customRuleSets;
    final total = entries.length + custom.length;
    final available =
        entries.where((e) => state.ruleSetStatus[e.id] == 'ok').length +
        custom.where((c) => state.ruleSetStatus[c.id] == 'ok').length;
    final busy = state.ruleSetStatus.values.any((s) => s == 'downloading');
    final height = MediaQuery.of(context).size.height * 0.78;

    return SizedBox(
      height: height,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 12, 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    trArgs('规则集 ({0}/{1})', 'Rule-sets ({0}/{1})', [
                      available,
                      total,
                    ]),
                    style: context.texts.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  tooltip: tr('添加自定义 .srs', 'Add custom .srs'),
                  onPressed: () =>
                      _showAddCustomRuleSetDialog(context, controller),
                  icon: Icon(
                    Icons.add_link_rounded,
                    size: 20,
                    color: p.textSecondary,
                  ),
                ),
                RoutaButton(
                  label: tr('更新', 'Update'),
                  icon: Icons.cloud_download_outlined,
                  variant: RoutaButtonVariant.tonal,
                  compact: true,
                  busy: busy,
                  onPressed: busy ? null : () => controller.updateRuleSets(),
                ),
                const SizedBox(width: 4),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close_rounded, color: p.muted),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: p.border),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
              itemCount: total,
              separatorBuilder: (_, _) => const SizedBox(height: 6),
              itemBuilder: (context, index) {
                final isCustom = index >= entries.length;
                final id = isCustom
                    ? custom[index - entries.length].id
                    : entries[index].id;
                final name = isCustom
                    ? custom[index - entries.length].name
                    : entries[index].name(isZh);
                final subtitle = isCustom
                    ? custom[index - entries.length].url
                    : entries[index].fileName;
                final status = state.ruleSetStatus[id] ?? 'idle';
                final (icon, color, label) = switch (status) {
                  'ok' => (
                    Icons.check_circle_rounded,
                    p.accent,
                    tr('已缓存', 'Cached'),
                  ),
                  'downloading' => (
                    Icons.downloading_rounded,
                    p.warning,
                    tr('下载中', 'Loading'),
                  ),
                  'failed' => (
                    Icons.error_outline_rounded,
                    p.danger,
                    tr('失败', 'Failed'),
                  ),
                  _ => (
                    Icons.cloud_download_outlined,
                    p.muted,
                    tr('未缓存', 'Remote'),
                  ),
                };
                return Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: p.surfaceAlt,
                    borderRadius: BorderRadius.circular(RoutaTheme.radiusSm),
                  ),
                  child: Row(
                    children: [
                      Icon(icon, size: 17, color: color),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w600,
                                      fontSize: 13.5,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (isCustom) ...[
                                  const SizedBox(width: 6),
                                  RoutaPill(
                                    label: tr('自定义', 'Custom'),
                                    color: p.accent,
                                    fontSize: 9.5,
                                  ),
                                ],
                              ],
                            ),
                            Text(
                              subtitle,
                              style: TextStyle(
                                fontSize: 11,
                                color: p.muted,
                                fontFamily: RoutaTheme.monoFont,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: color,
                        ),
                      ),
                      if (isCustom)
                        IconButton(
                          tooltip: tr('删除', 'Delete'),
                          visualDensity: VisualDensity.compact,
                          onPressed: () async {
                            final ok = await showConfirmDialog(
                              context,
                              title: tr('删除自定义规则集？', 'Delete custom rule-set?'),
                              message: tr(
                                '引用该规则集的场景将自动解除绑定。',
                                'Scenes referencing it will be unbound.',
                              ),
                              confirmLabel: tr('删除', 'Delete'),
                              danger: true,
                            );
                            if (ok) controller.removeCustomRuleSet(id);
                          },
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            size: 18,
                            color: p.danger,
                          ),
                        ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

Future<void> _showAddCustomRuleSetDialog(
  BuildContext context,
  AppController controller,
) async {
  final result = await showEditorPage<({String name, String url})>(
    context,
    (_) => const _CustomRuleSetDialog(),
  );
  if (result != null) {
    await controller.addCustomRuleSet(name: result.name, url: result.url);
  }
}

class _CustomRuleSetDialog extends StatefulWidget {
  const _CustomRuleSetDialog();

  @override
  State<_CustomRuleSetDialog> createState() => _CustomRuleSetDialogState();
}

class _CustomRuleSetDialogState extends State<_CustomRuleSetDialog> {
  final _nameCtrl = TextEditingController();
  final _urlCtrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _urlCtrl.dispose();
    super.dispose();
  }

  void _submit() {
    final url = _urlCtrl.text.trim();
    final uri = Uri.tryParse(url);
    if (uri == null ||
        (uri.scheme != 'http' && uri.scheme != 'https') ||
        uri.host.isEmpty) {
      setState(
        () => _error = tr(
          '请输入有效的 http(s) .srs 链接',
          'Enter a valid http(s) .srs URL',
        ),
      );
      return;
    }
    Navigator.of(context).pop((name: _nameCtrl.text.trim(), url: url));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return RoutaSubpageScaffold(
      title: tr('添加自定义规则集', 'Add custom rule-set'),
      bottom: RoutaButton(
        label: tr('添加并下载', 'Add & download'),
        icon: Icons.download_rounded,
        expand: true,
        onPressed: _submit,
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          TextField(
            controller: _nameCtrl,
            autofocus: true,
            decoration: InputDecoration(
              labelText: tr('名称（可选）', 'Name (optional)'),
              hintText: tr('例如 我的流媒体规则', 'e.g. My streaming rules'),
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _urlCtrl,
            keyboardType: TextInputType.url,
            maxLines: 3,
            minLines: 1,
            style: TextStyle(fontFamily: RoutaTheme.monoFont, fontSize: 12),
            decoration: const InputDecoration(
              labelText: '.srs URL',
              hintText: 'https://example.com/rules.srs',
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: TextStyle(color: p.danger, fontSize: 12.5)),
          ],
          const SizedBox(height: 12),
          Text(
            tr(
              '支持任意远程二进制 .srs 规则集，添加后自动下载并可绑定到场景。',
              'Any remote binary .srs rule-set; it will be downloaded and can be bound to scenes.',
            ),
            style: TextStyle(fontSize: 12.5, color: p.muted, height: 1.45),
          ),
        ],
      ),
    );
  }
}
