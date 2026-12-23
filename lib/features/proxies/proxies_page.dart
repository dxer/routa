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
  bool _hideTimeout = false;
  bool _onlyAvailable = false;
  bool _updatingAll = false;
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
      SnackBar(content: Text(tr('已复制订阅链接', 'Subscription link copied'))),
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
        await showDialog<
          ({
            String name,
            String url,
            String userAgent,
            Map<String, String> headers,
            int autoUpdateMinutes,
          })
        >(
          context: context,
          builder: (_) => _SubscriptionEditorDialog(subscription: sub),
        );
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
      title: trArgs('删除「{0}」？', 'Delete "{0}"?', [sub.name]),
      message: trArgs('将移除该订阅的 {0} 个节点。', '{0} nodes will be removed.', [
        sub.nodes.length,
      ]),
      confirmLabel: tr('删除', 'Delete'),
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
    final state = ref.watch(appControllerProvider);
    final controller = ref.read(appControllerProvider.notifier);
    final p = context.palette;
    final isZh = context.isZh;
    final connected = state.engineStatus == EngineStatus.connected;
    final subs = state.subscriptions;
    final customGroups = state.customGroups;
    final enabledNodes = state.enabledNodes;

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
        ? state.groupSelections[SingboxConfigCompiler.proxyTag] ==
              SingboxConfigCompiler.autoTag
        : (state.settings.selectedNodeTag == null ||
              state.settings.selectedNodeTag == SingboxConfigCompiler.autoTag);

    bool nodeVisible(ProxyNode n) {
      if (!_matchesNode(n, q)) return false;
      final tested = state.latencies.containsKey(n.tag);
      final latency = state.latencies[n.tag];
      if (_onlyAvailable) return tested && latency != null;
      if (_hideTimeout && tested && latency == null) return false;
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
          final la = state.latencies[a.tag];
          final lb = state.latencies[b.tag];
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
        SliverPadding(
          padding: EdgeInsets.fromLTRB(hPad, wide ? 14 : 6, hPad, 0),
          sliver: SliverToBoxAdapter(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 1120),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    RoutaPageBar(
                      title: tr('节点', 'Proxies'),
                      actions: [
                        IconButton(
                          tooltip: tr('扫码导入', 'Scan QR'),
                          onPressed: () => scanAndImport(context, ref),
                          icon: Icon(
                            Icons.qr_code_scanner_rounded,
                            size: 20,
                            color: p.textSecondary,
                          ),
                        ),
                        IconButton(
                          tooltip: tr('添加订阅', 'Add subscription'),
                          onPressed: () => showAddSubscriptionSheet(context),
                          icon: Icon(
                            Icons.add_link_rounded,
                            size: 21,
                            color: p.textSecondary,
                          ),
                        ),
                        IconButton(
                          tooltip: tr('新建节点组', 'New group'),
                          onPressed: () =>
                              showCustomGroupEditorSheet(context, ref),
                          icon: Icon(
                            Icons.workspaces_outlined,
                            size: 20,
                            color: p.textSecondary,
                          ),
                        ),
                        PopupMenuButton<String>(
                          tooltip: tr('更多', 'More'),
                          onSelected: (v) {
                            if (v == 'update_all') {
                              _updateAll(controller);
                            } else if (v == 'node') {
                              showNodeEditorSheet(context, ref);
                            }
                          },
                          icon: Icon(
                            Icons.more_vert_rounded,
                            size: 20,
                            color: p.textSecondary,
                          ),
                          itemBuilder: (_) => [
                            if (hasRemote)
                              PopupMenuItem(
                                value: 'update_all',
                                enabled: !_updatingAll,
                                child: Text(
                                  tr('更新全部订阅', 'Update all subscriptions'),
                                ),
                              ),
                            PopupMenuItem(
                              value: 'node',
                              child: Text(tr('手动添加节点', 'Add node manually')),
                            ),
                          ],
                        ),
                      ],
                    ),
                    if (isEmptyAll) ...[
                      const SizedBox(height: 16),
                      RoutaCard(
                        child: EmptyState(
                          icon: Icons.hub_outlined,
                          title: tr('暂无订阅', 'No subscriptions'),
                          description: tr(
                            '导入订阅或创建自定义节点组',
                            'Import a subscription or create a group',
                          ),
                          action: Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            alignment: WrapAlignment.center,
                            children: [
                              RoutaButton(
                                label: tr('导入订阅', 'Import'),
                                icon: Icons.add_link_rounded,
                                onPressed: () =>
                                    showAddSubscriptionSheet(context),
                              ),
                              RoutaButton(
                                label: tr('示例数据', 'Demo'),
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
                        decoration: InputDecoration(
                          hintText: tr(
                            '搜索订阅 / 节点组 / 节点',
                            'Search subscriptions / groups / nodes',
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
                      const SizedBox(height: 8),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _FilterChipButton(
                              label: tr('隐藏超时', 'Hide timeout'),
                              icon: Icons.timer_off_outlined,
                              active: _hideTimeout,
                              onTap: () {
                                hapticSelect();
                                setState(() => _hideTimeout = !_hideTimeout);
                              },
                            ),
                            const SizedBox(width: 6),
                            _FilterChipButton(
                              label: tr('仅看可用', 'Available only'),
                              icon: Icons.check_circle_outline_rounded,
                              active: _onlyAvailable,
                              onTap: () {
                                hapticSelect();
                                setState(
                                  () => _onlyAvailable = !_onlyAvailable,
                                );
                              },
                            ),
                            const SizedBox(width: 6),
                            _SortMenu(
                              sort: _sort,
                              isZh: isZh,
                              onChanged: (v) {
                                hapticSelect();
                                setState(() => _sort = v);
                              },
                            ),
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
                                ? state.groupSelections[SingboxConfigCompiler
                                          .proxyTag] ==
                                      groupTag
                                : state.settings.selectedNodeTag == groupTag;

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
                                state: state,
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
                                    title: trArgs('删除「{0}」？', 'Delete "{0}"?', [
                                      group.name,
                                    ]),
                                    message: tr(
                                      '引用该组的场景与规则将回退至默认代理。',
                                      'References will fall back to default proxy.',
                                    ),
                                    confirmLabel: tr('删除', 'Delete'),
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
                                    state.groupSelections[groupTag] ??
                                    (groupSelected
                                        ? state.activeNodeTag
                                        : null),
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
                                state: state,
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
                                    ? (state.groupSelections[SingboxConfigCompiler
                                                  .proxyTag] ==
                                              SingboxConfigCompiler.autoTag
                                          ? null
                                          : state.activeNodeTag)
                                    : state.settings.selectedNodeTag,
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
        fontSize: 12,
        fontWeight: active ? FontWeight.w700 : FontWeight.w500,
        color: active ? p.accent : p.textSecondary,
      ),
      backgroundColor: p.surface,
      selectedColor: p.accentSoft,
      side: BorderSide(
        color: active ? p.accent.withValues(alpha: 0.45) : p.border,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(RoutaTheme.radiusSm),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      visualDensity: const VisualDensity(horizontal: -2, vertical: -2),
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
      _NodeSort.order => tr('默认排序', 'Default'),
      _NodeSort.latency => tr('延迟升序', 'Latency'),
      _NodeSort.name => tr('名称排序', 'Name'),
    };
    return PopupMenuButton<_NodeSort>(
      tooltip: tr('排序方式', 'Sort'),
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
                  _NodeSort.order => tr('默认顺序', 'Default order'),
                  _NodeSort.latency => tr('延迟升序', 'Lowest latency'),
                  _NodeSort.name => tr('名称排序', 'Name'),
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
      border: selected
          ? Border.all(color: p.accent.withValues(alpha: 0.32))
          : null,
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: p.accentSoft,
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.auto_awesome_rounded, size: 20, color: p.accent),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Text(
              tr('自动优选', 'Auto select'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 15,
                color: selected ? p.accent : p.text,
              ),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            trArgs('{0} 节点', '{0} nodes', [nodeCount]),
            style: TextStyle(
              fontSize: 11.5,
              color: p.muted,
              fontFeatures: RoutaTheme.tabular,
            ),
          ),
          const SizedBox(width: 6),
          RoutaPill(
            label: 'URLTest',
            color: p.accent,
            mono: true,
            fontSize: 10,
          ),
          if (selected) ...[
            const SizedBox(width: 6),
            Icon(Icons.check_circle_rounded, size: 17, color: p.accent),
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
                selected ? (tr('当前出口', 'Exit')) : (tr('设为出口', 'Use')),
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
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
    required this.state,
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
  final AppState state;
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
    final groupKindZh = isAuto ? '自动优选' : (isFallback ? '故障转移' : '手动选择');
    final groupKindEn = isAuto
        ? 'URLTest'
        : (isFallback ? 'Failover' : 'Selector');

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
                                label: tr('节点组', 'Group'),
                                color: p.accent,
                                fontSize: 10,
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            trArgs('{0} · {1} 节点{2}', '{3} · {1} nodes{4}', [
                              groupKindZh,
                              totalCount,
                              activeNodeTag != null
                                  ? " · 当前 $activeNodeTag"
                                  : "",
                              groupKindEn,
                              activeNodeTag != null ? " · $activeNodeTag" : "",
                            ]),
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
                      tooltip: tr('测延迟', 'Test delay'),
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
                          child: Text(tr('编辑节点组', 'Edit group')),
                        ),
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
            ),
          ),
          if (expanded) ...[
            Divider(height: 1, color: p.border),
            if (nodes.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                child: Text(
                  tr('暂无匹配节点，点击右上角编辑添加', 'No matching nodes'),
                  style: TextStyle(fontSize: 12.5, color: p.muted),
                ),
              )
            else
              _NodeListBody(
                key: ValueKey('group-nodes-${group.id}'),
                nodes: nodes,
                compact: compact,
                state: state,
                activeNodeTag: activeNodeTag,
                onSelectNode: onSelectNode,
                onTestNode: onTestNode,
                onShowNode: onShowNode,
              ),
          ],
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
    required this.state,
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
  final AppState state;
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
                                          fontSize: 14.5,
                                          fontWeight: FontWeight.w700,
                                          color: sub.enabled
                                              ? p.text
                                              : p.textSecondary,
                                        ),
                                      ),
                                    ),
                                    if (updateFailed) ...[
                                      const SizedBox(width: 6),
                                      Tooltip(
                                        message: trArgs(
                                          '上次更新失败：{0}',
                                          'Last update failed: {0}',
                                          [updateError],
                                        ),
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
                                      ? (trArgs(
                                          '{0} 节点{1} · 更新 {2}{3}',
                                          '{0} nodes{1} · {2}{4}',
                                          [
                                            sub.nodes.length,
                                            quotaText,
                                            stamp,
                                            updateFailed ? ' · 上次失败' : '',
                                            updateFailed
                                                ? ' · last failed'
                                                : '',
                                          ],
                                        ))
                                      : (trArgs(
                                          '已关闭 · {0} 节点',
                                          'Disabled · {0} nodes',
                                          [sub.nodes.length],
                                        )),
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
                            tooltip: tr('测延迟', 'Test delay'),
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
                          Transform.scale(
                            scale: 0.88,
                            child: Switch(
                              value: sub.enabled,
                              onChanged: onToggleEnabled,
                            ),
                          ),
                          PopupMenuButton<String>(
                            icon: Icon(
                              Icons.more_vert_rounded,
                              size: 18,
                              color: p.muted,
                            ),
                            onSelected: (v) {
                              switch (v) {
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
                                      Text(tr('更新订阅', 'Update')),
                                    ],
                                  ),
                                ),
                              PopupMenuItem(
                                value: 'edit',
                                child: Text(tr('编辑名称与链接', 'Edit name & URL')),
                              ),
                              if (onCopy != null)
                                PopupMenuItem(
                                  value: 'copy',
                                  child: Text(tr('复制订阅链接', 'Copy URL')),
                                ),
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
            if (expanded && sub.enabled) ...[
              Divider(height: 1, color: p.border),
              if (nodes.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  child: Text(
                    tr('无匹配节点', 'No matching nodes'),
                    style: TextStyle(fontSize: 12.5, color: p.muted),
                  ),
                )
              else
                _NodeListBody(
                  key: ValueKey('sub-nodes-${sub.id}'),
                  nodes: nodes,
                  compact: compact,
                  state: state,
                  activeNodeTag: activeNodeTag,
                  onSelectNode: onSelectNode,
                  onTestNode: onTestNode,
                  onShowNode: onShowNode,
                ),
            ],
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
        ? (tr('长期有效', 'No expiry'))
        : traffic.expired
        ? (tr('已过期', 'Expired'))
        : (trArgs('{0} 天后到期', '{0}d left', [
            expire.difference(DateTime.now()).inDays,
          ]));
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
    required this.state,
    required this.activeNodeTag,
    required this.onSelectNode,
    required this.onTestNode,
    required this.onShowNode,
  });

  final List<ProxyNode> nodes;
  final bool compact;
  final AppState state;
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
              padding: const EdgeInsets.only(left: 56, right: 14),
              child: Divider(
                height: 1,
                color: p.border.withValues(alpha: 0.55),
              ),
            ),
          _EmbeddedNodeRow(
            node: nodes[i],
            selected: widget.activeNodeTag == nodes[i].tag,
            compact: widget.compact,
            latency: widget.state.latencies[nodes[i].tag],
            tested: widget.state.latencies.containsKey(nodes[i].tag),
            health: widget.state.health[nodes[i].tag] ?? const [],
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
                trArgs('显示更多（剩余 {0} 个）', 'Show more ({0} left)', [
                  nodes.length - visibleCount,
                ]),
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

class _EmbeddedNodeRow extends StatelessWidget {
  const _EmbeddedNodeRow({
    required this.node,
    required this.selected,
    required this.compact,
    required this.latency,
    required this.tested,
    required this.health,
    required this.onTap,
    required this.onLongPress,
    this.onTest,
  });

  final ProxyNode node;
  final bool selected;
  final bool compact;
  final int? latency;
  final bool tested;
  final List<bool> health;
  final VoidCallback onTap;
  final VoidCallback onLongPress;
  final VoidCallback? onTest;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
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
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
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
                          fontFamily: RoutaTheme.monoFont,
                          color: selected
                              ? p.accent.withValues(alpha: 0.9)
                              : p.muted,
                        ),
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
                    horizontal: 4,
                    vertical: 3,
                  ),
                  child: LatencyPill(latency: latency, untested: !tested),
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
          () => _error = tr(
            '请输入有效的 http(s) 订阅链接',
            'Enter a valid http(s) subscription URL',
          ),
        );
        return;
      }
      final parsed = SubscriptionFetcher.parseHeaders(_headersCtrl.text);
      if (parsed.badLine != null) {
        setState(() {
          _error = trArgs(
            '请求头第 {0} 行格式应为 Key: Value',
            'Header line {0} must be Key: Value',
            [parsed.badLine],
          );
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
      0 => tr('关闭', 'Off'),
      360 => tr('每 6 小时', 'Every 6 h'),
      720 => tr('每 12 小时', 'Every 12 h'),
      1440 => tr('每 24 小时', 'Every 24 h'),
      4320 => tr('每 3 天', 'Every 3 days'),
      _ => trArgs('每 {0} 小时', 'Every {0} h', [minutes ~/ 60]),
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
    return AlertDialog(
      scrollable: true,
      title: Text(
        tr('编辑订阅', 'Edit subscription'),
        style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
      ),
      content: SizedBox(
        width: 340,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _nameCtrl,
              autofocus: true,
              decoration: InputDecoration(labelText: tr('名称', 'Name')),
            ),
            if (editableUrl) ...[
              const SizedBox(height: 10),
              TextField(
                controller: _urlCtrl,
                keyboardType: TextInputType.url,
                maxLines: 3,
                minLines: 1,
                style: TextStyle(fontFamily: RoutaTheme.monoFont, fontSize: 12),
                decoration: InputDecoration(
                  labelText: tr('订阅链接', 'Subscription URL'),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _uaCtrl,
                decoration: InputDecoration(
                  labelText: 'User-Agent',
                  hintText: tr('留空则自动尝试常见客户端', 'Auto-detect when empty'),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _headersCtrl,
                maxLines: 3,
                minLines: 2,
                style: TextStyle(fontFamily: RoutaTheme.monoFont, fontSize: 12),
                decoration: InputDecoration(
                  labelText: tr(
                    '请求头（每行 Key: Value）',
                    'Headers (Key: Value per line)',
                  ),
                  hintText: 'X-Token: ...\nReferer: https://...',
                ),
              ),
            ],
            const SizedBox(height: 10),
            InputDecorator(
              decoration: InputDecoration(
                labelText: tr('订阅自动更新', 'Subscription auto-update'),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<int>(
                  value: _autoUpdateMinutes,
                  isExpanded: true,
                  isDense: true,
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
              const SizedBox(height: 8),
              Text(_error!, style: TextStyle(fontSize: 12, color: p.danger)),
            ],
            const SizedBox(height: 8),
            Text(
              tr(
                '修改链接或抓取设置后会自动重新拉取节点',
                'Changing URL or fetch settings re-fetches nodes automatically',
              ),
              style: TextStyle(fontSize: 11.5, color: p.muted),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(tr('取消', 'Cancel')),
        ),
        FilledButton(onPressed: _submit, child: Text(tr('保存', 'Save'))),
      ],
    );
  }
}
