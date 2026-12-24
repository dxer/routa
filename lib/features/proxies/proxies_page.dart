import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/l10n.dart';
import '../../app/state/app_controller.dart';
import '../../app/theme/routa_theme.dart';
import '../../app/widgets/add_subscription_sheet.dart';
import '../../app/widgets/dialogs.dart';
import '../../app/widgets/import_helpers.dart';
import '../../app/widgets/node_detail_sheet.dart';
import '../../app/widgets/node_editor_sheet.dart';
import '../../app/widgets/routa_widgets.dart';
import '../../core/compiler/singbox_config_compiler.dart';
import '../../core/engine/engine_service.dart';
import '../../core/models/proxy_node.dart';
import '../../core/models/routing.dart';
import '../../core/models/subscription.dart';
import '../../core/parser/subscription_fetcher.dart';

enum _NodeSort { order, latency, name }

class ProxiesPage extends ConsumerStatefulWidget {
  const ProxiesPage({super.key});

  @override
  ConsumerState<ProxiesPage> createState() => _ProxiesPageState();
}

class _ProxiesPageState extends ConsumerState<ProxiesPage> {
  String _query = '';
  _NodeSort _sort = _NodeSort.order;
  bool _onlyAvailable = false;
  bool _updatingAll = false;
  bool _testingAll = false;
  final Set<String> _updatingSubIds = {};
  final _searchCtrl = TextEditingController();
  final Set<String> _expanded = {};
  final Set<String> _testingKeys = {};

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _toggleExpand(String key, {required bool allow}) {
    if (!allow) return;
    hapticSelect();
    setState(() {
      if (!_expanded.remove(key)) {
        _expanded.add(key);
      }
    });
  }

  Future<void> _testSection(
    String key,
    List<ProxyNode> nodes,
    AppController controller,
  ) async {
    if (_testingKeys.contains(key) || nodes.isEmpty) return;
    setState(() => _testingKeys.add(key));
    try {
      await controller.testNodesDelay(nodes);
    } finally {
      if (mounted) setState(() => _testingKeys.remove(key));
    }
  }

