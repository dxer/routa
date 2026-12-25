import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/engine/android_vpn_channel.dart';
import '../../core/models/proxy_node.dart';
import '../../core/models/routing.dart';
import '../../core/models/subscription.dart';
import '../../core/routing/catalogs.dart';
import '../../core/routing/route_inspector.dart';
import '../l10n.dart';
import '../state/app_controller.dart';
import '../theme/routa_theme.dart';
import 'routa_widgets.dart';
import 'scene_icon.dart';

Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String? confirmLabel,
  bool danger = false,
}) async {
  final p = context.palette;
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      titlePadding: const EdgeInsets.fromLTRB(22, 20, 22, 6),
      contentPadding: const EdgeInsets.fromLTRB(22, 0, 22, 8),
      actionsPadding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      title: Text(
        title,
        style: ctx.texts.titleLarge?.copyWith(fontWeight: FontWeight.w600),
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SingleChildScrollView(
          child: Text(
            message,
            style: ctx.texts.bodyMedium?.copyWith(
              color: p.textSecondary,
              height: 1.55,
            ),
          ),
        ),
      ),
      actions: [
        RoutaButton(
          label: ctx.l10n.cancel_029402,
          variant: RoutaButtonVariant.ghost,
          compact: true,
          onPressed: () => Navigator.of(ctx).pop(false),
        ),
        const SizedBox(width: 6),
        RoutaButton(
          label: confirmLabel ?? (ctx.l10n.confirm_c9299f),
          variant: danger
              ? RoutaButtonVariant.danger
              : RoutaButtonVariant.primary,
          compact: true,
          onPressed: () => Navigator.of(ctx).pop(true),
        ),
      ],
    ),
  );
  return result ?? false;
}

Future<String?> showTextPromptDialog(
  BuildContext context, {
  required String title,
  String? label,
  String? initial,
  String? hint,
  String? confirmLabel,
}) {
  return Navigator.of(context).push<String>(
    MaterialPageRoute(
      builder: (ctx) => _TextPromptDialog(
        title: title,
        label: label,
        initial: initial ?? '',
        hint: hint,
        confirmLabel: confirmLabel ?? (context.l10n.ok_f3ed8c),
        cancelLabel: context.l10n.cancel_029402,
      ),
    ),
  );
}

class _TextPromptDialog extends StatefulWidget {
  const _TextPromptDialog({
    required this.title,
    required this.label,
    required this.initial,
    required this.hint,
    required this.confirmLabel,
    required this.cancelLabel,
  });

  final String title;
  final String? label;
  final String initial;
  final String? hint;
  final String confirmLabel;
  final String cancelLabel;

  @override
  State<_TextPromptDialog> createState() => _TextPromptDialogState();
}

class _TextPromptDialogState extends State<_TextPromptDialog> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initial,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    void submit() => Navigator.of(context).pop(_controller.text);
    return RoutaSubpageScaffold(
      title: widget.title,
      bottom: RoutaButton(
        label: widget.confirmLabel,
        icon: Icons.check_rounded,
        expand: true,
        onPressed: submit,
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          TextField(
            controller: _controller,
            autofocus: true,
            onSubmitted: (_) => submit(),
            decoration: InputDecoration(
              labelText: widget.label,
              hintText: widget.hint,
            ),
          ),
        ],
      ),
    );
  }
}

String targetLabel(BuildContext context, AppState state, RouteTarget target) {
  final isZh = context.isZh;
  return MatchKindLabels.targetLabel(
    target,
    isZh: isZh,
    regionLabel: (code) => Regions.byCode(code).label(isZh),
    groupLabel: (id) => state.groupById(id)?.name ?? id,
  );
}

TargetVisual targetVisual(
  BuildContext context,
  RouteTarget target,
  AppState state,
) {
  final p = context.palette;
  switch (target.kind) {
    case TargetKind.direct:
      return TargetVisual(Icons.link_off_rounded, p.textSecondary);
    case TargetKind.proxy:
      return TargetVisual(Icons.shield_outlined, p.accent);
    case TargetKind.auto:
      return TargetVisual(Icons.auto_awesome_rounded, p.accent);
    case TargetKind.reject:
      return TargetVisual(Icons.block_rounded, p.danger);
    case TargetKind.region:
      return TargetVisual(Icons.public_rounded, p.accent);
    case TargetKind.group:
      return TargetVisual(Icons.workspaces_rounded, p.accent);
    case TargetKind.node:
      return TargetVisual(Icons.dns_rounded, p.accent);
  }
}

class TargetVisual {
  const TargetVisual(this.icon, this.color);
  final IconData icon;
  final Color color;
}

Future<RouteTarget?> pickRouteTarget(
  BuildContext context,
  WidgetRef ref, {
  RouteTarget? current,
  bool allowReject = true,
  bool allowRegions = true,
  bool allowNodes = true,
}) {
  return showEditorPage<RouteTarget>(
    context,
    (_) => _TargetPickerSheet(
      current: current,
      allowReject: allowReject,
      allowRegions: allowRegions,
      allowNodes: allowNodes,
    ),
  );
}

class _TargetPickerSheet extends ConsumerStatefulWidget {
  const _TargetPickerSheet({
    required this.current,
    required this.allowReject,
    required this.allowRegions,
    required this.allowNodes,
  });

  final RouteTarget? current;
  final bool allowReject;
  final bool allowRegions;
  final bool allowNodes;

  @override
  ConsumerState<_TargetPickerSheet> createState() => _TargetPickerSheetState();
}

