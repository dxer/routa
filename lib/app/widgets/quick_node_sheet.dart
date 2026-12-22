import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/compiler/singbox_config_compiler.dart';
import '../../core/engine/engine_service.dart';
import '../../core/models/proxy_node.dart';
import '../../core/models/routing.dart';
import '../l10n.dart';
import '../state/app_controller.dart';
import '../theme/routa_theme.dart';
import 'routa_widgets.dart';

/// Opens a fast, single-hand node switcher from the dashboard node strip.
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
    final controller = ref.read(appControllerProvider.notifier);
    final p = context.palette;
    final isZh = context.isZh;
    final connected = state.engineStatus == EngineStatus.connected;
    final nodes = state.enabledNodes;
    final currentProxy = connected
        ? (state.groupSelections[SingboxConfigCompiler.proxyTag] ?? state.settings.selectedNodeTag)
        : state.settings.selectedNodeTag;
    final selectedTag = currentProxy ?? SingboxConfigCompiler.autoTag;
    final q = _query.trim().toLowerCase();

    final sorted = List<ProxyNode>.of(nodes)
      ..sort((a, b) {
        final la = state.latencies[a.tag];
        final lb = state.latencies[b.tag];
        if (la != null && lb != null) return la.compareTo(lb);
        if (la != null) return -1;
        if (lb != null) return 1;
        return 0;
      });
    final filtered = q.isEmpty
        ? sorted
        : sorted.where((n) => n.name.toLowerCase().contains(q) || n.server.toLowerCase().contains(q) || n.displayBadge().toLowerCase().contains(q)).toList();
    // Keep the default view short; searching exposes every node in the pool.
    final topNodes = q.isEmpty ? filtered.take(12).toList() : filtered.take(120).toList();
    final matchingGroups = q.isEmpty
        ? state.customGroups
        : state.customGroups.where((g) => g.name.toLowerCase().contains(q)).toList();
    final showAuto = q.isEmpty || (isZh ? '自动优选' : 'Auto select').toLowerCase().contains(q);

    void pick(String tag) {
      hapticSelect();
      controller.selectTarget(tag);
      Navigator.of(context).pop();
    }

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.72),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 10, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      isZh ? '切换节点' : 'Switch node',
                      style: context.texts.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Tooltip(
                    message: connected
                        ? (isZh ? '测试全部节点延迟' : 'Test all node latencies')
                        : (isZh ? '连接后可测速' : 'Connect to test latency'),
                    child: RoutaButton(
                      label: isZh ? '测延迟' : 'Test',
                      icon: Icons.bolt_rounded,
                      variant: RoutaButtonVariant.tonal,
                      compact: true,
                      busy: state.testingDelays,
                      onPressed: nodes.isEmpty || state.testingDelays
                          ? null
                          : () {
                              hapticSelect();
                              controller.testGroupDelay(SingboxConfigCompiler.autoTag);
                            },
                    ),
                  ),
                  const SizedBox(width: 4),
                  IconButton(
                    tooltip: isZh ? '关闭' : 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: Icon(Icons.close_rounded, size: 20, color: p.muted),
                  ),
                ],
              ),
            ),
            if (nodes.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 0, 14, 8),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => setState(() => _query = v),
                  decoration: InputDecoration(
                    hintText: isZh ? '搜索节点名称 / 服务器 / 协议' : 'Search node / server / protocol',
                    prefixIcon: Icon(Icons.search_rounded, size: 18, color: p.muted),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            icon: Icon(Icons.close_rounded, size: 16, color: p.muted),
                            onPressed: () {
                              _searchCtrl.clear();
                              setState(() => _query = '');
                            },
                          ),
                  ),
                ),
              ),
            if (nodes.isEmpty)
              EmptyState(
                icon: Icons.hub_outlined,
                title: isZh ? '暂无可切换节点' : 'No nodes yet',
                description: isZh ? '导入订阅后即可快速切换线路' : 'Import a subscription to switch lines',
                compact: true,
              )
            else
              Flexible(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
                  children: [
                    if (showAuto)
                      _QuickOption(
                        icon: Icons.auto_awesome_rounded,
                        title: isZh ? '自动优选' : 'Auto select',
                        subtitle: isZh
                            ? '${nodes.length} 节点 · 自动选择最低延迟'
                            : '${nodes.length} nodes · lowest latency',
                        selected: selectedTag == SingboxConfigCompiler.autoTag,
                        onTap: () => pick(SingboxConfigCompiler.autoTag),
                      ),
                    if (matchingGroups.isNotEmpty) ...[
                      if (showAuto) const SizedBox(height: 12),
                      _SheetSectionLabel(label: isZh ? '节点组' : 'Groups'),
                      for (final group in matchingGroups)
                        _QuickOption(
                          icon: Icons.workspaces_rounded,
                          title: group.name,
                          subtitle: isZh
                              ? '${group.resolveMembers(nodes).length} 节点 · ${group.kind == NodeGroupKind.urltest ? '自动优选' : '手动选择'}'
                              : '${group.resolveMembers(nodes).length} nodes · ${group.kind == NodeGroupKind.urltest ? 'URLTest' : 'Selector'}',
                          selected: selectedTag == SingboxConfigCompiler.customGroupTag(group.id),
                          onTap: () => pick(SingboxConfigCompiler.customGroupTag(group.id)),
                        ),
                    ],
                    if (topNodes.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _SheetSectionLabel(
                        label: q.isEmpty
                            ? (isZh ? '节点（延迟最低前 12 个，可搜索全部）' : 'Nodes (top 12 by latency, search for all)')
                            : (isZh ? '节点（匹配 ${filtered.length} 个）' : 'Nodes (${filtered.length} matches)'),
                      ),
                      for (final node in topNodes)
                        _QuickNodeRow(
                          node: node,
                          latency: state.latencies[node.tag],
                          tested: state.latencies.containsKey(node.tag),
                          selected: selectedTag == node.tag,
                          onTap: () => pick(node.tag),
                        ),
                    ],
                    if (topNodes.isEmpty && matchingGroups.isEmpty && !showAuto)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Text(
                          isZh ? '没有匹配的节点或节点组' : 'No matching node or group',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12.5, color: p.muted),
                        ),
                      ),
                  ],
                ),
              ),
            if (widget.onManageAll != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
                child: RoutaButton(
                  label: isZh ? '管理全部节点与订阅' : 'Manage all nodes & subscriptions',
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
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.muted, letterSpacing: 0.2),
      ),
    );
  }
}

class _QuickOption extends StatelessWidget {
  const _QuickOption({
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
                  child: Icon(icon, size: 17, color: selected ? p.accentContrast : p.textSecondary),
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
                        style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600, color: selected ? p.accent : p.text),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 11.5, color: p.muted, fontFeatures: RoutaTheme.tabular),
                      ),
                    ],
                  ),
                ),
                if (selected) ...[
                  const SizedBox(width: 6),
                  Icon(Icons.check_circle_rounded, size: 18, color: p.accent),
                ],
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
                            fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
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
                            color: selected ? p.accent.withValues(alpha: 0.9) : p.muted,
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
                      fontWeight: FontWeight.w700,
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