  Future<void> _testAllNodes(
    List<ProxyNode> nodes,
    AppController controller,
    bool connected,
  ) async {
    if (!connected) {
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(content: Text(context.l10n.connect_first_to_test_latency_e6ba09)),
      );
      return;
    }
    if (_testingAll || nodes.isEmpty) return;
    setState(() => _testingAll = true);
    try {
      await controller.testNodesDelay(nodes);
    } finally {
      if (mounted) setState(() => _testingAll = false);
    }
  }

  Future<void> _updateSingle(Subscription sub, AppController controller) async {
    if (_updatingSubIds.contains(sub.id)) return;
    setState(() => _updatingSubIds.add(sub.id));
    try {
      await controller.updateSubscription(sub.id);
    } finally {
      if (mounted) setState(() => _updatingSubIds.remove(sub.id));
    }
  }

  Future<void> _updateAll(AppController controller) async {
    if (_updatingAll) return;
    setState(() => _updatingAll = true);
    try {
      await controller.updateAllSubscriptions();
    } finally {
      if (mounted) setState(() => _updatingAll = false);
    }
  }

  Future<void> _copySubUrl(Subscription sub) async {
    final url = sub.url;
    if (url == null || url.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(context.l10n.subscription_link_copied_670600)),
    );
  }

  bool _sameHeaders(Map<String, String> a, Map<String, String> b) {
    if (a.length != b.length) return false;
    for (final entry in a.entries) {
      if (b[entry.key] != entry.value) return false;
    }
    return true;
  }

  Future<void> _editSubscription(
    Subscription sub,
    AppController controller,
  ) async {
    final result =
        await showEditorPage<
          ({
            String name,
            String url,
            String userAgent,
            Map<String, String> headers,
            int autoUpdateMinutes,
          })
        >(context, (_) => _SubscriptionEditorDialog(subscription: sub));
    if (result == null) return;
    final urlChanged =
        result.url.trim().isNotEmpty && result.url.trim() != (sub.url ?? '');
    final fetchChanged =
        result.userAgent.trim() != sub.userAgent.trim() ||
        !_sameHeaders(result.headers, sub.extraHeaders);
    controller.editSubscription(
      sub.id,
      name: result.name,
      url: result.url,
      userAgent: result.userAgent,
      extraHeaders: result.headers,
      autoUpdateMinutes: result.autoUpdateMinutes,
    );
    if (urlChanged || fetchChanged) {
      await _updateSingle(sub, controller);
    }
  }

  Future<void> _deleteSubscription(
    Subscription sub,
    AppController controller,
  ) async {
    final ok = await showConfirmDialog(
      context,
      title: context.l10n.delete_arg0_b17ee5(l10nArg(sub.name)),
      message: context.l10n.arg0_nodes_will_be_removed_98e937(l10nArg(sub.nodes.length)),
      confirmLabel: context.l10n.delete_7a8c3e,
      danger: true,
    );
    if (ok) await controller.removeSubscription(sub.id);
  }

  bool _matchesNode(ProxyNode n, String q) {
    if (q.isEmpty) return true;
    return n.name.toLowerCase().contains(q) ||
        n.server.toLowerCase().contains(q) ||
        n.type.toLowerCase().contains(q) ||
        n.displayBadge().toLowerCase().contains(q);
  }

  @override
  Widget build(BuildContext context) {
    final controller = ref.read(appControllerProvider.notifier);
    final connected = ref.watch(
      appControllerProvider.select(
        (s) => s.engineStatus == EngineStatus.connected,
      ),
    );
    final subs = ref.watch(
      appControllerProvider.select((s) => s.subscriptions),
    );
    final customGroups = ref.watch(
      appControllerProvider.select((s) => s.customGroups),
    );
    final proxySelection = ref.watch(
      appControllerProvider.select(
        (s) => s.groupSelections[SingboxConfigCompiler.proxyTag],
      ),
    );
    final activeNodeTag = ref.watch(
      appControllerProvider.select((s) => s.activeNodeTag),
    );
    final selectedNodeTag = ref.watch(
      appControllerProvider.select((s) => s.settings.selectedNodeTag),
    );
    final groupSelections = ref.watch(
      appControllerProvider.select((s) => s.groupSelections),
    );
    // Only watch full latency map when filtering or sorting by latency;
    // individual node rows watch their own entry so bulk tests stay smooth.
    final latenciesForFilterOrSort =
        (_onlyAvailable || _sort == _NodeSort.latency)
        ? ref.watch(appControllerProvider.select((s) => s.latencies))
        : const <String, int?>{};
    final enabledNodes = <ProxyNode>[
      for (final s in subs)
        if (s.enabled) ...s.nodes,
    ];
    final p = context.palette;
    final isZh = context.isZh;

    // Subscriptions and groups start collapsed by default; ensure disabled
    // subscriptions are never left expanded.
    for (final s in subs) {
      if (!s.enabled) _expanded.remove('sub:${s.id}');
    }

    final width = MediaQuery.sizeOf(context).width;
    final wide = width >= 960;
    final hPad = wide ? 32.0 : 16.0;
    final q = _query.trim().toLowerCase();
    final autoSelected = connected
        ? proxySelection == SingboxConfigCompiler.autoTag
        : (selectedNodeTag == null ||
              selectedNodeTag == SingboxConfigCompiler.autoTag);

    bool nodeVisible(ProxyNode n) {
      if (!_matchesNode(n, q)) return false;
      if (_onlyAvailable) {
        return latenciesForFilterOrSort.containsKey(n.tag) &&
            latenciesForFilterOrSort[n.tag] != null;
      }
      return true;
    }

    List<ProxyNode> sortNodes(List<ProxyNode> list) {
      if (_sort == _NodeSort.order || list.length < 2) return list;
      final copy = List<ProxyNode>.of(list);
      if (_sort == _NodeSort.name) {
        copy.sort(
          (a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        );
      } else {
        copy.sort((a, b) {
          final la = latenciesForFilterOrSort[a.tag];
          final lb = latenciesForFilterOrSort[b.tag];
          if (la == null && lb == null) return 0;
          if (la == null) return 1;
          if (lb == null) return -1;
          return la.compareTo(lb);
        });
      }
      return copy;
    }

    final isEmptyAll = subs.isEmpty && customGroups.isEmpty;
    final hasRemote = subs.any((s) => s.url != null);

    return CustomScrollView(
      slivers: [
        SliverAppBar(
          pinned: true,
          primary: false,
          automaticallyImplyLeading: false,
          elevation: 0,
          scrolledUnderElevation: 0,
          backgroundColor: p.bg,
          surfaceTintColor: Colors.transparent,
          toolbarHeight: wide ? 78 : 70,
          titleSpacing: 0,
          title: Padding(
            padding: EdgeInsets.fromLTRB(hPad, wide ? 14 : 6, hPad, 0),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: RoutaPageBar(
                  title: context.l10n.proxies_05d7a6,
                  actions: [
                    if (hasRemote)
                      IconButton(
                        tooltip: context.l10n.update_all_subscriptions_a37e3b,
                        onPressed: _updatingAll
                            ? null
                            : () => _updateAll(controller),
                        icon: _updatingAll
                            ? SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: p.accent,
                                ),
                              )
                            : Icon(
                                Icons.refresh_rounded,
                                size: 21,
                                color: p.textSecondary,
                              ),
                      ),
                    PopupMenuButton<String>(
                      tooltip: context.l10n.add_22e278,
                      onSelected: (v) {
                        switch (v) {
                          case 'sub':
                            showAddSubscriptionSheet(context);
                          case 'scan':
                            scanAndImport(context, ref);
                          case 'group':
                            showCustomGroupEditorSheet(context, ref);
                          case 'node':
                            showNodeEditorSheet(context, ref);
                        }
                      },
                      icon: Icon(
                        Icons.add_rounded,
                        size: 24,
                        color: p.text,
                      ),
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: 'sub',
                          child: Row(
                            children: [
                              Icon(
                                Icons.add_link_rounded,
                                size: 18,
                                color: p.textSecondary,
                              ),
                              const SizedBox(width: 10),
                              Text(context.l10n.add_subscription_6c35d6),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'scan',
                          child: Row(
                            children: [
                              Icon(
                                Icons.qr_code_scanner_rounded,
                                size: 18,
                                color: p.textSecondary,
                              ),
                              const SizedBox(width: 10),
                              Text(context.l10n.scan_qr_d88d71),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'group',
                          child: Row(
                            children: [
                              Icon(
                                Icons.workspaces_rounded,
                                size: 18,
                                color: p.textSecondary,
                              ),
                              const SizedBox(width: 10),
                              Text(context.l10n.new_group_517627),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          value: 'node',
                          child: Row(
                            children: [
                              Icon(
                                Icons.dns_rounded,
                                size: 18,
                                color: p.textSecondary,
                              ),
                              const SizedBox(width: 10),
                              Text(context.l10n.add_node_manually_a7d8f6),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 0),
          sliver: SliverToBoxAdapter(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (isEmptyAll) ...[
                      const SizedBox(height: 16),
                      RoutaCard(
                        child: EmptyState(
                          icon: Icons.hub_outlined,
                          title: context.l10n.no_subscriptions_f47d03,
                          description: context.l10n.import_a_subscription_or_create_a_gr_0fab7b,
                          action: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            alignment: WrapAlignment.center,
                            children: [
                              RoutaButton(
                                label: context.l10n.import_736c01,
                                icon: Icons.add_link_rounded,
                                onPressed: () =>
                                    showAddSubscriptionSheet(context),
                              ),
                              RoutaButton(
                                label: context.l10n.demo_5276ee,
                                variant: RoutaButtonVariant.ghost,
                                onPressed: controller.loadDemoData,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ] else ...[
                      const SizedBox(height: 4),
                      TextField(
                        controller: _searchCtrl,
                        onChanged: (v) => setState(() => _query = v),
                        decoration: routaSearchDecoration(
                          context,
                          hintText: context.l10n.search_subscriptions_groups_nodes_eecbc5,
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
                      const SizedBox(height: 8),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _FilterChipButton(
                              label: context.l10n.available_only_19cb4f,
                              icon: Icons.check_circle_outline_rounded,
                              active: _onlyAvailable,
                              onTap: () {
                                hapticSelect();
                                setState(
                                  () => _onlyAvailable = !_onlyAvailable,
                                );
                              },
                            ),
                            const SizedBox(width: 8),
                            _SortMenu(
                              sort: _sort,
                              isZh: isZh,
                              onChanged: (v) {
                                hapticSelect();
                                setState(() => _sort = v);
                              },
                            ),
                            if (enabledNodes.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              _FilterChipButton(
                                label: _testingAll
                                    ? context.l10n.testing_9f705e
                                    : context.l10n.test_all_527b74,
                                icon: Icons.bolt_rounded,
                                active: _testingAll,
                                onTap: () => _testAllNodes(
                                  enabledNodes,
                                  controller,
                                  connected,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 10),
                      if (q.isEmpty && enabledNodes.isNotEmpty) ...[
                        _AutoTile(
                          selected: autoSelected,
                          nodeCount: enabledNodes.length,
                          onTap: () {
                            hapticSelect();
                            controller.selectTarget(
                              SingboxConfigCompiler.autoTag,
                            );
                          },
                        ),
                        const SizedBox(height: 10),
                      ],
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
        if (!isEmptyAll)
          SliverPadding(
            padding: EdgeInsets.fromLTRB(hPad, 0, hPad, 28),
            sliver: SliverToBoxAdapter(
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 1120),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Custom node groups (with explicit "节点组" badge)
                      for (final group in customGroups) ...[
                        Builder(
                          builder: (context) {
                            final key = 'grp:${group.id}';
                            final memberTags = group
                                .resolveMembers(enabledNodes)
                                .toSet();
                            final groupNodes = enabledNodes
                                .where((n) => memberTags.contains(n.tag))
                                .toList();
                            final nameMatch =
                                q.isEmpty ||
                                group.name.toLowerCase().contains(q);
                            final filteredNodes = sortNodes(
                              groupNodes.where(nodeVisible).toList(),
                            );
                            if (q.isNotEmpty &&
                                !nameMatch &&
                                filteredNodes.isEmpty) {
                              return const SizedBox.shrink();
                            }
                            final isExpanded =
                                _expanded.contains(key) ||
                                (q.isNotEmpty && filteredNodes.isNotEmpty);
                            final groupTag =
                                SingboxConfigCompiler.customGroupTag(group.id);
                            final groupSelected = connected
                                ? proxySelection == groupTag
                                : selectedNodeTag == groupTag;

                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _GroupSectionCard(
                                group: group,
                                totalCount: groupNodes.length,
                                nodes: filteredNodes,
                                expanded: isExpanded,
                                testing: _testingKeys.contains(key),
                                canTest: connected && groupNodes.isNotEmpty,
                                selectedAsExit: groupSelected,
                                compact: false,
                                onToggleExpand: () =>
                                    _toggleExpand(key, allow: true),
                                onTestAll: () =>
                                    _testSection(key, groupNodes, controller),
                                onSetExit: () {
                                  hapticSelect();
                                  controller.selectTarget(groupTag);
                                },
                                onEdit: () => showCustomGroupEditorSheet(
                                  context,
                                  ref,
                                  group: group,
                                ),
                                onDelete: () async {
                                  final ok = await showConfirmDialog(
                                    context,
                                    title: context.l10n.delete_arg0_b17ee5(l10nArg(group.name)),
                                    message: context.l10n.references_will_fall_back_to_default_b17145,
                                    confirmLabel: context.l10n.delete_7a8c3e,
                                    danger: true,
                                  );
                                  if (ok) {
                                    controller.deleteCustomGroup(group.id);
                                    if (mounted) {
                                      setState(() => _expanded.remove(key));
                                    }
                                  }
                                },
                                onSelectNode: (node) {
                                  hapticSelect();
                                  controller.selectTarget(
                                    node.tag,
                                    group: groupTag,
                                  );
                                },
                                onTestNode: connected
                                    ? (node) =>
                                          controller.testNodeDelay(node.tag)
                                    : null,
                                onShowNode: (node) => showNodeDetailSheet(
                                  context,
                                  node,
                                  onEdit: () => showNodeEditorSheet(
                                    context,
                                    ref,
                                    node: node,
                                  ),
                                ),
                                activeNodeTag:
                                    groupSelections[groupTag] ??
                                    (groupSelected ? activeNodeTag : null),
                                connected: connected,
                              ),
                            );
                          },
                        ),
                      ],
                      // All subscriptions (enabled & disabled; disabled cannot expand)
                      for (final sub in subs) ...[
                        Builder(
                          builder: (context) {
                            final key = 'sub:${sub.id}';
                            final nameMatch =
                                q.isEmpty || sub.name.toLowerCase().contains(q);
                            final filteredNodes = sortNodes(
                              sub.nodes.where(nodeVisible).toList(),
                            );
                            if (q.isNotEmpty &&
                                !nameMatch &&
                                filteredNodes.isEmpty) {
                              return const SizedBox.shrink();
                            }
                            final isExpanded =
                                sub.enabled &&
                                (_expanded.contains(key) ||
                                    (q.isNotEmpty && filteredNodes.isNotEmpty));

                            return Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _SubscriptionSectionCard(
                                subscription: sub,
                                nodes: filteredNodes,
                                expanded: isExpanded,
                                testing: _testingKeys.contains(key),
                                updating: _updatingSubIds.contains(sub.id),
                                canTest:
                                    connected &&
                                    sub.enabled &&
                                    sub.nodes.isNotEmpty,
                                compact: false,
                                onToggleExpand: () =>
                                    _toggleExpand(key, allow: sub.enabled),
                                onToggleEnabled: (enabled) {
                                  hapticSelect();
                                  if (!enabled) {
                                    setState(() => _expanded.remove(key));
                                  }
                                  controller.toggleSubscription(
                                    sub.id,
                                    enabled,
                                  );
                                },
                                onTestAll: () =>
                                    _testSection(key, sub.nodes, controller),
                                onUpdate: sub.url == null
                                    ? null
                                    : () => _updateSingle(sub, controller),
                                onEdit: () =>
                                    _editSubscription(sub, controller),
                                onCopy: sub.url == null
                                    ? null
                                    : () => _copySubUrl(sub),
                                onDelete: () =>
                                    _deleteSubscription(sub, controller),
                                onSelectNode: (node) {
                                  hapticSelect();
                                  controller.selectTarget(node.tag);
                                },
                                onTestNode: connected && sub.enabled
                                    ? (node) =>
                                          controller.testNodeDelay(node.tag)
                                    : null,
                                onShowNode: (node) => showNodeDetailSheet(
                                  context,
                                  node,
                                  onEdit: () => showNodeEditorSheet(
                                    context,
                                    ref,
                                    node: node,
                                  ),
                                ),
                                activeNodeTag: connected
                                    ? (proxySelection ==
                                              SingboxConfigCompiler.autoTag
                                          ? null
                                          : activeNodeTag)
                                    : selectedNodeTag,
                              ),
                            );
                          },
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _FilterChipButton extends StatelessWidget {
  const _FilterChipButton({
    required this.label,
    required this.icon,
    required this.active,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return FilterChip(
      selected: active,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      avatar: Icon(icon, size: 14, color: active ? p.accent : p.muted),
      label: Text(label),
      labelStyle: TextStyle(
        fontSize: 13,
        fontWeight: active ? FontWeight.w600 : FontWeight.w500,
        color: active ? p.accent : p.textSecondary,
      ),
      backgroundColor: p.surfaceAlt,
      selectedColor: p.accentSoft,
      side: const BorderSide(color: Colors.transparent),
      shape: const StadiumBorder(),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    );
  }
}

class _SortMenu extends StatelessWidget {
  const _SortMenu({
    required this.sort,
    required this.isZh,
    required this.onChanged,
  });
  final _NodeSort sort;
  final bool isZh;
  final ValueChanged<_NodeSort> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final label = switch (sort) {
      _NodeSort.order => context.l10n.default_894fc0,
      _NodeSort.latency => context.l10n.latency_f72801,
      _NodeSort.name => context.l10n.name_17ba4d,
    };
    return PopupMenuButton<_NodeSort>(
      tooltip: context.l10n.sort_baa3d0,
      onSelected: onChanged,
      itemBuilder: (_) => [
        for (final mode in _NodeSort.values)
          PopupMenuItem(
            value: mode,
            child: Row(
              children: [
                Icon(
                  mode == sort
                      ? Icons.radio_button_checked_rounded
                      : Icons.radio_button_unchecked_rounded,
                  size: 16,
                  color: mode == sort ? p.accent : p.muted,
                ),
                const SizedBox(width: 8),
                Text(switch (mode) {
                  _NodeSort.order => context.l10n.default_order_6bb479,
                  _NodeSort.latency => context.l10n.lowest_latency_a84bdf,
                  _NodeSort.name => context.l10n.name_17ba4d,
                }),
              ],
            ),
          ),
      ],
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: p.surfaceAlt,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.sort_rounded, size: 16, color: p.textSecondary),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: p.textSecondary,
              ),
            ),
            Icon(
              Icons.arrow_drop_down_rounded,
              size: 18,
              color: p.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}

class _AutoTile extends StatelessWidget {
  const _AutoTile({
    required this.selected,
    required this.nodeCount,
    required this.onTap,
  });
  final bool selected;
  final int nodeCount;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return RoutaCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      onTap: onTap,
      color: selected ? p.accentSoft : null,
      child: Row(
        children: [
          SizedBox(
            width: 24,
            height: 24,
            child: Icon(
              Icons.auto_awesome_rounded,
              size: 21,
              color: selected ? p.accent : p.textSecondary,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              context.l10n.auto_select_ee3d97,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 15,
                color: selected ? p.accent : p.text,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            context.l10n.arg0_nodes_bf5930(l10nArg(nodeCount)),
            style: TextStyle(
              fontSize: 12,
              color: p.muted,
              fontFeatures: RoutaTheme.tabular,
            ),
          ),
          if (selected) ...[
            const SizedBox(width: 8),
            Icon(Icons.check_rounded, size: 18, color: p.accent),
          ],
        ],
      ),
    );
  }
}

class _GroupExitChip extends StatelessWidget {
  const _GroupExitChip({required this.selected, required this.onTap});
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: selected ? p.accent : p.accentSoft,
      shape: const StadiumBorder(),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: selected ? null : onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                selected ? Icons.check_circle_rounded : Icons.flag_outlined,
                size: 12.5,
                color: selected ? p.accentContrast : p.accent,
              ),
              const SizedBox(width: 3),
              Text(
                selected ? (context.l10n.exit_56f436) : (context.l10n.use_f37df1),
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: selected ? p.accentContrast : p.accent,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _GroupSectionCard extends StatelessWidget {
  const _GroupSectionCard({
    required this.group,
    required this.totalCount,
    required this.nodes,
    required this.expanded,
    required this.testing,
    required this.canTest,
    required this.selectedAsExit,
    required this.compact,
    required this.onToggleExpand,
    required this.onTestAll,
    required this.onSetExit,
    required this.onEdit,
    required this.onDelete,
    required this.onSelectNode,
    required this.onTestNode,
    required this.onShowNode,
    required this.activeNodeTag,
    required this.connected,
  });

  final CustomNodeGroup group;
  final int totalCount;
  final List<ProxyNode> nodes;
  final bool expanded;
  final bool testing;
  final bool canTest;
  final bool selectedAsExit;
  final bool compact;
  final VoidCallback onToggleExpand;
  final VoidCallback onTestAll;
  final VoidCallback onSetExit;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final ValueChanged<ProxyNode> onSelectNode;
  final ValueChanged<ProxyNode>? onTestNode;
  final ValueChanged<ProxyNode> onShowNode;
  final String? activeNodeTag;
  final bool connected;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isAuto = group.kind == NodeGroupKind.urltest;
    final isFallback = group.kind == NodeGroupKind.fallback;
    final groupKindLabel = isAuto
        ? context.l10n.group_kind_auto
        : (isFallback ? context.l10n.group_kind_failover : context.l10n.group_kind_manual);

    return RoutaCard(
      padding: EdgeInsets.zero,
      border: selectedAsExit
          ? Border.all(color: p.accent.withValues(alpha: 0.35))
          : null,
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Material(
            color: expanded
                ? Color.alphaBlend(
                    p.accent.withValues(alpha: p.isDark ? 0.07 : 0.03),
                    p.surface,
                  )
                : Colors.transparent,
            child: InkWell(
              onTap: onToggleExpand,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
                child: Row(
                  children: [
                    AnimatedRotation(
                      turns: expanded ? 0.25 : 0,
                      duration: const Duration(milliseconds: 160),
                      child: Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: p.muted,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  group.name,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w600,
                                    color: p.text,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              RoutaPill(
                                label: context.l10n.group_d22ea7,
                                color: p.accent,
                                fontSize: 10,
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            context.l10n.group_summary_nodes_arg0_arg1_arg2(
                              groupKindLabel,
                              l10nArg(totalCount),
                              activeNodeTag != null
                                  ? context.l10n.group_current_suffix_arg0(
                                      activeNodeTag!,
                                    )
                                  : '',
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: p.textSecondary,
                              fontFeatures: RoutaTheme.tabular,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
                    _GroupExitChip(selected: selectedAsExit, onTap: onSetExit),
                    IconButton(
                      tooltip: context.l10n.test_delay_0289c8,
                      visualDensity: VisualDensity.compact,
                      onPressed: canTest && !testing ? onTestAll : null,
                      icon: testing
                          ? SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: p.accent,
                              ),
                            )
                          : Icon(
                              Icons.bolt_rounded,
                              size: 20,
                              color: canTest
                                  ? p.accent
                                  : p.muted.withValues(alpha: 0.5),
                            ),
                    ),
                    PopupMenuButton<String>(
                      icon: Icon(
                        Icons.more_vert_rounded,
                        size: 18,
                        color: p.muted,
                      ),
                      onSelected: (v) {
                        if (v == 'edit') {
                          onEdit();
                        } else if (v == 'delete') {
                          onDelete();
                        }
                      },
                      itemBuilder: (_) => [
                        PopupMenuItem(
                          value: 'edit',
                          child: Text(context.l10n.edit_group_57d305),
                        ),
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
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            child: !expanded
                ? const SizedBox.shrink()
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Divider(
                        height: 1,
                        indent: 14,
                        endIndent: 14,
                        color: p.border.withValues(alpha: p.isDark ? 0.6 : 0.65),
                      ),
                      if (nodes.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 14,
                          ),
                          child: Text(
                            context.l10n.no_matching_nodes_82d315,
                            style: TextStyle(fontSize: 12.5, color: p.muted),
                          ),
                        )
                      else
                        _NodeListBody(
                          key: ValueKey('group-nodes-${group.id}'),
                          nodes: nodes,
                          compact: compact,
                          activeNodeTag: activeNodeTag,
                          onSelectNode: onSelectNode,
                          onTestNode: onTestNode,
                          onShowNode: onShowNode,
                        ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }
}

class _SubscriptionSectionCard extends StatelessWidget {
  const _SubscriptionSectionCard({
    required this.subscription,
    required this.nodes,
    required this.expanded,
    required this.testing,
    required this.updating,
    required this.canTest,
    required this.compact,
    required this.onToggleExpand,
    required this.onToggleEnabled,
    required this.onTestAll,
    required this.onUpdate,
    required this.onEdit,
    required this.onCopy,
    required this.onDelete,
    required this.onSelectNode,
    required this.onTestNode,
    required this.onShowNode,
    required this.activeNodeTag,
  });

  final Subscription subscription;
  final List<ProxyNode> nodes;
  final bool expanded;
  final bool testing;
  final bool updating;
  final bool canTest;
  final bool compact;
  final VoidCallback onToggleExpand;
  final ValueChanged<bool> onToggleEnabled;
  final VoidCallback onTestAll;
  final VoidCallback? onUpdate;
  final VoidCallback onEdit;
  final VoidCallback? onCopy;
  final VoidCallback onDelete;
  final ValueChanged<ProxyNode> onSelectNode;
  final ValueChanged<ProxyNode>? onTestNode;
  final ValueChanged<ProxyNode> onShowNode;
  final String? activeNodeTag;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final sub = subscription;
    final traffic = sub.traffic;
    final updated = sub.updatedAt;
    final stamp =
        '${updated.month.toString().padLeft(2, '0')}-${updated.day.toString().padLeft(2, '0')} '
        '${updated.hour.toString().padLeft(2, '0')}:${updated.minute.toString().padLeft(2, '0')}';
    final quotaText = (traffic != null && traffic.hasQuota)
        ? ' · ${formatBytes(traffic.used)}/${formatBytes(traffic.total)}'
        : '';
    final updateError = sub.lastUpdateError?.trim() ?? '';
    final updateFailed = sub.enabled && updateError.isNotEmpty;

    return Opacity(
      opacity: sub.enabled ? 1 : 0.62,
      child: RoutaCard(
        padding: EdgeInsets.zero,
        color: sub.enabled ? p.surface : p.surfaceAlt,
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: sub.enabled ? onToggleExpand : null,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          AnimatedRotation(
                            turns: expanded ? 0.25 : 0,
                            duration: const Duration(milliseconds: 160),
                            child: Icon(
                              Icons.chevron_right_rounded,
                              size: 20,
                              color: sub.enabled ? p.muted : p.borderStrong,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(
                                        sub.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w600,
                                          color: sub.enabled
                                              ? p.text
                                              : p.textSecondary,
                                        ),
                                      ),
                                    ),
                                    if (updateFailed) ...[
                                      const SizedBox(width: 6),
                                      Tooltip(
                                        message: context.l10n.last_update_failed_arg0_85eb8a(l10nArg(updateError)),
                                        child: Icon(
                                          Icons.error_outline_rounded,
                                          size: 15,
                                          color: p.danger,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  sub.enabled
                                      ? context.l10n.subscription_status_line_arg0_arg1_arg2_arg3(
                                          l10nArg(sub.nodes.length),
                                          quotaText,
                                          stamp,
                                          updateFailed
                                              ? context.l10n.update_failed_suffix
                                              : '',
                                        )
                                      : (context.l10n.disabled_arg0_nodes_6897c5(l10nArg(sub.nodes.length))),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: p.textSecondary,
                                    fontFeatures: RoutaTheme.tabular,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton(
                            tooltip: context.l10n.test_delay_0289c8,
                            visualDensity: VisualDensity.compact,
                            onPressed: canTest && !testing ? onTestAll : null,
                            icon: testing
                                ? SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: p.accent,
                                    ),
                                  )
                                : Icon(
                                    Icons.bolt_rounded,
                                    size: 20,
                                    color: canTest
                                        ? p.accent
                                        : p.muted.withValues(alpha: 0.45),
                                  ),
                          ),
                          PopupMenuButton<String>(
                            tooltip: context.l10n.more_596bbd,
                            icon: Icon(
                              Icons.more_vert_rounded,
                              size: 19,
                              color: p.muted,
                            ),
                            onSelected: (v) {
                              switch (v) {
                                case 'toggle':
                                  onToggleEnabled(!sub.enabled);
                                case 'update':
                                  onUpdate?.call();
                                case 'edit':
                                  onEdit();
                                case 'copy':
                                  onCopy?.call();
                                case 'delete':
                                  onDelete();
                              }
                            },
                            itemBuilder: (_) => [
                              PopupMenuItem(
                                value: 'toggle',
                                child: Text(
                                  sub.enabled
                                      ? context.l10n.disable_subscription_1b5c41
                                      : context.l10n.enable_subscription_bb4ec5,
                                ),
                              ),
                              if (onUpdate != null)
                                PopupMenuItem(
                                  value: 'update',
                                  enabled: !updating,
                                  child: Row(
                                    children: [
                                      if (updating)
                                        const SizedBox(
                                          width: 14,
                                          height: 14,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 1.8,
                                          ),
                                        )
                                      else
                                        Icon(
                                          Icons.refresh_rounded,
                                          size: 16,
                                          color: p.textSecondary,
                                        ),
                                      const SizedBox(width: 8),
                                      Text(context.l10n.update_b10f3f),
                                    ],
                                  ),
                                ),
                              PopupMenuItem(
                                value: 'edit',
                                child: Text(context.l10n.edit_name_url_cf042f),
                              ),
                              if (onCopy != null)
                                PopupMenuItem(
                                  value: 'copy',
                                  child: Text(context.l10n.copy_url_f83f1f),
                                ),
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
                      if (sub.enabled && traffic != null && traffic.hasQuota)
                        Padding(
                          padding: const EdgeInsets.only(
                            left: 26,
                            right: 12,
                            top: 6,
                          ),
                          child: _TrafficStrip(traffic: traffic),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: !(expanded && sub.enabled)
                  ? const SizedBox.shrink()
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Divider(
                        height: 1,
                        indent: 14,
                        endIndent: 14,
                        color: p.border.withValues(alpha: p.isDark ? 0.6 : 0.65),
                      ),
                        if (nodes.isEmpty)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 14,
                            ),
                            child: Text(
                              context.l10n.no_matching_nodes_517f49,
                              style: TextStyle(fontSize: 12.5, color: p.muted),
                            ),
                          )
                        else
                          _NodeListBody(
                            key: ValueKey('sub-nodes-${sub.id}'),
                            nodes: nodes,
                            compact: compact,
                            activeNodeTag: activeNodeTag,
                            onSelectNode: onSelectNode,
                            onTestNode: onTestNode,
                            onShowNode: onShowNode,
                          ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TrafficStrip extends StatelessWidget {
  const _TrafficStrip({required this.traffic});
  final SubscriptionTraffic traffic;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ratio = traffic.ratio;
    final color = ratio >= 0.9
        ? p.danger
        : ratio >= 0.7
        ? p.warning
        : p.accent;
    final expire = traffic.expireAt;
    final expireText = expire == null
        ? (context.l10n.no_expiry_b8cc0a)
        : traffic.expired
        ? (context.l10n.expired_03fd90)
        : (context.l10n.arg0_d_left_ddc2ec(l10nArg(expire.difference(DateTime.now()).inDays)));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(RoutaTheme.radiusXs),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 2.5,
            backgroundColor: p.track,
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
        const SizedBox(height: 4),
        Row(
          children: [
            Text(
              '${formatBytes(traffic.used)} / ${formatBytes(traffic.total)}',
              style: TextStyle(
                fontSize: 10.5,
                color: p.muted,
                fontFamily: RoutaTheme.monoFont,
                fontFeatures: RoutaTheme.tabular,
              ),
            ),
            const Spacer(),
            Text(
              expireText,
              style: TextStyle(
                fontSize: 10.5,
                color: traffic.expired ? p.danger : p.muted,
                fontFeatures: RoutaTheme.tabular,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _NodeListBody extends StatefulWidget {
  const _NodeListBody({
    super.key,
    required this.nodes,
    required this.compact,
    required this.activeNodeTag,
    required this.onSelectNode,
    required this.onTestNode,
    required this.onShowNode,
  });

  final List<ProxyNode> nodes;
  final bool compact;
  final String? activeNodeTag;
  final ValueChanged<ProxyNode> onSelectNode;
  final ValueChanged<ProxyNode>? onTestNode;
  final ValueChanged<ProxyNode> onShowNode;

  @override
  State<_NodeListBody> createState() => _NodeListBodyState();
}

class _NodeListBodyState extends State<_NodeListBody> {
  static const _pageSize = 60;
  int _limit = _pageSize;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final nodes = widget.nodes;
    final visibleCount = nodes.length > _limit ? _limit : nodes.length;
    return Column(
      children: [
        for (var i = 0; i < visibleCount; i++) ...[
          if (i > 0)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Divider(
                height: 1,
                color: p.border.withValues(alpha: 0.45),
              ),
            ),
          _EmbeddedNodeRow(
            node: nodes[i],
            selected: widget.activeNodeTag == nodes[i].tag,
            compact: widget.compact,
            onTap: () => widget.onSelectNode(nodes[i]),
            onTest: widget.onTestNode == null
                ? null
                : () => widget.onTestNode!(nodes[i]),
            onLongPress: () => widget.onShowNode(nodes[i]),
          ),
        ],
        if (nodes.length > visibleCount)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: TextButton(
              onPressed: () => setState(() => _limit += _pageSize),
              child: Text(
                context.l10n.show_more_arg0_left_e9ba35(l10nArg(nodes.length - visibleCount)),
                style: TextStyle(
                  fontSize: 12,
                  color: p.accent,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _EmbeddedNodeRow extends ConsumerWidget {
  const _EmbeddedNodeRow({
    required this.node,
    required this.selected,
    required this.compact,
    required this.onTap,
    required this.onLongPress,
    this.onTest,
  });

  final ProxyNode node;
  final bool selected;
  final bool compact;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback? onTest;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = context.palette;
    final tag = node.tag;
    // Select only this row's latency/health so bulk delay tests do not rebuild
    // every subscription card and filter bar on screen.
    final tested = ref.watch(
      appControllerProvider.select((s) => s.latencies.containsKey(tag)),
    );
    final latency = ref.watch(
      appControllerProvider.select((s) => s.latencies[tag]),
    );
    final health = ref.watch(
      appControllerProvider.select((s) => s.health[tag] ?? const <bool>[]),
    );
    final lColor = !tested ? p.muted : latencyColor(context, latency);
    final latencyText = !tested
        ? '—'
        : (latency == null ? context.l10n.to_333f36 : '${latency}ms');

    return Material(
      color: selected ? p.accentSoft : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: 16,
            vertical: compact ? 10 : 12,
          ),
          child: Row(
            children: [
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
                        fontSize: compact ? 14 : 14.5,
                        fontWeight: selected
                            ? FontWeight.w600
                            : FontWeight.w400,
                        color: selected ? p.accent : p.text,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      node.type.toUpperCase(),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: selected
                            ? p.accent.withValues(alpha: 0.78)
                            : p.muted,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ],
                ),
              ),
              if (!compact && health.isNotEmpty) ...[
                const SizedBox(width: 8),
                HealthDots(history: health),
              ],
              const SizedBox(width: 8),
              InkWell(
                borderRadius: BorderRadius.circular(RoutaTheme.radiusXs),
                onTap: onTest,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 4,
                  ),
                  child: Text(
                    latencyText,
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w500,
                      fontFamily: RoutaTheme.monoFont,
                      fontFeatures: RoutaTheme.tabular,
                      color: lColor,
                    ),
                  ),
                ),
              ),
              if (selected) ...[
                const SizedBox(width: 4),
                Icon(Icons.check_rounded, size: 17, color: p.accent),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _SubscriptionEditorDialog extends StatefulWidget {
  const _SubscriptionEditorDialog({required this.subscription});
  final Subscription subscription;

  @override
  State<_SubscriptionEditorDialog> createState() =>
      _SubscriptionEditorDialogState();
}

class _SubscriptionEditorDialogState extends State<_SubscriptionEditorDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _urlCtrl;
  late final TextEditingController _uaCtrl;
  late final TextEditingController _headersCtrl;
  int _autoUpdateMinutes = Subscription.defaultAutoUpdateMinutes;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.subscription.name);
    _urlCtrl = TextEditingController(text: widget.subscription.url ?? '');
    _uaCtrl = TextEditingController(text: widget.subscription.userAgent);
    _headersCtrl = TextEditingController(
      text: SubscriptionFetcher.formatHeaders(widget.subscription.extraHeaders),
    );
    _autoUpdateMinutes = widget.subscription.autoUpdateMinutes;
  }

  void _submit() {
    final url = _urlCtrl.text.trim();
    final editableUrl =
        widget.subscription.kind == SubscriptionKind.remote ||
        widget.subscription.url != null;
    var headers = widget.subscription.extraHeaders;
    if (editableUrl) {
      final uri = Uri.tryParse(url);
      if (uri == null ||
          (uri.scheme != 'http' && uri.scheme != 'https') ||
          uri.host.isEmpty) {
        setState(
          () => _error = context.l10n.enter_a_valid_http_s_subscription_ur_c091d6,
        );
        return;
      }
      final parsed = SubscriptionFetcher.parseHeaders(_headersCtrl.text);
      if (parsed.badLine != null) {
        setState(() {
          _error = context.l10n.header_line_arg0_must_be_key_value_573757(l10nArg(parsed.badLine));
        });
        return;
      }
      headers = parsed.headers;
    }
    Navigator.of(context).pop((
      name: _nameCtrl.text,
      url: url,
      userAgent: editableUrl
          ? _uaCtrl.text.trim()
          : widget.subscription.userAgent,
      headers: headers,
      autoUpdateMinutes: _autoUpdateMinutes,
    ));
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _urlCtrl.dispose();
    _uaCtrl.dispose();
    _headersCtrl.dispose();
    super.dispose();
  }

  String _intervalLabel(int minutes, bool isZh) {
    return switch (minutes) {
      0 => context.l10n.off_4b212d,
      360 => context.l10n.every_6_h_ab7a38,
      720 => context.l10n.every_12_h_2430f3,
      1440 => context.l10n.every_24_h_9410bf,
      4320 => context.l10n.every_3_days_6952a0,
      _ => context.l10n.every_arg0_h_128e9c(l10nArg(minutes ~/ 60)),
    };
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isZh = context.isZh;
    final editableUrl =
        widget.subscription.kind == SubscriptionKind.remote ||
        widget.subscription.url != null;
    final intervalOptions = <int>[0, 360, 720, 1440, 4320];
    if (!intervalOptions.contains(_autoUpdateMinutes)) {
      intervalOptions.add(_autoUpdateMinutes);
      intervalOptions.sort();
    }
    return RoutaSubpageScaffold(
      title: context.l10n.edit_subscription_f6de46,
      bottom: RoutaButton(
        label: context.l10n.save_78ee9d,
        icon: Icons.check_rounded,
        expand: true,
        onPressed: _submit,
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          TextField(
            controller: _nameCtrl,
            autofocus: true,
            decoration: InputDecoration(labelText: context.l10n.name_4f8e99),
          ),
          if (editableUrl) ...[
            const SizedBox(height: 14),
            TextField(
              controller: _urlCtrl,
              keyboardType: TextInputType.url,
              maxLines: 3,
              minLines: 1,
              style: TextStyle(fontFamily: RoutaTheme.monoFont, fontSize: 12),
              decoration: InputDecoration(
                labelText: context.l10n.subscription_url_c4aac8,
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _uaCtrl,
              decoration: const InputDecoration(labelText: 'User-Agent'),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _headersCtrl,
              maxLines: 3,
              minLines: 2,
              style: TextStyle(fontFamily: RoutaTheme.monoFont, fontSize: 12),
              decoration: InputDecoration(
                labelText: context.l10n.headers_key_value_per_line_c1ee20,
                hintText: 'X-Token: ...\nReferer: https://...',
              ),
            ),
          ],
          const SizedBox(height: 14),
          InputDecorator(
            decoration: InputDecoration(
              labelText: context.l10n.subscription_auto_update_7eb2f3,
            ),
            child: DropdownButtonHideUnderline(
              child: DropdownButton<int>(
                value: _autoUpdateMinutes,
                isExpanded: true,
                items: [
                  for (final minutes in intervalOptions)
                    DropdownMenuItem(
                      value: minutes,
                      child: Text(_intervalLabel(minutes, isZh)),
                    ),
                ],
                onChanged: (value) {
                  if (value == null) return;
                  setState(() => _autoUpdateMinutes = value);
                },
              ),
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: TextStyle(fontSize: 12.5, color: p.danger)),
          ],
          const SizedBox(height: 12),
          Text(
            context.l10n.changing_url_or_fetch_settings_re_fe_4616b7,
            style: TextStyle(fontSize: 12.5, color: p.muted, height: 1.4),
          ),
        ],
      ),
    );
  }
}