class _TargetPickerSheetState extends ConsumerState<_TargetPickerSheet> {
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appControllerProvider);
    final p = context.palette;
    final isZh = context.isZh;
    final nodes = state.enabledNodes;
    final regions = state.availableRegions;
    final q = _query.trim().toLowerCase();

    Widget option(
      RouteTarget target,
      IconData icon,
      Color color,
      String title,
      String subtitle,
    ) {
      final selected = widget.current == target;
      return _PickerTile(
        leading: Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(RoutaTheme.radiusSm),
          ),
          child: Icon(icon, size: 18, color: color),
        ),
        title: title,
        subtitle: subtitle,
        selected: selected,
        onTap: () => Navigator.of(context).pop(target),
      );
    }

    Widget sectionLabel(String text) => Padding(
      padding: const EdgeInsets.fromLTRB(12, 16, 12, 6),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.9,
          color: p.muted,
        ),
      ),
    );

    final builders = <Widget Function()>[];
    void addSection(String title) {
      if (builders.isNotEmpty) builders.add(() => const SizedBox(height: 2));
      builders.add(() => sectionLabel(title));
    }

    if (q.isEmpty) {
      builders.add(
        () => option(
          const RouteTarget(TargetKind.proxy),
          Icons.shield_outlined,
          p.accent,
          context.l10n.default_proxy_936134,
          context.l10n.follow_the_currently_selected_node_a_c26615,
        ),
      );
      builders.add(
        () => option(
          const RouteTarget(TargetKind.auto),
          Icons.auto_awesome_rounded,
          p.accent,
          context.l10n.auto_select_ee3d97,
          context.l10n.core_picks_the_lowest_latency_node_0732fc,
        ),
      );
      builders.add(
        () => option(
          const RouteTarget(TargetKind.direct),
          Icons.link_off_rounded,
          p.success,
          context.l10n.direct_70d485,
          context.l10n.bypass_the_proxy_9cdeaf,
        ),
      );
      if (widget.allowReject) {
        builders.add(
          () => option(
            const RouteTarget(TargetKind.reject),
            Icons.block_rounded,
            p.danger,
            context.l10n.reject_a0c538,
            context.l10n.reject_the_connection_edff56,
          ),
        );
      }
    }

    final matchingGroups = state.customGroups
        .where((g) => q.isEmpty || g.name.toLowerCase().contains(q))
        .toList();
    if (matchingGroups.isNotEmpty) {
      addSection(context.l10n.custom_groups_c8726a);
      for (final g in matchingGroups) {
        builders.add(
          () => option(
            RouteTarget.group(g.id),
            g.kind == NodeGroupKind.urltest
                ? Icons.auto_awesome_rounded
                : g.kind == NodeGroupKind.fallback
                ? Icons.swap_calls_rounded
                : Icons.workspaces_rounded,
            p.accent,
            g.name,
            context.l10n.group_target_subtitle_arg0_arg1(
              g.kind == NodeGroupKind.urltest
                  ? context.l10n.group_kind_auto
                  : g.kind == NodeGroupKind.fallback
                  ? context.l10n.group_kind_failover
                  : context.l10n.group_kind_manual,
              l10nArg(g.resolveMembers(nodes).length),
            ),
          ),
        );
      }
    }

    final matchingRegions = widget.allowRegions
        ? regions
              .where(
                (r) =>
                    q.isEmpty ||
                    r.label(isZh).toLowerCase().contains(q) ||
                    r.code.contains(q),
              )
              .toList()
        : const <RegionInfo>[];
    if (matchingRegions.isNotEmpty) {
      addSection(context.l10n.regions_02db31);
      for (final r in matchingRegions) {
        builders.add(
          () => _PickerTile(
            leading: RegionBadge(code: r.code, size: 36),
            title: r.label(isZh),
            subtitle: context.l10n.arg0_nodes_217302(l10nArg(nodes.where((n) => n.region.code == r.code).length)),
            selected: widget.current == RouteTarget.region(r.code),
            onTap: () => Navigator.of(context).pop(RouteTarget.region(r.code)),
          ),
        );
      }
    }

    if (widget.allowNodes) {
      final matchingNodes = q.isEmpty
          ? nodes
          : nodes
                .where(
                  (n) =>
                      n.name.toLowerCase().contains(q) ||
                      n.server.toLowerCase().contains(q) ||
                      n.displayBadge().toLowerCase().contains(q),
                )
                .toList();
      if (matchingNodes.isNotEmpty) {
        addSection(
          context.l10n.specific_node_arg0_bcd62f(l10nArg(matchingNodes.length)),
        );
        for (final n in matchingNodes) {
          builders.add(
            () => _PickerTile(
              leading: RegionBadge(code: n.region.code, size: 36),
              title: n.name,
              subtitle: n.displayBadge(),
              selected: widget.current == RouteTarget.node(n.tag),
              onTap: () => Navigator.of(context).pop(RouteTarget.node(n.tag)),
            ),
          );
        }
      }
    }

    if (builders.isEmpty) {
      builders.add(
        () => Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            q.isNotEmpty
                ? (context.l10n.no_matching_node_or_group_a11519)
                : (context.l10n.import_a_subscription_to_bind_region_8d3924),
            style: context.texts.bodySmall?.copyWith(color: p.muted),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return SizedBox(
      height: double.infinity,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 2, 22, 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    context.l10n.destination_cabf82,
                    style: context.texts.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close_rounded, color: p.muted),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _query = v),
              decoration: routaSearchDecoration(
                context,
                hintText: context.l10n.search_nodes_regions_groups_83e2e9,
                onSurface: true,
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: Icon(
                          Icons.close_rounded,
                          size: 17,
                          color: p.muted,
                        ),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _query = '');
                        },
                      ),
              ),
            ),
          ),
          Divider(height: 1, color: p.border),
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 20),
              itemCount: builders.length,
              itemBuilder: (context, index) => builders[index](),
            ),
          ),
        ],
      ),
    );
  }
}

