import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/engine/engine_service.dart';
import '../../core/models/proxy_node.dart';
import '../../core/models/routing.dart';
import '../l10n.dart';
import '../state/app_controller.dart';
import '../theme/routa_theme.dart';
import 'routa_widgets.dart';

/// Two-step, scope-first node switcher: choose a subscription or node group,
/// then choose (or optimize within) its concrete nodes.
Future<void> showQuickNodeSheet(BuildContext context, {VoidCallback? onManageAll}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (_) => _QuickNodeSheet(onManageAll: onManageAll),
  );
}

class _QuickNodeSheet extends ConsumerStatefulWidget {
  const _QuickNodeSheet({this.onManageAll});

  final VoidCallback? onManageAll;

  @override
  ConsumerState<_QuickNodeSheet> createState() => _QuickNodeSheetState();
}

class _QuickNodeSheetState extends ConsumerState<_QuickNodeSheet> {
  final _scopeSearchCtrl = TextEditingController();
  final _nodeSearchCtrl = TextEditingController();
  String? _scopeKey;
  String _scopeQuery = '';
  String _nodeQuery = '';
  bool _testing = false;

  @override
  void dispose() {
    _scopeSearchCtrl.dispose();
    _nodeSearchCtrl.dispose();
    super.dispose();
  }

