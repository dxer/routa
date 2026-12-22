import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../core/models/proxy_node.dart';
import '../../core/models/routing.dart';
import '../../core/models/subscription.dart';
import '../l10n.dart';
import '../state/app_controller.dart';
import '../theme/routa_theme.dart';
import 'dialogs.dart';
import 'routa_widgets.dart';

/// Long-press detail drawer for a single node: protocol/TLS parameters,
/// outbound JSON preview, latency test, copy link and set-as-exit actions.
Future<void> showNodeDetailSheet(BuildContext context, ProxyNode node, {VoidCallback? onEdit}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (_) => _NodeDetailSheet(node: node, onEdit: onEdit),
  );
}

class _NodeDetailSheet extends ConsumerWidget {
  const _NodeDetailSheet({required this.node, this.onEdit});

  final ProxyNode node;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(appControllerProvider);
    final controller = ref.read(appControllerProvider.notifier);
    final p = context.palette;
    final isZh = context.isZh;
    final latency = state.latencies[node.tag];
    final tested = state.latencies.containsKey(node.tag);
    final outbound = node.outbound;
    final tls = outbound['tls'];
    final transport = outbound['transport'];
    final tlsLabel = tls is Map
        ? ((tls['reality'] is Map && (tls['reality'] as Map)['enabled'] == true)
            ? 'REALITY'
            : (tls['enabled'] == true ? 'TLS' : '—'))
        : '—';
    final transportLabel = transport is Map ? (transport['type']?.toString() ?? '—') : '—';
    final sni = tls is Map ? (tls['server_name']?.toString() ?? node.server) : node.server;
    final json = _pretty(outbound);
    final isManual = state.subscriptions.any(
      (s) => s.kind == SubscriptionKind.manual && s.nodes.any((n) => n.tag == node.tag),
    );

