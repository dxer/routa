import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/engine/android_vpn_channel.dart';
import '../../core/models/proxy_node.dart';
import '../../core/models/routing.dart';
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
        style: ctx.texts.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      ),
      content: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Text(
          message,
          style: ctx.texts.bodyMedium?.copyWith(
            color: p.textSecondary,
            height: 1.55,
          ),
        ),
      ),
      actions: [
        RoutaButton(
          label: tr('取消', 'Cancel'),
          variant: RoutaButtonVariant.ghost,
          compact: true,
          onPressed: () => Navigator.of(ctx).pop(false),
        ),
        const SizedBox(width: 6),
        RoutaButton(
          label: confirmLabel ?? (tr('确认', 'Confirm')),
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
        confirmLabel: confirmLabel ?? (tr('确定', 'OK')),
        cancelLabel: tr('取消', 'Cancel'),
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
      return TargetVisual(Icons.link_off_rounded, p.success);
    case TargetKind.proxy:
      return TargetVisual(Icons.shield_outlined, p.accent);
    case TargetKind.auto:
      return TargetVisual(Icons.auto_awesome_rounded, p.accent);
    case TargetKind.reject:
      return TargetVisual(Icons.block_rounded, p.danger);
    case TargetKind.region:
      return TargetVisual(Icons.public_rounded, const Color(0xFF3B82F6));
    case TargetKind.group:
      return TargetVisual(Icons.workspaces_rounded, p.accent);
    case TargetKind.node:
      return TargetVisual(Icons.dns_rounded, p.warning);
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
    final height = MediaQuery.of(context).size.height * 0.72;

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
          fontWeight: FontWeight.w700,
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
          tr('默认代理', 'Default proxy'),
          tr('跟随首页当前选择的节点或自动优选', 'Follow the currently selected node / auto'),
        ),
      );
      builders.add(
        () => option(
          const RouteTarget(TargetKind.auto),
          Icons.auto_awesome_rounded,
          p.accent,
          tr('自动优选', 'Auto select'),
          tr('由内核自动选择延迟最低的节点', 'Core picks the lowest-latency node'),
        ),
      );
      builders.add(
        () => option(
          const RouteTarget(TargetKind.direct),
          Icons.link_off_rounded,
          p.success,
          tr('直连', 'Direct'),
          tr('不经过代理，直接访问', 'Bypass the proxy'),
        ),
      );
      if (widget.allowReject) {
        builders.add(
          () => option(
            const RouteTarget(TargetKind.reject),
            Icons.block_rounded,
            p.danger,
            tr('拦截', 'Reject'),
            tr('直接拒绝连接', 'Reject the connection'),
          ),
        );
      }
    }

    final matchingGroups = state.customGroups
        .where((g) => q.isEmpty || g.name.toLowerCase().contains(q))
        .toList();
    if (matchingGroups.isNotEmpty) {
      addSection(tr('自定义节点组', 'CUSTOM GROUPS'));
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
            trArgs('{0} · {1} 个节点', '{2} · {1} nodes', [
              g.kind == NodeGroupKind.urltest
                  ? "自动优选"
                  : g.kind == NodeGroupKind.fallback
                  ? "故障转移"
                  : "手动选择",
              g.resolveMembers(nodes).length,
              g.kind == NodeGroupKind.urltest
                  ? "Auto select"
                  : g.kind == NodeGroupKind.fallback
                  ? "Failover"
                  : "Manual",
            ]),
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
      addSection(tr('地区分组', 'REGIONS'));
      for (final r in matchingRegions) {
        builders.add(
          () => _PickerTile(
            leading: RegionBadge(code: r.code, size: 36),
            title: r.label(isZh),
            subtitle: trArgs('{0} 个节点', '{0} nodes', [
              nodes.where((n) => n.region.code == r.code).length,
            ]),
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
          trArgs('指定节点 ({0})', 'SPECIFIC NODE ({0})', [matchingNodes.length]),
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
                ? (tr('没有匹配的节点或节点组', 'No matching node or group'))
                : (tr(
                    '导入订阅后即可绑定地区分组或具体节点。',
                    'Import a subscription to bind region groups or specific nodes.',
                  )),
            style: context.texts.bodySmall?.copyWith(color: p.muted),
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return SizedBox(
      height: height,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 2, 22, 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    tr('选择出口', 'Destination'),
                    style: context.texts.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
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
              decoration: InputDecoration(
                hintText: tr(
                  '搜索节点 / 地区 / 节点组',
                  'Search nodes / regions / groups',
                ),
                prefixIcon: Icon(
                  Icons.search_rounded,
                  size: 18,
                  color: p.muted,
                ),
                suffixIcon: _query.isEmpty
                    ? null
                    : IconButton(
                        icon: Icon(
                          Icons.close_rounded,
                          size: 16,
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
                          fontFamily: subtitle == subtitle.toUpperCase()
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

class _RuleEditorSheet extends ConsumerStatefulWidget {
  const _RuleEditorSheet({this.rule});
  final CustomRule? rule;

  @override
  ConsumerState<_RuleEditorSheet> createState() => _RuleEditorSheetState();
}

class _RuleEditorSheetState extends ConsumerState<_RuleEditorSheet> {
  late MatchKind _kind;
  late RouteTarget _target;
  late bool _enabled;
  late final TextEditingController _valueCtrl;
  late final TextEditingController _noteCtrl;
  String? _error;

  @override
  void initState() {
    super.initState();
    final rule = widget.rule;
    _kind = rule?.matcher.kind ?? MatchKind.domainSuffix;
    _target = rule?.target ?? const RouteTarget(TargetKind.proxy);
    _enabled = rule?.enabled ?? true;
    _valueCtrl = TextEditingController(text: rule?.matcher.value ?? '');
    _noteCtrl = TextEditingController(text: rule?.note ?? '');
  }

  @override
  void dispose() {
    _valueCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  void _save() {
    final raw = _valueCtrl.text.trim();
    final isZh = context.isZh;
    final error = RouteInspector.validateMatcher(_kind, raw, isZh: isZh);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    final ctrl = ref.read(appControllerProvider.notifier);
    final rule = CustomRule(
      id: widget.rule?.id ?? newId('rule'),
      enabled: _enabled,
      matcher: RuleMatcher(_kind, raw),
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
                        ? (tr('添加规则', 'Add rule'))
                        : (tr('编辑规则', 'Edit rule')),
                    style: context.texts.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Switch(
                  value: _enabled,
                  onChanged: (v) => setState(() => _enabled = v),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 124,
                  child: DropdownButtonFormField<MatchKind>(
                    initialValue: _kind,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: tr('类型', 'Type')),
                    items: [
                      for (final kind in MatchKind.values)
                        DropdownMenuItem(
                          value: kind,
                          child: Text(
                            MatchKindLabels.label(kind, isZh),
                            style: const TextStyle(fontSize: 12.5),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _kind = v);
                    },
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _valueCtrl,
                    autofocus: widget.rule == null,
                    onSubmitted: (_) => _save(),
                    style: TextStyle(
                      fontFamily: RoutaTheme.monoFont,
                      fontSize: 13,
                    ),
                    decoration: InputDecoration(
                      labelText: tr('匹配值', 'Value'),
                      hintText: MatchKindLabels.placeholder(_kind, isZh),
                      errorText: _error,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              tr('出口动作', 'Destination'),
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
            const SizedBox(height: 14),
            TextField(
              controller: _noteCtrl,
              decoration: InputDecoration(
                labelText: tr('备注（可选）', 'Note (optional)'),
                hintText: tr('例如：给工作软件固定走日本节点', 'e.g. pin work apps to Japan'),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                RoutaButton(
                  label: tr('取消', 'Cancel'),
                  variant: RoutaButtonVariant.ghost,
                  onPressed: () => Navigator.of(context).pop(),
                ),
                const SizedBox(width: 8),
                RoutaButton(
                  label: tr('保存规则', 'Save rule'),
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
      setState(() => _error = tr('请填写场景名称', 'Please enter a scene name'));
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
                        ? (tr('新建场景卡片', 'New scene card'))
                        : (tr('编辑场景卡片', 'Edit scene card')),
                    style: context.texts.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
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
                      tr(widget.scene!.titleZh, widget.scene!.titleEn),
                      style: context.texts.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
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
                  labelText: tr('场景名称', 'Scene name'),
                  hintText: tr('例如 游戏加速', 'e.g. Gaming'),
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
              tr('出口动作', 'Destination'),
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
                Text(
                  tr('内置域名（始终生效）', 'Inline domains (always active)'),
                  style: context.texts.labelMedium?.copyWith(
                    color: p.muted,
                    fontWeight: FontWeight.w600,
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
                  tr(
                    '还没有内置域名，可添加域名或 IP。',
                    'No inline domains yet. Add a domain or IP below.',
                  ),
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
                  tooltip: tr('添加', 'Add'),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Text(
              tr('规则集 (.srs) 绑定', 'Rule-sets (.srs)'),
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
                                        ? FontWeight.w700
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
                  label: tr('取消', 'Cancel'),
                  variant: RoutaButtonVariant.ghost,
                  onPressed: () => Navigator.of(context).pop(),
                ),
                const SizedBox(width: 8),
                RoutaButton(
                  label: tr('保存场景', 'Save scene'),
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
        return trForBool(isZh, '后缀', 'suffix');
      case MatchKind.domain:
        return trForBool(isZh, '域名', 'domain');
      case MatchKind.domainKeyword:
        return trForBool(isZh, '关键词', 'keyword');
      case MatchKind.domainRegex:
        return trForBool(isZh, '正则', 'regex');
      case MatchKind.ipCidr:
        return 'IP';
      case MatchKind.port:
        return trForBool(isZh, '端口', 'port');
      case MatchKind.processName:
        return trForBool(isZh, '进程', 'process');
      case MatchKind.packageName:
        return trForBool(isZh, '应用', 'app');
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

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appControllerProvider);
    final p = context.palette;
    final isZh = context.isZh;
    final nodes = state.enabledNodes;
    final availRegions = state.availableRegions;
    // Include nodes from disabled subscriptions that are being checked in this
    // editing session so the live preview count matches what will be saved.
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
                    widget.group == null
                        ? (tr('新建自定义节点组', 'New custom node group'))
                        : (tr('编辑节点组', 'Edit node group')),
                    style: context.texts.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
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
            TextField(
              controller: _nameCtrl,
              autofocus: widget.group == null,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: tr('节点组名称', 'Group name'),
                hintText: tr(
                  '例如：AI 专线 / 低倍率 / 日美自动',
                  'e.g. AI Fast / Low-rate / JP-US Auto',
                ),
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                ChoiceChip(
                  label: Text(tr('手动选择 (Selector)', 'Manual (Selector)')),
                  selected: _kind == NodeGroupKind.selector,
                  onSelected: (_) =>
                      setState(() => _kind = NodeGroupKind.selector),
                ),
                ChoiceChip(
                  label: Text(tr('自动优选 (URLTest)', 'Auto select (URLTest)')),
                  selected: _kind == NodeGroupKind.urltest,
                  onSelected: (_) =>
                      setState(() => _kind = NodeGroupKind.urltest),
                ),
                ChoiceChip(
                  label: Text(tr('故障转移 (Fallback)', 'Failover (Fallback)')),
                  selected: _kind == NodeGroupKind.fallback,
                  onSelected: (_) =>
                      setState(() => _kind = NodeGroupKind.fallback),
                ),
              ],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _kwCtrl,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                labelText: tr(
                  '动态关键词筛选（可选）',
                  'Dynamic keyword filter (optional)',
                ),
                hintText: tr('例如：IPLC 或 0.2x', 'e.g. IPLC or 0.2x'),
              ),
            ),
            if (availRegions.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                tr('按地区自动纳入', 'Include regions dynamically'),
                style: context.texts.bodySmall?.copyWith(
                  color: p.muted,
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
            if (state.subscriptions.any((s) => s.nodes.isNotEmpty)) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      tr('从所有订阅勾选节点', 'Pick nodes from all subscriptions'),
                      style: context.texts.bodySmall?.copyWith(
                        color: p.muted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Text(
                    trArgs('已选 {0}', '{0} selected', [_nodeTags.length]),
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      color: p.accent,
                      fontFeatures: RoutaTheme.tabular,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              TextField(
                controller: _nodeSearchCtrl,
                onChanged: (v) => setState(() => _nodeQuery = v),
                decoration: InputDecoration(
                  hintText: tr('筛选节点或订阅名', 'Filter nodes or subscription'),
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    size: 17,
                    color: p.muted,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 240),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(RoutaTheme.radiusMd),
                    border: Border.all(color: p.border),
                  ),
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final sub in state.subscriptions) ...[
                        Builder(
                          builder: (context) {
                            final nq = _nodeQuery.trim().toLowerCase();
                            final subMatch =
                                nq.isNotEmpty &&
                                sub.name.toLowerCase().contains(nq);
                            final items = nq.isEmpty || subMatch
                                ? sub.nodes
                                : sub.nodes
                                      .where(
                                        (n) =>
                                            n.name.toLowerCase().contains(nq) ||
                                            n
                                                .displayBadge()
                                                .toLowerCase()
                                                .contains(nq),
                                      )
                                      .toList();
                            if (items.isEmpty) return const SizedBox.shrink();
                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 6,
                                  ),
                                  color: p.surfaceAlt,
                                  child: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          sub.name,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: FontWeight.w700,
                                            color: p.textSecondary,
                                          ),
                                        ),
                                      ),
                                      if (!sub.enabled) ...[
                                        const SizedBox(width: 6),
                                        RoutaPill(
                                          label: tr('已关闭', 'Off'),
                                          color: p.muted,
                                          fontSize: 9.5,
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                for (final n in items)
                                  CheckboxListTile(
                                    dense: true,
                                    value: _nodeTags.contains(n.tag),
                                    title: Text(
                                      n.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(fontSize: 13),
                                    ),
                                    subtitle: Text(
                                      n.displayBadge(),
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: p.muted,
                                        fontFamily: RoutaTheme.monoFont,
                                      ),
                                    ),
                                    onChanged: (v) => setState(() {
                                      if (v == true) {
                                        _nodeTags.add(n.tag);
                                      } else {
                                        _nodeTags.remove(n.tag);
                                      }
                                    }),
                                  ),
                              ],
                            );
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
            Text(
              trArgs('当前匹配到 {0} 个节点', 'Matches {0} nodes right now', [
                preview.length,
              ]),
              style: context.texts.bodySmall?.copyWith(
                color: preview.isEmpty ? p.warning : p.accent,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                RoutaButton(
                  label: tr('取消', 'Cancel'),
                  variant: RoutaButtonVariant.ghost,
                  onPressed: () => Navigator.of(context).pop(),
                ),
                const SizedBox(width: 8),
                RoutaButton(
                  label: tr('保存节点组', 'Save group'),
                  icon: Icons.check_rounded,
                  onPressed: _nameCtrl.text.trim().isEmpty ? null : _save,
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
        () => _error = tr(
          '当前 Android 版本不支持应用分流（需要 Android 10+）',
          'Per-app routing requires Android 10+',
        ),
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
                    tr('应用分流', 'Per-app routing'),
                    style: context.texts.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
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
                  tr(
                    '当前 Android 版本低于 10，内核无法获取应用归属，应用分流规则不会生效。请升级系统或改用域名 / IP 规则。',
                    'Per-app routing requires Android 10+. The bundled core cannot resolve app ownership on this device.',
                  ),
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
                decoration: InputDecoration(
                  hintText: tr('搜索已安装应用或包名', 'Search installed app or package'),
                  prefixIcon: Icon(
                    Icons.search_rounded,
                    size: 18,
                    color: p.muted,
                  ),
                ),
              ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                title: Text(tr('显示系统应用', 'Show system apps')),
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
                              tr('没有匹配的应用', 'No matching apps'),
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
                    ? (tr('应用包名', 'Package name'))
                    : (tr('进程名', 'Process name')),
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
                      tr('点击更换', 'Change'),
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
                      tr(
                        '冲突：该应用在「分应用代理黑名单」中，会被 VPN 完全绕过，应用分流规则不会生效。',
                        'Conflict: this app bypasses the VPN via Per-app proxy, so this rule will have no effect.',
                      ),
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
                        label: tr('移出黑名单并保存', 'Remove from bypass & save'),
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
                      tr(
                        '冲突：当前为「仅代理所选应用」白名单模式，该应用不在白名单中，不会经过 VPN。',
                        'Conflict: Per-app proxy is in allow-list mode and this app is not included, so it will not use the VPN.',
                      ),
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
                        label: tr('加入白名单并保存', 'Add to allow-list & save'),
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
                  label: tr('取消', 'Cancel'),
                  variant: RoutaButtonVariant.ghost,
                  onPressed: () => Navigator.of(context).pop(),
                ),
                const SizedBox(width: 8),
                RoutaButton(
                  label: tr('保存应用规则', 'Save app rule'),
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
