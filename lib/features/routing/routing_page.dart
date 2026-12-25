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
      r.matchers.isNotEmpty &&
      r.matchers.every(
        (m) =>
            m.kind == MatchKind.packageName ||
            m.kind == MatchKind.processName,
      );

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
                    title: context.l10n.routing_94d905,
                    actions: [
                      IconButton(
                        tooltip: context.l10n.rule_sets_srs_4698e1,
                        onPressed: () => _showRuleSetsDialog(context, ref),
                        icon: Icon(
                          Icons.dataset_outlined,
                          size: 20,
                          color: p.textSecondary,
                        ),
                      ),
                      IconButton(
                        tooltip: context.l10n.per_app_rule_791e44,
                        onPressed: () => showAppRuleEditorSheet(context, ref),
                        icon: Icon(
                          Icons.apps_rounded,
                          size: 20,
                          color: p.textSecondary,
                        ),
                      ),
                      PopupMenuButton<String>(
                        tooltip: context.l10n.new_1b7a56,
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
                            child: Text(context.l10n.new_rule_1b0ced),
                          ),
                          PopupMenuItem(
                            value: 'app',
                            child: Text(context.l10n.new_app_rule_d74fa5),
                          ),
                          PopupMenuItem(
                            value: 'scene',
                            child: Text(context.l10n.new_scene_f0d5e0),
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
                    title: context.l10n.scenes_arg0_arg1_f1ce1b(l10nArg(enabledScenes), l10nArg(state.scenes.length)),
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
                        context.l10n.new_1b7a56,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final cols = constraints.maxWidth >= 900
                          ? 3
                          : (constraints.maxWidth >= 400 ? 2 : 1);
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
                                  if (picked != null && context.mounted) {
                                    final latestScene = ref
                                        .read(appControllerProvider)
                                        .scenes
                                        .firstWhere(
                                          (s) => s.id == scene.id,
                                          orElse: () => scene,
                                        );
                                    controller.updateScene(
                                      latestScene.copyWith(target: picked),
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
                    title: context.l10n.custom_rules_arg0_arg1_0e3ac8(l10nArg(enabledRules), l10nArg(state.customRules.length)),
                    trailing: TextButton.icon(
                      onPressed: () => showRuleEditorSheet(context, ref),
                      style: TextButton.styleFrom(
                        foregroundColor: p.accent,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        minimumSize: const Size(0, 40),
                        tapTargetSize: MaterialTapTargetSize.padded,
                      ),
                      icon: const Icon(Icons.add_rounded, size: 17),
                      label: Text(
                        context.l10n.add_22e278,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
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
                            label: context.l10n.all_c719bd,
                            active: _ruleFilter == 'all',
                            onTap: () => setState(() => _ruleFilter = 'all'),
                          ),
                          const SizedBox(width: 6),
                          _RuleFilterChip(
                            label: context.l10n.domain_ip_6a33c4,
                            active: _ruleFilter == 'domain',
                            onTap: () => setState(() => _ruleFilter = 'domain'),
                          ),
                          const SizedBox(width: 6),
                          _RuleFilterChip(
                            label: context.l10n.per_app_177110,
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
                              context.l10n.no_custom_rules_4f8bee,
                              style: TextStyle(
                                fontSize: 13.5,
                                color: p.textSecondary,
                              ),
                            ),
                          ),
                          RoutaButton(
                            label: context.l10n.app_rule_9387fa,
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
                        context.l10n.no_rules_match_this_filter_f3d6a9,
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
                            onDelete: () async {
                              final ok = await showConfirmDialog(
                                context,
                                title: context.l10n.delete_7a8c3e,
                                message: context.l10n.confirm_delete_custom_rule,
                                confirmLabel: context.l10n.delete_7a8c3e,
                                danger: true,
                              );
                              if (ok && context.mounted) {
                                controller.deleteCustomRule(rule.id);
                              }
                            },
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
                  decoration: routaSearchDecoration(
                    context,
                    hintText: context.l10n.inspect_domain_or_ip_0c18c2,
                    icon: Icons.travel_explore_rounded,
                    onSurface: true,
                    suffixIcon: ValueListenableBuilder<TextEditingValue>(
                      valueListenable: controller,
                      builder: (_, value, _) => value.text.isEmpty
                          ? const SizedBox.shrink()
                          : IconButton(
                              icon: Icon(
                                Icons.close_rounded,
                                size: 17,
                                color: p.muted,
                              ),
                              onPressed: onClear,
                            ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              RoutaButton(
                label: context.l10n.test_5da0ed,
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
              context.l10n.enter_a_valid_domain_or_ip_2ad9db,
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
      'custom' => context.l10n.custom_rule_0ae27e,
      'scene-inline' => verdict.scene?.title(isZh) ?? (context.l10n.scene_30372c),
      'scene-ruleset' => '${verdict.scene?.title(isZh) ?? ''} (.srs)',
      'runtime' => context.l10n.app_process_rule_runtime_d7799e,
      'final' => context.l10n.final_ce9607,
      'global' => context.l10n.global_fa0fe5,
      _ => context.l10n.direct_d8d734,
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
                            fontWeight: FontWeight.w600,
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
        borderRadius: BorderRadius.circular(RoutaTheme.radiusLg),
        color: rule.enabled ? null : p.surfaceAlt,
        onTap: onEdit,
        child: Row(
          children: [
            ReorderableDragStartListener(
              index: index,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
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
                padding: const EdgeInsets.all(9),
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
                  Wrap(
                    spacing: 5,
                    runSpacing: 4,
                    children: [
                      for (final matcher in rule.matchers)
                        Container(
                          constraints: const BoxConstraints(maxWidth: 220),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: p.surfaceAlt,
                            borderRadius: BorderRadius.circular(
                              RoutaTheme.radiusXs,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                MatchKindLabels.label(matcher.kind, isZh),
                                style: TextStyle(
                                  fontSize: 10,
                                  fontWeight: FontWeight.w600,
                                  color: p.textSecondary,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Flexible(
                                child: Text(
                                  matcher.value,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                    fontFamily: RoutaTheme.monoFont,
                                    color: p.text,
                                  ),
                                ),
                              ),
                            ],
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
                PopupMenuItem(value: 'edit', child: Text(context.l10n.edit_bfb34d)),
                PopupMenuItem(
                  value: 'delete',
                  child: Text(
                    context.l10n.delete_7a8c3e,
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
        fontWeight: active ? FontWeight.w600 : FontWeight.w500,
        color: active ? p.accent : p.textSecondary,
      ),
      backgroundColor: p.surfaceAlt,
      selectedColor: p.segmentedSelected,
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
              context.l10n.final_policy_a9685b,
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

    return SizedBox(
      height: double.infinity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 12, 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    context.l10n.rule_sets_arg0_arg1_d10bae(l10nArg(available), l10nArg(total)),
                    style: context.texts.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                IconButton(
                  tooltip: context.l10n.add_custom_srs_f02afd,
                  onPressed: () =>
                      _showAddCustomRuleSetDialog(context, controller),
                  icon: Icon(
                    Icons.add_link_rounded,
                    size: 20,
                    color: p.textSecondary,
                  ),
                ),
                RoutaButton(
                  label: context.l10n.update_7b0944,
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
          Divider(
            height: 1,
            indent: 16,
            endIndent: 16,
            color: p.border.withValues(alpha: p.isDark ? 0.6 : 0.65),
          ),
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
                    context.l10n.cached_bf4c60,
                  ),
                  'downloading' => (
                    Icons.downloading_rounded,
                    p.warning,
                    context.l10n.loading_0afa9b,
                  ),
                  'failed' => (
                    Icons.error_outline_rounded,
                    p.danger,
                    context.l10n.failed_ac788a,
                  ),
                  _ => (
                    Icons.cloud_download_outlined,
                    p.muted,
                    context.l10n.remote_a0867d,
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
                                    label: context.l10n.custom_2fc91a,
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
                          tooltip: context.l10n.delete_7a8c3e,
                          visualDensity: VisualDensity.compact,
                          onPressed: () async {
                            final ok = await showConfirmDialog(
                              context,
                              title: context.l10n.delete_custom_rule_set_209c63,
                              message: context.l10n.scenes_referencing_it_will_be_unboun_4bfa17,
                              confirmLabel: context.l10n.delete_7a8c3e,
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
        () => _error = context.l10n.enter_a_valid_http_s_srs_url_b1a57e,
      );
      return;
    }
    Navigator.of(context).pop((name: _nameCtrl.text.trim(), url: url));
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return RoutaSubpageScaffold(
      title: context.l10n.add_custom_rule_set_8608f1,
      bottom: RoutaButton(
        label: context.l10n.add_download_c34429,
        icon: Icons.download_rounded,
        expand: true,
        onPressed: _submit,
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          TextField(
            controller: _nameCtrl,
            autofocus: true,
            decoration: InputDecoration(
              labelText: context.l10n.name_optional_34306c,
              hintText: context.l10n.e_g_my_streaming_rules_2ba480,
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
            context.l10n.any_remote_binary_srs_rule_set_it_wi_fba32f,
            style: TextStyle(fontSize: 12.5, color: p.muted, height: 1.45),
          ),
        ],
      ),
    );
  }
}