  ({String title, List<ProxyNode> nodes})? _resolveScope(
    AppState state,
    String? scopeKey,
  ) {
    if (scopeKey == null) return null;
    if (scopeKey.startsWith('sub:')) {
      final id = scopeKey.substring('sub:'.length);
      final sub = state.subscriptions.where((s) => s.id == id).firstOrNull;
      if (sub == null) return null;
      return (title: sub.name, nodes: sub.nodes);
    }
    if (scopeKey.startsWith('grp:')) {
      final id = scopeKey.substring('grp:'.length);
      final group = state.customGroups.where((g) => g.id == id).firstOrNull;
      if (group == null) return null;
      final tags = group.resolveMembers(state.enabledNodes).toSet();
      return (
        title: group.name,
        nodes: state.enabledNodes.where((n) => tags.contains(n.tag)).toList(),
      );
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(appControllerProvider);
    final p = context.palette;
    final scope = _resolveScope(state, _scopeKey);

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.72,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: _scopeKey == null || scope == null
                  ? _buildScopePicker(context, state, p)
                  : _buildNodePicker(context, state, p, scope),
            ),
            if (widget.onManageAll != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                child: RoutaButton(
                  label: context.l10n.manage_all_nodes_subscriptions_629c6f,
                  icon: Icons.tune_rounded,
                  variant: RoutaButtonVariant.ghost,
                  expand: true,
                  onPressed: () {
                    Navigator.of(context).pop();
                    widget.onManageAll!();
                  },
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildScopePicker(
    BuildContext context,
    AppState state,
    RoutaPalette p,
  ) {
    final q = _scopeQuery.trim().toLowerCase();
    final subs = state.subscriptions.where((s) => s.enabled).where((s) {
      return q.isEmpty || s.name.toLowerCase().contains(q);
    }).toList();
    final groups = state.customGroups.where((g) {
      return q.isEmpty || g.name.toLowerCase().contains(q);
    }).toList();
    final hasAny = state.subscriptions.any((s) => s.enabled) ||
        state.customGroups.isNotEmpty;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 10, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  context.l10n.choose_subscription_or_group_8a4f1c,
                  style: context.texts.titleLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                tooltip: context.l10n.close_3d24bb,
                onPressed: () => Navigator.of(context).pop(),
                icon: Icon(Icons.close_rounded, size: 20, color: p.muted),
              ),
            ],
          ),
        ),
        if (hasAny)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
            child: TextField(
              controller: _scopeSearchCtrl,
              onChanged: (v) => setState(() => _scopeQuery = v),
              decoration: routaSearchDecoration(
                context,
                hintText: context.l10n.search_subscription_or_group_9d3e1a,
                onSurface: true,
                suffixIcon: _scopeQuery.isEmpty
                    ? null
                    : IconButton(
                        icon: Icon(
                          Icons.close_rounded,
                          size: 17,
                          color: p.muted,
                        ),
                        onPressed: () {
                          _scopeSearchCtrl.clear();
                          setState(() => _scopeQuery = '');
                        },
                      ),
              ),
            ),
          ),
        if (!hasAny)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            child: EmptyState(
              icon: Icons.hub_outlined,
              title: context.l10n.no_nodes_yet_b3a39c,
              description: context.l10n
                  .import_a_subscription_to_switch_line_0c05af,
              compact: true,
            ),
          )
        else
          Flexible(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
              children: [
                if (subs.isNotEmpty) ...[
                  _SheetSectionLabel(
                    label: context.l10n.subscriptions_section_5c2d9e,
                  ),
                  for (final sub in subs)
                    _ScopeOption(
                      icon: Icons.playlist_play_rounded,
                      title: sub.name,
                      subtitle: context.l10n.arg0_nodes_bf5930(
                        l10nArg(sub.nodes.length),
                      ),
                      selected: state.settings.selectedScope == 'sub:${sub.id}',
                      onTap: () {
                        hapticSelect();
                        setState(() {
                          _scopeKey = 'sub:${sub.id}';
                          _nodeQuery = '';
                          _nodeSearchCtrl.clear();
                        });
                      },
                    ),
                ],
                if (groups.isNotEmpty) ...[
                  if (subs.isNotEmpty) const SizedBox(height: 10),
                  _SheetSectionLabel(label: context.l10n.groups_c1a323),
                  for (final group in groups)
                    _ScopeOption(
                      icon: group.kind == NodeGroupKind.fallback
                          ? Icons.swap_calls_rounded
                          : group.kind == NodeGroupKind.urltest
                          ? Icons.auto_awesome_rounded
                          : Icons.workspaces_rounded,
                      title: group.name,
                      subtitle: context.l10n.group_nodes_count_kind_arg0_arg1(
                        l10nArg(group.resolveMembers(state.enabledNodes).length),
                        group.kind == NodeGroupKind.urltest
                            ? context.l10n.group_kind_auto
                            : group.kind == NodeGroupKind.fallback
                            ? context.l10n.group_kind_failover
                            : context.l10n.group_kind_manual,
                      ),
                      selected: state.settings.selectedScope ==
                          'grp:${group.id}',
                      onTap: () {
                        hapticSelect();
                        setState(() {
                          _scopeKey = 'grp:${group.id}';
                          _nodeQuery = '';
                          _nodeSearchCtrl.clear();
                        });
                      },
                    ),
                ],
                if (subs.isEmpty && groups.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 24),
                    child: Text(
                      context.l10n.no_matching_node_or_group_a11519,
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 12.5, color: p.muted),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildNodePicker(
    BuildContext context,
    AppState state,
    RoutaPalette p,
    ({String title, List<ProxyNode> nodes}) scope,
  ) {
    final controller = ref.read(appControllerProvider.notifier);
    final navigator = Navigator.of(context);
    final connected = state.engineStatus == EngineStatus.connected;
    final selectedNodeTag = state.settings.selectedNodeTag;
    final q = _nodeQuery.trim().toLowerCase();
    final nodes = List<ProxyNode>.of(scope.nodes)
      ..sort((a, b) {
        final la = state.latencies[a.tag];
        final lb = state.latencies[b.tag];
        if (la != null && lb != null) return la.compareTo(lb);
        if (la != null) return -1;
        if (lb != null) return 1;
        return 0;
      });
    final filtered = q.isEmpty
        ? nodes
        : nodes
              .where(
                (n) =>
                    n.name.toLowerCase().contains(q) ||
                    n.server.toLowerCase().contains(q) ||
                    n.displayBadge().toLowerCase().contains(q),
              )
              .toList();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 6),
          child: Row(
            children: [
              IconButton(
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                onPressed: () => setState(() {
                  _scopeKey = null;
                  _nodeQuery = '';
                  _nodeSearchCtrl.clear();
                }),
                icon: Icon(Icons.arrow_back_rounded, color: p.text),
              ),
              Expanded(
                child: Text(
                  scope.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: context.texts.titleLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                tooltip: context.l10n.close_3d24bb,
                onPressed: () => Navigator.of(context).pop(),
                icon: Icon(Icons.close_rounded, size: 20, color: p.muted),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
          child: Row(
            children: [
              Expanded(
                child: Tooltip(
                  message: connected
                      ? context.l10n.test_all_node_latencies_c40388
                      : context.l10n.connect_to_test_latency_ddd8d4,
                  child: RoutaButton(
                    label: context.l10n.test_9ef8ea,
                    icon: Icons.bolt_rounded,
                    variant: RoutaButtonVariant.tonal,
                    compact: true,
                    expand: true,
                    busy: _testing,
                    onPressed: !connected || _testing || scope.nodes.isEmpty
                        ? null
                        : () async {
                            setState(() => _testing = true);
                            try {
                              await controller.testNodesDelay(scope.nodes);
                            } finally {
                              if (mounted) setState(() => _testing = false);
                            }
                          },
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Tooltip(
                  message: context.l10n.optimize_in_scope_tooltip_7e1a3b,
                  child: RoutaButton(
                    label: context.l10n.optimize_ac1c36,
                    icon: Icons.auto_awesome_rounded,
                    variant: RoutaButtonVariant.tonal,
                    compact: true,
                    expand: true,
                    busy: state.switching,
                    onPressed: !connected || state.switching
                        ? null
                        : () async {
                            hapticSelect();
                            await controller.optimizeInScope(_scopeKey!);
                            if (!mounted) return;
                            navigator.pop();
                          },
                  ),
                ),
              ),
            ],
          ),
        ),
        if (scope.nodes.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
            child: TextField(
              controller: _nodeSearchCtrl,
              onChanged: (v) => setState(() => _nodeQuery = v),
              decoration: routaSearchDecoration(
                context,
                hintText: context.l10n.search_node_server_protocol_559633,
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
          ),
        if (scope.nodes.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            child: EmptyState(
              icon: Icons.hub_outlined,
              title: context.l10n.no_nodes_in_scope_4f8c2d,
              compact: true,
            ),
          )
        else if (filtered.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Text(
              context.l10n.no_matching_node_or_group_a11519,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12.5, color: p.muted),
            ),
          )
        else
          Flexible(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
              children: [
                _SheetSectionLabel(
                  label: context.l10n.nodes_arg0_matches_85cc1c(
                    l10nArg(filtered.length),
                  ),
                ),
                for (final node in filtered)
                  _QuickNodeRow(
                    node: node,
                    latency: state.latencies[node.tag],
                    tested: state.latencies.containsKey(node.tag),
                    selected: selectedNodeTag == node.tag,
                    onTap: () {
                      hapticSelect();
                      controller.selectTarget(node.tag, scope: _scopeKey);
                      Navigator.of(context).pop();
                    },
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _SheetSectionLabel extends StatelessWidget {
  const _SheetSectionLabel({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 4, 6, 6),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: p.muted,
          letterSpacing: 0.2,
        ),
      ),
    );
  }
}

class _ScopeOption extends StatelessWidget {
  const _ScopeOption({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Material(
        color: selected ? p.accentSoft : Colors.transparent,
        borderRadius: BorderRadius.circular(RoutaTheme.radiusSm),
        child: InkWell(
          borderRadius: BorderRadius.circular(RoutaTheme.radiusSm),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
            child: Row(
              children: [
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: selected ? p.accent : p.surfaceAlt,
                    borderRadius: BorderRadius.circular(RoutaTheme.radiusXs),
                  ),
                  child: Icon(
                    icon,
                    size: 17,
                    color: selected ? p.accentContrast : p.textSecondary,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: selected ? p.accent : p.text,
                        ),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: p.muted,
                          fontFeatures: RoutaTheme.tabular,
                        ),
                      ),
                    ],
                  ),
                ),
                if (selected) ...[
                  const SizedBox(width: 6),
                  Icon(Icons.check_circle_rounded, size: 18, color: p.accent),
                ],
                const SizedBox(width: 2),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: p.muted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _QuickNodeRow extends StatelessWidget {
  const _QuickNodeRow({
    required this.node,
    required this.latency,
    required this.tested,
    required this.selected,
    required this.onTap,
  });

  final ProxyNode node;
  final int? latency;
  final bool tested;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final lColor = latencyColor(context, latency);
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: selected ? p.accentSoft : Colors.transparent,
        borderRadius: BorderRadius.circular(RoutaTheme.radiusSm),
        child: InkWell(
          borderRadius: BorderRadius.circular(RoutaTheme.radiusSm),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: Row(
                    children: [
                      Flexible(
                        child: Text(
                          node.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight:
                                selected ? FontWeight.w600 : FontWeight.w500,
                            color: selected ? p.accent : p.text,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 92),
                        child: Text(
                          node.displayBadge(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w600,
                            color: selected
                                ? p.accent.withValues(alpha: 0.9)
                                : p.muted,
                            fontFamily: RoutaTheme.monoFont,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                if (tested)
                  Text(
                    latency == null ? '—' : '${latency}ms',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w600,
                      fontFamily: RoutaTheme.monoFont,
                      fontFeatures: RoutaTheme.tabular,
                      color: lColor,
                    ),
                  ),
                if (selected) ...[
                  const SizedBox(width: 6),
                  Icon(Icons.check_rounded, size: 17, color: p.accent),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