    void copy(String text, String label) {
      Clipboard.setData(ClipboardData(text: text));
      hapticSelect();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(isZh ? '已复制$label' : 'Copied $label')),
      );
    }

    return SafeArea(
      top: false,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.84),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  RegionBadge(code: node.region.code, size: 42),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          node.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: context.texts.titleLarge?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          node.endpoint,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 12,
                            color: p.muted,
                            fontFamily: RoutaTheme.monoFont,
                            fontFeatures: RoutaTheme.tabular,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  LatencyPill(latency: latency, untested: !tested),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  RoutaPill(label: node.displayBadge(), color: p.accent, mono: true, fontSize: 10.5),
                  for (final tag in node.displayTags()) RoutaPill(label: tag, color: p.textSecondary, mono: true, fontSize: 10),
                ],
              ),
              const SizedBox(height: 14),
              RoutaCard(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                borderRadius: BorderRadius.circular(RoutaTheme.radiusMd),
                child: Column(
                  children: [
                    _InfoRow(label: isZh ? '协议' : 'Protocol', value: node.type),
                    _InfoRow(label: isZh ? '传输' : 'Transport', value: transportLabel),
                    _InfoRow(label: 'TLS', value: tlsLabel),
                    _InfoRow(label: 'SNI', value: sni),
                    _InfoRow(label: isZh ? '服务器' : 'Server', value: node.server),
                    _InfoRow(label: isZh ? '端口' : 'Port', value: '${node.port}'),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                isZh ? 'Outbound JSON' : 'Outbound JSON',
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: p.muted),
              ),
              const SizedBox(height: 6),
              Container(
                constraints: const BoxConstraints(maxHeight: 170),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: p.surfaceAlt,
                  borderRadius: BorderRadius.circular(RoutaTheme.radiusMd),
                  border: Border.all(color: p.border),
                ),
                child: SingleChildScrollView(
                  child: SelectableText(
                    json,
                    style: TextStyle(
                      fontFamily: RoutaTheme.monoFont,
                      fontSize: 11,
                      height: 1.45,
                      color: p.textSecondary,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: RoutaButton(
                      label: isZh ? '设为当前出口' : 'Set as exit',
                      icon: Icons.check_circle_outline_rounded,
                      expand: true,
                      onPressed: () {
                        hapticSelect();
                        controller.selectTarget(node.tag);
                        Navigator.of(context).pop();
                      },
                    ),
                  ),
                  const SizedBox(width: 8),
                  RoutaButton(
                    label: isZh ? '测速' : 'Ping',
                    icon: Icons.bolt_rounded,
                    variant: RoutaButtonVariant.tonal,
                    onPressed: () {
                      hapticSelect();
                      controller.testNodeDelay(node.tag);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (onEdit != null)
                    RoutaButton(
                      label: isZh ? '编辑节点' : 'Edit node',
                      icon: Icons.edit_outlined,
                      variant: RoutaButtonVariant.outline,
                      compact: true,
                      onPressed: () {
                        Navigator.of(context).pop();
                        onEdit!();
                      },
                    ),
                  RoutaButton(
                    label: isZh ? '二维码分享' : 'QR code',
                    icon: Icons.qr_code_2_rounded,
                    variant: RoutaButtonVariant.outline,
                    compact: true,
                    onPressed: () => _showQrDialog(context, isZh),
                  ),
                  if (node.rawLink != null && node.rawLink!.isNotEmpty)
                    RoutaButton(
                      label: isZh ? '复制分享链接' : 'Copy link',
                      icon: Icons.link_rounded,
                      variant: RoutaButtonVariant.outline,
                      compact: true,
                      onPressed: () => copy(node.rawLink!, isZh ? '分享链接' : 'link'),
                    ),
                  RoutaButton(
                    label: isZh ? '复制节点名称' : 'Copy name',
                    icon: Icons.copy_rounded,
                    variant: RoutaButtonVariant.outline,
                    compact: true,
                    onPressed: () => copy(node.name, isZh ? '节点名称' : 'name'),
                  ),
                  RoutaButton(
                    label: isZh ? '复制服务器' : 'Copy server',
                    icon: Icons.dns_outlined,
                    variant: RoutaButtonVariant.outline,
                    compact: true,
                    onPressed: () => copy('${node.server}:${node.port}', isZh ? '服务器地址' : 'server'),
                  ),
                  if (isManual)
                    RoutaButton(
                      label: isZh ? '删除节点' : 'Delete node',
                      icon: Icons.delete_outline_rounded,
                      variant: RoutaButtonVariant.danger,
                      compact: true,
                      onPressed: () async {
                        final ok = await showConfirmDialog(
                          context,
                          title: isZh ? '删除「${node.name}」？' : 'Delete "${node.name}"?',
                          message: isZh ? '引用了该节点的规则、场景与节点组会自动回退。' : 'Rules, scenes and groups referencing this node will fall back.',
                          confirmLabel: isZh ? '删除' : 'Delete',
                          danger: true,
                        );
                        if (ok && context.mounted) {
                          controller.removeNode(node.tag);
                          Navigator.of(context).pop();
                        }
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showQrDialog(BuildContext context, bool isZh) {
    final data = (node.rawLink != null && node.rawLink!.isNotEmpty) ? node.rawLink! : prettyJson(node.outbound);
    showDialog<void>(
      context: context,
      builder: (ctx) {
        final p = ctx.palette;
        return AlertDialog(
          title: Text(isZh ? '扫码分享节点' : 'Share node', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(RoutaTheme.radiusMd),
                ),
                child: QrImageView(
                  data: data,
                  size: 220,
                  backgroundColor: Colors.white,
                ),
              ),
              const SizedBox(height: 10),
              Text(
                node.name,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: p.text),
              ),
              const SizedBox(height: 4),
              Text(
                isZh ? '在 Routa 首页点「扫码」即可导入' : 'Scan from Routa Home to import',
                style: TextStyle(fontSize: 11.5, color: p.muted),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: data));
                if (ctx.mounted) Navigator.of(ctx).pop();
              },
              child: Text(isZh ? '复制内容' : 'Copy'),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(isZh ? '关闭' : 'Close'),
            ),
          ],
        );
      },
    );
  }

  static String _pretty(Map<String, dynamic> map) {
    final buf = StringBuffer();
    _write(buf, map, 0);
    return buf.toString();
  }

  static void _write(StringBuffer buf, Object? value, int depth) {
    final pad = '  ' * depth;
    if (value is Map) {
      buf.writeln('{');
      final entries = value.entries.toList();
      for (var i = 0; i < entries.length; i++) {
        buf.write('$pad  "${entries[i].key}": ');
        final v = entries[i].value;
        if (v is Map || v is List) {
          _write(buf, v, depth + 1);
        } else {
          buf.writeln('${_scalar(v)}${i == entries.length - 1 ? '' : ','}');
        }
      }
      buf.write('$pad}');
    } else if (value is List) {
      buf.writeln('[');
      for (var i = 0; i < value.length; i++) {
        buf.write('$pad  ');
        final v = value[i];
        if (v is Map || v is List) {
          _write(buf, v, depth + 1);
        } else {
          buf.writeln('${_scalar(v)}${i == value.length - 1 ? '' : ','}');
        }
      }
      buf.write('$pad]');
    } else {
      buf.write(_scalar(value));
    }
  }

  static String _scalar(Object? v) {
    if (v == null) return 'null';
    if (v is String) return '"${v.replaceAll('"', '\\"')}"';
    return v.toString();
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 9),
      child: Row(
        children: [
          SizedBox(
            width: 74,
            child: Text(label, style: TextStyle(fontSize: 12.5, color: p.muted)),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: p.text,
                fontFamily: RoutaTheme.monoFont,
                fontFeatures: RoutaTheme.tabular,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