class _PickerTile extends StatelessWidget {
  const _PickerTile({
    required this.leading,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });
  final Widget leading;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      child: Material(
        color: selected ? p.accentSoft : Colors.transparent,
        borderRadius: BorderRadius.circular(RoutaTheme.radiusMd),
        child: InkWell(
          borderRadius: BorderRadius.circular(RoutaTheme.radiusMd),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: Row(
              children: [
                leading,
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: context.texts.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        subtitle,
                        style: context.texts.bodySmall?.copyWith(
                          color: p.muted,
                          fontSize: 11.5,
                          fontFamily:
                              subtitle != subtitle.toLowerCase() &&
                                      subtitle == subtitle.toUpperCase()
                                  ? RoutaTheme.monoFont
                                  : null,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                if (selected)
                  Icon(Icons.check_circle_rounded, size: 19, color: p.accent),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// -----------------------------------------------------------------------------
// Rule editor
// -----------------------------------------------------------------------------

Future<void> showRuleEditorSheet(
  BuildContext context,
  WidgetRef ref, {
  CustomRule? rule,
}) {
  return showEditorPage<void>(context, (_) => _RuleEditorSheet(rule: rule));
}

class _RuleConditionDraft {
  _RuleConditionDraft({required this.kind, String value = ''})
      : ctrl = TextEditingController(text: value);

  MatchKind kind;
  final TextEditingController ctrl;
  String? error;

  void dispose() => ctrl.dispose();
}

class _RuleEditorSheet extends ConsumerStatefulWidget {
  const _RuleEditorSheet({this.rule});
  final CustomRule? rule;

  @override
  ConsumerState<_RuleEditorSheet> createState() => _RuleEditorSheetState();
}

class _RuleEditorSheetState extends ConsumerState<_RuleEditorSheet> {
  static final List<MatchKind> _newKinds = MatchKind.values
      .where((kind) => kind != MatchKind.port)
      .toList(growable: false);

  late bool _enabled;
  late RouteTarget _target;
  late final List<_RuleConditionDraft> _conditions;
  late final TextEditingController _noteCtrl;
  String? _error;

  @override
  void initState() {
    super.initState();
    final rule = widget.rule;
    _enabled = rule?.enabled ?? true;
    _target = rule?.target ?? const RouteTarget(TargetKind.proxy);
    final saved = rule?.matchers ?? const <RuleMatcher>[];
    _conditions = saved.isEmpty
        ? [_RuleConditionDraft(kind: MatchKind.domainSuffix)]
        : [
            for (final m in saved)
              _RuleConditionDraft(kind: m.kind, value: m.value),
          ];
    _noteCtrl = TextEditingController(text: rule?.note ?? '');
  }

  @override
  void dispose() {
    for (final draft in _conditions) {
      draft.dispose();
    }
    _noteCtrl.dispose();
    super.dispose();
  }

  void _addCondition() {
    setState(() {
      _conditions.add(_RuleConditionDraft(kind: MatchKind.domainSuffix));
      _error = null;
    });
  }

  void _removeCondition(int index) {
    final draft = _conditions.removeAt(index);
    draft.dispose();
    setState(() {
      _error = null;
      if (_conditions.isEmpty) {
        _conditions.add(_RuleConditionDraft(kind: MatchKind.domainSuffix));
      }
    });
  }

  void _save() {
    final isZh = context.isZh;
    final matchers = <RuleMatcher>[];
    var invalid = false;
    for (final draft in _conditions) {
      draft.error = null;
      final raw = draft.ctrl.text.trim();
      if (raw.isEmpty) continue;
      final error = RouteInspector.validateMatcher(
        draft.kind,
        raw,
        isZh: isZh,
      );
      if (error != null) {
        draft.error = error;
        invalid = true;
        continue;
      }
      final matcher = RuleMatcher(draft.kind, raw);
      if (!matchers.contains(matcher)) matchers.add(matcher);
    }
    if (invalid) {
      setState(() {});
      return;
    }
    if (matchers.isEmpty) {
      setState(() => _error = context.l10n.rule_at_least_one_condition_6f3c9d);
      return;
    }
    final ctrl = ref.read(appControllerProvider.notifier);
    final rule = CustomRule(
      id: widget.rule?.id ?? newId('rule'),
      enabled: _enabled,
      matchers: matchers,
      target: _target,
      note: _noteCtrl.text.trim(),
    );
    if (widget.rule == null) {
      ctrl.addCustomRule(rule);
    } else {
      ctrl.updateCustomRule(rule);
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isZh = context.isZh;
    final state = ref.watch(appControllerProvider);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final visual = targetVisual(context, _target, state);
    return Padding(
      padding: EdgeInsets.fromLTRB(22, 2, 22, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.rule == null
                        ? (context.l10n.add_rule_f4d381)
                        : (context.l10n.edit_rule_8fc6c7),
                    style: context.texts.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Switch(
                  value: _enabled,
                  onChanged: (v) => setState(() => _enabled = v),
                ),
                IconButton(
                  tooltip: context.l10n.close_3d24bb,
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close_rounded, color: p.muted),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              context.l10n.rule_match_conditions_3f8a1c,
              style: context.texts.labelMedium?.copyWith(
                color: p.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              context.l10n.rule_condition_logic_hint_4d8a2b,
              style: TextStyle(
                fontSize: 11.5,
                height: 1.35,
                color: p.textSecondary,
              ),
            ),
            const SizedBox(height: 8),
            for (var i = 0; i < _conditions.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _buildConditionRow(
                  context,
                  draft: _conditions[i],
                  index: i,
                  isZh: isZh,
                  autofocus: widget.rule == null && i == 0,
                ),
              ),
            Align(
              alignment: Alignment.centerLeft,
              child: RoutaButton(
                label: context.l10n.rule_add_condition_7c2d4e,
                icon: Icons.add_rounded,
                variant: RoutaButtonVariant.tonal,
                compact: true,
                onPressed: _addCondition,
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(
                _error!,
                style: TextStyle(color: p.danger, fontSize: 12.5),
              ),
            ],
            const SizedBox(height: 16),
            Text(
              context.l10n.destination_62dd85,
              style: context.texts.labelMedium?.copyWith(
                color: p.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            InkWell(
              borderRadius: BorderRadius.circular(RoutaTheme.radiusMd),
              onTap: () async {
                final picked = await pickRouteTarget(
                  context,
                  ref,
                  current: _target,
                );
                if (picked != null && mounted) {
                  setState(() => _target = picked);
                }
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: p.surfaceAlt,
                  borderRadius: BorderRadius.circular(RoutaTheme.radiusMd),
                  border: Border.all(color: p.border),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: visual.color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(
                          RoutaTheme.radiusSm,
                        ),
                      ),
                      child: Icon(visual.icon, size: 17, color: visual.color),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        targetLabel(context, state, _target),
                        style: context.texts.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                    Icon(
                      Icons.unfold_more_rounded,
                      size: 18,
                      color: p.muted,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _noteCtrl,
              decoration: InputDecoration(
                labelText: context.l10n.note_optional_86142b,
                hintText: context.l10n.e_g_pin_work_apps_to_japan_b505bd,
              ),
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                RoutaButton(
                  label: context.l10n.cancel_029402,
                  variant: RoutaButtonVariant.ghost,
                  onPressed: () => Navigator.of(context).pop(),
                ),
                const SizedBox(width: 8),
                RoutaButton(
                  label: context.l10n.save_rule_a47bb6,
                  icon: Icons.check_rounded,
                  onPressed: _save,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildConditionRow(
    BuildContext context, {
    required _RuleConditionDraft draft,
    required int index,
    required bool isZh,
    required bool autofocus,
  }) {
    final p = context.palette;
    final legacyPort = draft.kind == MatchKind.port;
    final kindOptions = legacyPort ? const [MatchKind.port] : _newKinds;
    final kindControl = legacyPort
        ? Container(
            width: 132,
            constraints: const BoxConstraints(minHeight: 52),
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            decoration: BoxDecoration(
              color: p.surfaceAlt,
              borderRadius: BorderRadius.circular(RoutaTheme.radiusMd),
            ),
            child: Text(
              context.l10n.rule_legacy_port_condition_2e7b5a,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 11.5,
                color: p.textSecondary,
              ),
            ),
          )
        : SizedBox(
            width: 132,
            child: DropdownButtonFormField<MatchKind>(
              key: ObjectKey(draft),
              initialValue: draft.kind,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: context.l10n.type_645adb,
              ),
              items: [
                for (final kind in kindOptions)
                  DropdownMenuItem(
                    value: kind,
                    child: Text(
                      MatchKindLabels.label(kind, isZh),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12.5),
                    ),
                  ),
              ],
              onChanged: (v) {
                if (v == null) return;
                setState(() {
                  draft.kind = v;
                  draft.error = null;
                  _error = null;
                });
              },
            ),
          );
    final stacked = MediaQuery.sizeOf(context).width < 380 ||
        MediaQuery.textScalerOf(context).scale(1.0) >= 1.25;
    final valueField = TextField(
      controller: draft.ctrl,
      autofocus: autofocus,
      style: TextStyle(
        fontFamily: RoutaTheme.monoFont,
        fontSize: 13,
      ),
      decoration: InputDecoration(
        labelText: context.l10n.value_0d4e9b,
        hintText: MatchKindLabels.placeholder(draft.kind, isZh),
        errorText: draft.error,
      ),
    );
    final removeBtn = IconButton(
      tooltip: context.l10n.rule_remove_condition_9b1e6f,
      onPressed: () => _removeCondition(index),
      icon: Icon(
        Icons.delete_outline_rounded,
        size: 20,
        color: p.danger,
      ),
    );
    if (stacked) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: kindControl),
              const SizedBox(width: 4),
              removeBtn,
            ],
          ),
          const SizedBox(height: 8),
          valueField,
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        kindControl,
        const SizedBox(width: 8),
        Expanded(child: valueField),
        const SizedBox(width: 2),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: removeBtn,
        ),
      ],
    );
  }
}

// -----------------------------------------------------------------------------
// Scene editor
// -----------------------------------------------------------------------------

Future<void> showSceneEditorSheet(
  BuildContext context,
  WidgetRef ref, {
  SceneCard? scene,
}) {
  return showEditorPage<void>(context, (_) => _SceneEditorSheet(scene: scene));
}

class _SceneEditorSheet extends ConsumerStatefulWidget {
  const _SceneEditorSheet({this.scene});
  final SceneCard? scene;

  @override
  ConsumerState<_SceneEditorSheet> createState() => _SceneEditorSheetState();
}

class _SceneEditorSheetState extends ConsumerState<_SceneEditorSheet> {
  static const _emojiChoices = [
    '🧩',
    '🤖',
    '💻',
    '🎬',
    '🏠',
    '🛡️',
    '🎮',
    '🏢',
    '📚',
    '🎵',
    '☁️',
    '🔒',
  ];

  late final TextEditingController _emojiCtrl;
  late final TextEditingController _titleCtrl;
  late final TextEditingController _matcherValueCtrl;
  late RouteTarget _target;
  late List<RuleMatcher> _matchers;
  late List<String> _ruleSetIds;
  MatchKind _matcherKind = MatchKind.domainSuffix;
  String? _error;

  bool get _isBuiltin => widget.scene?.builtin ?? false;

  @override
  void initState() {
    super.initState();
    final s = widget.scene;
    _emojiCtrl = TextEditingController(text: s?.emoji ?? '🧩');
    _titleCtrl = TextEditingController(text: s?.titleZh ?? '');
    _matcherValueCtrl = TextEditingController();
    _target = s?.target ?? const RouteTarget(TargetKind.proxy);
    _matchers = List<RuleMatcher>.of(s?.matchers ?? const []);
    _ruleSetIds = List<String>.of(s?.ruleSetIds ?? const []);
  }

  @override
  void dispose() {
    _emojiCtrl.dispose();
    _titleCtrl.dispose();
    _matcherValueCtrl.dispose();
    super.dispose();
  }

  void _addMatcher() {
    final raw = _matcherValueCtrl.text.trim();
    if (raw.isEmpty) return;
    final isZh = context.isZh;
    final error = RouteInspector.validateMatcher(_matcherKind, raw, isZh: isZh);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    final m = RuleMatcher(_matcherKind, raw);
    if (_matchers.contains(m)) {
      _matcherValueCtrl.clear();
      setState(() => _error = null);
      return;
    }
    setState(() {
      _matchers.add(m);
      _matcherValueCtrl.clear();
      _error = null;
    });
  }

  void _save() {
    final isZh = context.isZh;
    // Don't silently drop a matcher that was typed but not submitted yet.
    if (_matcherValueCtrl.text.trim().isNotEmpty) {
      final pending = _matcherValueCtrl.text.trim();
      final error = RouteInspector.validateMatcher(
        _matcherKind,
        pending,
        isZh: isZh,
      );
      if (error != null) {
        setState(() => _error = error);
        return;
      }
      final matcher = RuleMatcher(_matcherKind, pending);
      if (!_matchers.contains(matcher)) {
        _matchers.add(matcher);
        _matcherValueCtrl.clear();
      }
    }
    setState(() => _error = null);
    final title = _titleCtrl.text.trim();
    if (!_isBuiltin && title.isEmpty) {
      setState(() => _error = context.l10n.please_enter_a_scene_name_7468b4);
      return;
    }
    final ctrl = ref.read(appControllerProvider.notifier);
    final base = widget.scene;
    final scene = SceneCard(
      id: base?.id ?? newId('scene'),
      titleZh: _isBuiltin ? base!.titleZh : title,
      titleEn: _isBuiltin ? base!.titleEn : title,
      descriptionZh: base?.descriptionZh ?? '',
      descriptionEn: base?.descriptionEn ?? '',
      emoji: _isBuiltin
          ? base!.emoji
          : (_emojiCtrl.text.trim().isEmpty ? '🧩' : _emojiCtrl.text.trim()),
      builtin: _isBuiltin,
      enabled: base?.enabled ?? true,
      target: _target,
      matchers: _matchers,
      ruleSetIds: _ruleSetIds,
    );
    if (base == null) {
      ctrl.addScene(scene);
    } else {
      ctrl.updateScene(scene);
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isZh = context.isZh;
    final state = ref.watch(appControllerProvider);
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final visual = targetVisual(context, _target, state);
    final allRuleSets = <({String id, String name, bool available})>[
      for (final e in RuleSetCatalog.entries)
        (
          id: e.id,
          name: e.name(isZh),
          available: state.ruleSetStatus[e.id] == 'ok',
        ),
      for (final c in state.customRuleSets)
        (id: c.id, name: c.name, available: state.ruleSetStatus[c.id] == 'ok'),
    ];

    return Padding(
      padding: EdgeInsets.fromLTRB(22, 2, 22, 20 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    widget.scene == null
                        ? (context.l10n.new_scene_card_266840)
                        : (context.l10n.edit_scene_card_26a1f3),
                    style: context.texts.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close_rounded, color: p.muted),
                ),
              ],
            ),
            const SizedBox(height: 10),
            if (_isBuiltin)
              Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: p.accentSoft,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      sceneIconForEmoji(_emojiCtrl.text),
                      size: 21,
                      color: p.accent,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      widget.scene!.title(context.isZh),
                      style: context.texts.titleMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              )
            else
              TextField(
                controller: _titleCtrl,
                decoration: InputDecoration(
                  labelText: context.l10n.scene_name_f302ac,
                  hintText: context.l10n.e_g_gaming_ae8744,
                ),
              ),
            if (!_isBuiltin) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final e in _emojiChoices)
                    InkWell(
                      borderRadius: BorderRadius.circular(RoutaTheme.radiusSm),
                      onTap: () => setState(() => _emojiCtrl.text = e),
                      child: Container(
                        width: 38,
                        height: 38,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: _emojiCtrl.text == e
                              ? p.accentSoft
                              : p.surfaceAlt,
                          borderRadius: BorderRadius.circular(
                            RoutaTheme.radiusSm,
                          ),
                        ),
                        child: Icon(
                          sceneIconForEmoji(e),
                          size: 18,
                          color: _emojiCtrl.text == e
                              ? p.accent
                              : p.textSecondary,
                        ),
                      ),
                    ),
                ],
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: TextStyle(color: p.danger, fontSize: 12.5)),
            ],
            const SizedBox(height: 16),
            Text(
              context.l10n.destination_62dd85,
              style: context.texts.labelMedium?.copyWith(
                color: p.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            InkWell(
              borderRadius: BorderRadius.circular(RoutaTheme.radiusMd),
              onTap: () async {
                final picked = await pickRouteTarget(
                  context,
                  ref,
                  current: _target,
                );
                if (picked != null && mounted) setState(() => _target = picked);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: p.surfaceAlt,
                  borderRadius: BorderRadius.circular(RoutaTheme.radiusMd),
                  border: Border.all(color: p.border),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: visual.color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(
                          RoutaTheme.radiusSm,
                        ),
                      ),
                      child: Icon(visual.icon, size: 17, color: visual.color),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        targetLabel(context, state, _target),
                        style: context.texts.bodyLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                        ),
                      ),
                    ),
                    Icon(Icons.unfold_more_rounded, size: 18, color: p.muted),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Flexible(
                  child: Text(
                    context.l10n.inline_domains_always_active_8b8d40,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.texts.labelMedium?.copyWith(
                      color: p.muted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                RoutaPill(
                  label: '${_matchers.length}',
                  color: p.muted,
                  mono: true,
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (_matchers.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Text(
                  context.l10n.no_inline_domains_yet_add_a_domain_o_5f1278,
                  style: context.texts.bodySmall?.copyWith(color: p.muted),
                ),
              )
            else
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var i = 0; i < _matchers.length; i++)
                    InputChip(
                      label: Text(
                        '${_matcherLabel(_matchers[i].kind, isZh)} · ${_matchers[i].value}',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: p.textSecondary,
                          fontFamily: RoutaTheme.monoFont,
                        ),
                      ),
                      backgroundColor: p.surfaceAlt,
                      side: BorderSide(color: p.border),
                      visualDensity: VisualDensity.compact,
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      deleteIcon: Icon(
                        Icons.close_rounded,
                        size: 15,
                        color: p.muted,
                      ),
                      onDeleted: () => setState(() => _matchers.removeAt(i)),
                    ),
                ],
              ),
            const SizedBox(height: 10),
            Row(
              children: [
                SizedBox(
                  width: 108,
                  child: DropdownButtonFormField<MatchKind>(
                    initialValue: _matcherKind,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      isDense: true,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 10,
                      ),
                    ),
                    items: [
                      for (final kind in MatchKind.values)
                        if (kind != MatchKind.port)
                          DropdownMenuItem(
                            value: kind,
                            child: Text(
                              MatchKindLabels.label(kind, isZh),
                            style: const TextStyle(fontSize: 12),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _matcherKind = v);
                    },
                  ),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: TextField(
                    controller: _matcherValueCtrl,
                    onSubmitted: (_) => _addMatcher(),
                    style: TextStyle(
                      fontFamily: RoutaTheme.monoFont,
                      fontSize: 12.5,
                    ),
                    decoration: InputDecoration(
                      hintText: MatchKindLabels.placeholder(_matcherKind, isZh),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                IconButton.filledTonal(
                  onPressed: _addMatcher,
                  icon: const Icon(Icons.add_rounded, size: 19),
                  tooltip: context.l10n.add_22e278,
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              context.l10n.rule_sets_srs_bba75a,
              style: context.texts.labelMedium?.copyWith(
                color: p.muted,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final rs in allRuleSets)
                  Builder(
                    builder: (context) {
                      final selected = _ruleSetIds.contains(rs.id);
                      return InkWell(
                        borderRadius: BorderRadius.circular(
                          RoutaTheme.radiusSm,
                        ),
                        onTap: () => setState(() {
                          if (selected) {
                            _ruleSetIds.remove(rs.id);
                          } else {
                            _ruleSetIds.add(rs.id);
                          }
                        }),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: selected ? p.accentSoft : p.surfaceAlt,
                            borderRadius: BorderRadius.circular(
                              RoutaTheme.radiusSm,
                            ),
                            border: Border.all(
                              color: selected
                                  ? p.accent.withValues(alpha: 0.5)
                                  : p.border,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (selected) ...[
                                Icon(
                                  Icons.check_rounded,
                                  size: 13,
                                  color: p.accent,
                                ),
                                const SizedBox(width: 3),
                              ],
                              Flexible(
                                child: Text(
                                  rs.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: selected
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                                    color: selected
                                        ? p.accent
                                        : p.textSecondary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 4),
                              Container(
                                width: 5.5,
                                height: 5.5,
                                decoration: BoxDecoration(
                                  color: rs.available
                                      ? p.success
                                      : p.muted.withValues(alpha: 0.5),
                                  shape: BoxShape.circle,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
              ],
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                RoutaButton(
                  label: context.l10n.cancel_029402,
                  variant: RoutaButtonVariant.ghost,
                  onPressed: () => Navigator.of(context).pop(),
                ),
                const SizedBox(width: 8),
                RoutaButton(
                  label: context.l10n.save_scene_d2ad8d,
                  icon: Icons.check_rounded,
                  onPressed: _save,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _matcherLabel(MatchKind kind, bool isZh) {
    switch (kind) {
      case MatchKind.domainSuffix:
        return L10n.resolve(isZh).suffix_d4528a;
      case MatchKind.domain:
        return L10n.resolve(isZh).domain_31bb50;
      case MatchKind.domainKeyword:
        return L10n.resolve(isZh).keyword_21e15b;
      case MatchKind.domainRegex:
        return L10n.resolve(isZh).regex_4f18ab;
      case MatchKind.ipCidr:
        return 'IP';
      case MatchKind.port:
        return L10n.resolve(isZh).port_23272b;
      case MatchKind.processName:
        return L10n.resolve(isZh).process_e14613;
      case MatchKind.packageName:
        return L10n.resolve(isZh).app_724710;
    }
  }
}

// -----------------------------------------------------------------------------
// Custom node group editor
// -----------------------------------------------------------------------------

Future<void> showCustomGroupEditorSheet(
  BuildContext context,
  WidgetRef ref, {
  CustomNodeGroup? group,
}) {
  return showEditorPage<void>(
    context,
    (_) => _CustomGroupEditorSheet(group: group),
    maxWidth: 680,
  );
}

class _CustomGroupEditorSheet extends ConsumerStatefulWidget {
  const _CustomGroupEditorSheet({this.group});
  final CustomNodeGroup? group;

  @override
  ConsumerState<_CustomGroupEditorSheet> createState() =>
      _CustomGroupEditorSheetState();
}

class _CustomGroupEditorSheetState
    extends ConsumerState<_CustomGroupEditorSheet> {
  late final TextEditingController _nameCtrl = TextEditingController(
    text: widget.group?.name ?? '',
  );
  late final TextEditingController _kwCtrl = TextEditingController(
    text: widget.group?.keyword ?? '',
  );
  final TextEditingController _nodeSearchCtrl = TextEditingController();
  late NodeGroupKind _kind = widget.group?.kind ?? NodeGroupKind.selector;
  late final Set<String> _regions = (widget.group?.regionCodes ?? const [])
      .toSet();
  late final Set<String> _nodeTags = (widget.group?.nodeTags ?? const [])
      .toSet();
  final Set<String> _expandedSubIds = {};
  String _nodeQuery = '';

  @override
  void dispose() {
    _nameCtrl.dispose();
    _kwCtrl.dispose();
    _nodeSearchCtrl.dispose();
    super.dispose();
  }

  void _save() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) return;
    final ctrl = ref.read(appControllerProvider.notifier);
    if (widget.group == null) {
      ctrl.addCustomGroup(
        CustomNodeGroup(
          id: newId('grp'),
          name: name,
          kind: _kind,
          nodeTags: _nodeTags.toList(),
          regionCodes: _regions.toList(),
          keyword: _kwCtrl.text.trim(),
        ),
      );
    } else {
      ctrl.updateCustomGroup(
        widget.group!.copyWith(
          name: name,
          kind: _kind,
          nodeTags: _nodeTags.toList(),
          regionCodes: _regions.toList(),
          keyword: _kwCtrl.text.trim(),
        ),
      );
    }
    Navigator.of(context).pop();
  }

  String _kindDescription(BuildContext context) {
    switch (_kind) {
      case NodeGroupKind.selector:
        return context.l10n.group_kind_selector_desc_2b4d6f;
      case NodeGroupKind.urltest:
        return context.l10n.group_kind_urltest_desc_7e9a1c;
      case NodeGroupKind.fallback:
        return context.l10n.group_kind_fallback_desc_4c6f8b;
    }
  }

  void _toggleNode(String tag, bool selected) {
    setState(() {
      if (selected) {
        _nodeTags.add(tag);
      } else {
        _nodeTags.remove(tag);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appControllerProvider);
    final p = context.palette;
    final isZh = context.isZh;
    final nodes = state.enabledNodes;
    final availRegions = state.availableRegions;
    // Include nodes from disabled subscriptions that are explicitly selected
    // so the live preview matches what will be saved for later re-enabling.
    final previewNodes = List<ProxyNode>.of(nodes);
    final seenPreview = nodes.map((n) => n.tag).toSet();
    for (final sub in state.subscriptions) {
      if (sub.enabled) continue;
      for (final n in sub.nodes) {
        if (_nodeTags.contains(n.tag) && seenPreview.add(n.tag)) {
          previewNodes.add(n);
        }
      }
    }
    final preview = CustomNodeGroup(
      id: widget.group?.id ?? 'preview',
      name: _nameCtrl.text.trim(),
      kind: _kind,
      nodeTags: _nodeTags.toList(),
      regionCodes: _regions.toList(),
      keyword: _kwCtrl.text.trim(),
    ).resolveMembers(previewNodes);

    final nq = _nodeQuery.trim().toLowerCase();
    final filteredSubscriptions = <({Subscription sub, List<ProxyNode> items})>[];
    for (final sub in state.subscriptions) {
      if (sub.nodes.isEmpty) continue;
      final subMatch = nq.isNotEmpty && sub.name.toLowerCase().contains(nq);
      final items = nq.isEmpty || subMatch
          ? sub.nodes
          : sub.nodes
                .where(
                  (n) =>
                      n.name.toLowerCase().contains(nq) ||
                      n.displayBadge().toLowerCase().contains(nq),
                )
                .toList();
      if (items.isNotEmpty) {
        filteredSubscriptions.add((sub: sub, items: items));
      }
    }
    final hasAnySubscriptionNodes = state.subscriptions.any(
      (s) => s.nodes.isNotEmpty,
    );
    final canSave = _nameCtrl.text.trim().isNotEmpty;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.group == null
                      ? context.l10n.new_custom_node_group_3449ef
                      : context.l10n.edit_node_group_809808,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.texts.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                tooltip: context.l10n.close_3d24bb,
                onPressed: () => Navigator.of(context).pop(),
                icon: Icon(Icons.close_rounded, color: p.muted),
              ),
            ],
          ),
          const SizedBox(height: 2),
          Expanded(
            child: SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.fromLTRB(0, 12, 0, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _nameCtrl,
                    autofocus: widget.group == null,
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: context.l10n.group_name_e20c6a,
                      hintText:
                          context.l10n.e_g_ai_fast_low_rate_jp_us_auto_b7f044,
                    ),
                  ),
                  const SizedBox(height: 18),
                  SectionHeader(
                    title: context.l10n.group_kind_section_5a1c7e,
                    padding: const EdgeInsets.only(bottom: 8, left: 2, right: 2),
                  ),
                  DropdownButtonFormField<NodeGroupKind>(
                    initialValue: _kind,
                    isExpanded: true,
                    items: [
                      DropdownMenuItem(
                        value: NodeGroupKind.selector,
                        child: Text(
                          context.l10n.manual_selector_054157,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      DropdownMenuItem(
                        value: NodeGroupKind.urltest,
                        child: Text(
                          context.l10n.auto_select_urltest_533009,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      DropdownMenuItem(
                        value: NodeGroupKind.fallback,
                        child: Text(
                          context.l10n.failover_fallback_8af2dc,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                    onChanged: (v) {
                      if (v == null) return;
                      setState(() => _kind = v);
                    },
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _kindDescription(context),
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.35,
                      color: p.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: p.surface,
                      borderRadius: BorderRadius.circular(RoutaTheme.radiusLg),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          context.l10n.group_dynamic_section_3f8d2a,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: p.text,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          context.l10n.group_dynamic_hint_9c4e1b,
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.35,
                            color: p.muted,
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _kwCtrl,
                          onChanged: (_) => setState(() {}),
                          decoration: InputDecoration(
                            labelText: context.l10n
                                .dynamic_keyword_filter_optional_d49cf1,
                            hintText: context.l10n
                                .e_g_iplc_or_0_2x_ac4017,
                          ),
                        ),
                        if (availRegions.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          Text(
                            context.l10n
                                .include_regions_dynamically_2dcc6a,
                            style: context.texts.bodySmall?.copyWith(
                              color: p.textSecondary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final r in availRegions)
                                FilterChip(
                                  label: Text(r.label(isZh)),
                                  selected: _regions.contains(r.code),
                                  onSelected: (v) => setState(() {
                                    if (v) {
                                      _regions.add(r.code);
                                    } else {
                                      _regions.remove(r.code);
                                    }
                                  }),
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  SectionHeader(
                    title: context
                        .l10n
                        .pick_nodes_from_all_subscriptions_adf5e1,
                    subtitle:
                        context.l10n.group_pick_nodes_hint_6a2d7c,
                    trailing: RoutaPill(
                      label: context.l10n.arg0_selected_a7b8fc(
                        l10nArg(_nodeTags.length),
                      ),
                      color: p.accent,
                    ),
                    padding: const EdgeInsets.only(bottom: 8, left: 2, right: 2),
                  ),
                  if (!hasAnySubscriptionNodes)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: Text(
                        context.l10n.no_nodes_yet_b3a39c,
                        style: TextStyle(fontSize: 12.5, color: p.muted),
                      ),
                    )
                  else ...[
                    TextField(
                      controller: _nodeSearchCtrl,
                      onChanged: (v) => setState(() => _nodeQuery = v),
                      decoration: routaSearchDecoration(
                        context,
                        hintText: context.l10n
                            .filter_nodes_or_subscription_5311ca,
                        onSurface: true,
                        suffixIcon: _nodeQuery.isEmpty
                            ? null
                            : IconButton(
                                icon: Icon(
                                  Icons.close_rounded,
                                  size: 17,
                                  color: p.muted,
                                ),
                                onPressed: () {
                                  _nodeSearchCtrl.clear();
                                  setState(() => _nodeQuery = '');
                                },
                              ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    if (filteredSubscriptions.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 18),
                        child: Text(
                          context.l10n.no_matching_nodes_517f49,
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12.5, color: p.muted),
                        ),
                      )
                    else
                      for (var gi = 0;
                          gi < filteredSubscriptions.length;
                          gi++) ...[
                        Builder(
                          builder: (context) {
                            final entry = filteredSubscriptions[gi];
                            final sub = entry.sub;
                            final items = entry.items;
                            final selectedInSub = items
                                .where((n) => _nodeTags.contains(n.tag))
                                .length;
                            final allSelected =
                                items.isNotEmpty &&
                                selectedInSub == items.length;
                            final expanded =
                                nq.isNotEmpty ||
                                _expandedSubIds.contains(sub.id);
                            void toggleExpanded() {
                              if (nq.isNotEmpty) return;
                              hapticSelect();
                              setState(() {
                                if (!_expandedSubIds.remove(sub.id)) {
                                  _expandedSubIds.add(sub.id);
                                }
                              });
                            }
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Padding(
                                  padding: EdgeInsets.only(
                                    top: gi == 0 ? 0 : 8,
                                    bottom: expanded ? 6 : 0,
                                  ),
                                  child: Material(
                                    color: p.surfaceAlt,
                                    borderRadius: BorderRadius.circular(
                                      RoutaTheme.radiusMd,
                                    ),
                                    clipBehavior: Clip.antiAlias,
                                    child: InkWell(
                                      onTap: toggleExpanded,
                                      child: Padding(
                                        padding: const EdgeInsets.fromLTRB(
                                          8,
                                          2,
                                          4,
                                          2,
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(
                                              expanded
                                                  ? Icons.expand_more_rounded
                                                  : Icons.chevron_right_rounded,
                                              size: 20,
                                              color: p.textSecondary,
                                            ),
                                            const SizedBox(width: 4),
                                            Expanded(
                                              child: Text(
                                                sub.name,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 12.5,
                                                  fontWeight: FontWeight.w600,
                                                  color: p.text,
                                                ),
                                              ),
                                            ),
                                            if (selectedInSub > 0) ...[
                                              const SizedBox(width: 6),
                                              RoutaPill(
                                                label:
                                                    '$selectedInSub/${items.length}',
                                                color: p.accent,
                                                mono: true,
                                                fontSize: 9.5,
                                              ),
                                            ] else ...[
                                              const SizedBox(width: 6),
                                              Text(
                                                '${items.length}',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontFamily:
                                                      RoutaTheme.monoFont,
                                                  color: p.muted,
                                                ),
                                              ),
                                            ],
                                            if (!sub.enabled) ...[
                                              const SizedBox(width: 6),
                                              RoutaPill(
                                                label: context.l10n.off_82f37d,
                                                color: p.muted,
                                                fontSize: 9.5,
                                              ),
                                            ],
                                            TextButton(
                                              onPressed: () {
                                                setState(() {
                                                  for (final n in items) {
                                                    if (allSelected) {
                                                      _nodeTags.remove(n.tag);
                                                    } else {
                                                      _nodeTags.add(n.tag);
                                                    }
                                                  }
                                                });
                                              },
                                              style: TextButton.styleFrom(
                                                foregroundColor: p.accent,
                                                minimumSize: const Size(44, 40),
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                    ),
                                                visualDensity:
                                                    VisualDensity.compact,
                                              ),
                                              child: Text(
                                                allSelected
                                                    ? context.l10n.clear_ee45e4
                                                    : context
                                                          .l10n
                                                          .select_all_1c7e9a,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                if (expanded)
                                  for (final n in items)
                                    _GroupNodeCheckTile(
                                      node: n,
                                      selected: _nodeTags.contains(n.tag),
                                      onTap: () => _toggleNode(
                                        n.tag,
                                        !_nodeTags.contains(n.tag),
                                      ),
                                    ),
                              ],
                            );
                          },
                        ),
                      ],
                  ],
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                    decoration: BoxDecoration(
                      color: preview.isEmpty ? p.warning.withValues(alpha: p.isDark ? 0.14 : 0.08) : p.accentSoft,
                      borderRadius: BorderRadius.circular(
                        RoutaTheme.radiusMd,
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.hub_rounded,
                          size: 18,
                          color: preview.isEmpty ? p.warning : p.accent,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                context.l10n.matches_arg0_nodes_right_now_2f9aed(
                                  l10nArg(preview.length),
                                ),
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: preview.isEmpty ? p.warning : p.accent,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                context.l10n.arg0_selected_a7b8fc(
                                  l10nArg(_nodeTags.length),
                                ),
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: p.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Container(
            padding: const EdgeInsets.only(top: 10),
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(color: p.border.withValues(alpha: 0.65)),
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: RoutaButton(
                    label: context.l10n.cancel_029402,
                    variant: RoutaButtonVariant.ghost,
                    expand: true,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: RoutaButton(
                    label: context.l10n.save_group_6c41c9,
                    icon: Icons.check_rounded,
                    expand: true,
                    onPressed: canSave ? _save : null,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GroupNodeCheckTile extends StatelessWidget {
  const _GroupNodeCheckTile({
    required this.node,
    required this.selected,
    required this.onTap,
  });

  final ProxyNode node;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final radius = BorderRadius.circular(RoutaTheme.radiusMd);
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Material(
        color: selected ? p.accentSoft : p.surface,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          canRequestFocus: false,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 6,
              ),
              child: Row(
                children: [
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 140),
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: selected ? p.accent : Colors.transparent,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(
                        color: selected ? p.accent : p.borderStrong,
                        width: 1.5,
                      ),
                    ),
                    child: selected
                        ? Icon(
                            Icons.check_rounded,
                            size: 15,
                            color: p.accentContrast,
                          )
                        : null,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          node.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w500,
                            color: p.text,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          node.displayBadge(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            color: p.textSecondary,
                            fontFamily: RoutaTheme.monoFont,
                          ),
                        ),
                      ],
                    ),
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
// Per-app routing rule editor (choose an app -> route to node / node group)
// -----------------------------------------------------------------------------

Future<void> showAppRuleEditorSheet(BuildContext context, WidgetRef ref) {
  return showEditorPage<void>(context, (_) => const _AppRuleEditorSheet());
}

class _AppRuleEditorSheet extends ConsumerStatefulWidget {
  const _AppRuleEditorSheet();

  @override
  ConsumerState<_AppRuleEditorSheet> createState() =>
      _AppRuleEditorSheetState();
}

class _AppRuleEditorSheetState extends ConsumerState<_AppRuleEditorSheet> {
  final _idCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  final _searchCtrl = TextEditingController();
  RouteTarget _target = RouteTarget.proxy;
  List<AndroidAppInfo> _apps = const [];
  bool _loadingApps = Platform.isAndroid;
  bool _showSystem = false;
  String _query = '';
  String? _error;
  int? _sdkInt;

  @override
  void initState() {
    super.initState();
    if (Platform.isAndroid) {
      AndroidVpnChannel.getSdkInt().then((sdk) {
        if (mounted) setState(() => _sdkInt = sdk);
      });
      AndroidVpnChannel.getInstalledApps().then((list) {
        if (!mounted) return;
        setState(() {
          _apps = list;
          _loadingApps = false;
        });
      });
    }
  }

  @override
  void dispose() {
    _idCtrl.dispose();
    _noteCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  void _save() {
    final identifier = _idCtrl.text.trim();
    final isZh = context.isZh;
    final kind = Platform.isAndroid
        ? MatchKind.packageName
        : MatchKind.processName;
    final validation = RouteInspector.validateMatcher(
      kind,
      identifier,
      isZh: isZh,
    );
    if (validation != null) {
      setState(() => _error = validation);
      return;
    }
    if (Platform.isAndroid && _sdkInt != null && _sdkInt! < 29) {
      setState(
        () => _error = context.l10n.per_app_routing_requires_android_10_b5fa39,
      );
      return;
    }
    ref
        .read(appControllerProvider.notifier)
        .upsertAppRule(
          identifier: identifier,
          target: _target,
          kind: kind,
          note: _noteCtrl.text.trim(),
        );
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appControllerProvider);
    final p = context.palette;
    final tv = targetVisual(context, _target, state);
    final q = _query.trim().toLowerCase();
    final filtered = _apps.where((app) {
      if (!_showSystem && app.isSystem) return false;
      if (q.isEmpty) return true;
      return app.label.toLowerCase().contains(q) ||
          app.packageName.toLowerCase().contains(q);
    }).toList();

    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(22, 6, 22, 20 + bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.l10n.per_app_routing_4a659c,
                    style: context.texts.titleLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close_rounded, color: p.muted),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (Platform.isAndroid && _sdkInt != null && _sdkInt! < 29) ...[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Color.alphaBlend(
                    p.warning.withValues(alpha: p.isDark ? 0.12 : 0.07),
                    p.surface,
                  ),
                  borderRadius: BorderRadius.circular(RoutaTheme.radiusMd),
                  border: Border.all(color: p.warning.withValues(alpha: 0.35)),
                ),
                child: Text(
                  context.l10n.per_app_routing_requires_android_10_7b6446,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: p.warning,
                    height: 1.4,
                  ),
                ),
              ),
              const SizedBox(height: 10),
            ],
            if (Platform.isAndroid) ...[
              TextField(
                controller: _searchCtrl,
                onChanged: (v) => setState(() => _query = v),
                decoration: routaSearchDecoration(
                  context,
                  hintText: context.l10n.search_installed_app_or_package_58beb1,
                  onSurface: true,
                ),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(context.l10n.show_system_apps_10143a),
                value: _showSystem,
                onChanged: (v) => setState(() => _showSystem = v ?? false),
              ),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 200),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(RoutaTheme.radiusMd),
                    border: Border.all(color: p.border),
                  ),
                  child: _loadingApps
                      ? const Center(
                          child: Padding(
                            padding: EdgeInsets.all(20),
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        )
                      : filtered.isEmpty
                      ? Center(
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Text(
                              context.l10n.no_matching_apps_b81def,
                              style: TextStyle(color: p.muted),
                            ),
                          ),
                        )
                      : ListView.builder(
                          shrinkWrap: true,
                          itemCount: filtered.length,
                          itemBuilder: (context, i) {
                            final app = filtered[i];
                            final selected =
                                _idCtrl.text.trim() == app.packageName;
                            return ListTile(
                              dense: true,
                              selected: selected,
                              title: Text(
                                app.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              subtitle: Text(
                                app.packageName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 11),
                              ),
                              trailing: selected
                                  ? Icon(
                                      Icons.check_circle_rounded,
                                      color: p.accent,
                                      size: 18,
                                    )
                                  : null,
                              onTap: () => setState(() {
                                _idCtrl.text = app.packageName;
                                _noteCtrl.text = app.label;
                              }),
                            );
                          },
                        ),
                ),
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: _idCtrl,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: Platform.isAndroid
                    ? (context.l10n.package_name_585139)
                    : (context.l10n.process_name_f51db5),
                hintText: Platform.isAndroid ? 'com.tencent.mm' : 'chrome.exe',
              ),
            ),
            const SizedBox(height: 10),
            InkWell(
              borderRadius: BorderRadius.circular(RoutaTheme.radiusMd),
              onTap: () async {
                final picked = await pickRouteTarget(
                  context,
                  ref,
                  current: _target,
                );
                if (picked != null && mounted) setState(() => _target = picked);
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: p.surfaceAlt,
                  borderRadius: BorderRadius.circular(RoutaTheme.radiusMd),
                  border: Border.all(color: p.border),
                ),
                child: Row(
                  children: [
                    Icon(tv.icon, color: tv.color, size: 19),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        targetLabel(context, state, _target),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    Text(
                      context.l10n.change_c6d2f0,
                      style: TextStyle(
                        fontSize: 12,
                        color: p.accent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, size: 18, color: p.muted),
                  ],
                ),
              ),
            ),
            if (Platform.isAndroid &&
                _idCtrl.text.trim().isNotEmpty &&
                state.settings.perAppMode == 'exclude' &&
                state.settings.perAppList.contains(_idCtrl.text.trim())) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Color.alphaBlend(
                    p.warning.withValues(alpha: p.isDark ? 0.12 : 0.07),
                    p.surface,
                  ),
                  borderRadius: BorderRadius.circular(RoutaTheme.radiusMd),
                  border: Border.all(color: p.warning.withValues(alpha: 0.35)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      context.l10n.conflict_this_app_bypasses_the_vpn_v_d94e1d,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: p.warning,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: RoutaButton(
                        label: context.l10n.remove_from_bypass_save_4ec2d4,
                        variant: RoutaButtonVariant.tonal,
                        compact: true,
                        onPressed: () {
                          final id = _idCtrl.text.trim();
                          final settings = ref
                              .read(appControllerProvider)
                              .settings;
                          ref
                              .read(appControllerProvider.notifier)
                              .updateSettings(
                                settings.copyWith(
                                  perAppList: settings.perAppList
                                      .where((e) => e != id)
                                      .toList(),
                                ),
                              );
                          _save();
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (Platform.isAndroid &&
                _idCtrl.text.trim().isNotEmpty &&
                state.settings.perAppMode == 'include' &&
                !state.settings.perAppList.contains(_idCtrl.text.trim())) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Color.alphaBlend(
                    p.warning.withValues(alpha: p.isDark ? 0.12 : 0.07),
                    p.surface,
                  ),
                  borderRadius: BorderRadius.circular(RoutaTheme.radiusMd),
                  border: Border.all(color: p.warning.withValues(alpha: 0.35)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      context.l10n.conflict_per_app_proxy_is_in_allow_l_81c720,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: p.warning,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Align(
                      alignment: Alignment.centerRight,
                      child: RoutaButton(
                        label: context.l10n.add_to_allow_list_save_f2839a,
                        variant: RoutaButtonVariant.tonal,
                        compact: true,
                        onPressed: () {
                          final id = _idCtrl.text.trim();
                          final settings = ref
                              .read(appControllerProvider)
                              .settings;
                          ref
                              .read(appControllerProvider.notifier)
                              .updateSettings(
                                settings.copyWith(
                                  perAppList: [...settings.perAppList, id],
                                ),
                              );
                          _save();
                        },
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: TextStyle(color: p.danger, fontSize: 12.5)),
            ],
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                RoutaButton(
                  label: context.l10n.cancel_029402,
                  variant: RoutaButtonVariant.ghost,
                  onPressed: () => Navigator.of(context).pop(),
                ),
                const SizedBox(width: 8),
                RoutaButton(
                  label: context.l10n.save_app_rule_23c626,
                  icon: Icons.check_rounded,
                  onPressed: _idCtrl.text.trim().isEmpty ? null : _save,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
