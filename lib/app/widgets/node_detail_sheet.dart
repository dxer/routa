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
        SnackBar(content: Text(context.l10n.copied_arg0_f87cbb(l10nArg(label)))),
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
                          style: context.texts.titleLarge?.copyWith(fontWeight: FontWeight.w600),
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
                  if (tested) ...[
                    const SizedBox(width: 8),
                    LatencyPill(latency: latency),
                  ],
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
                    _InfoRow(label: context.l10n.protocol_b0da83, value: node.type),
                    _InfoRow(label: context.l10n.transport_abb6f3, value: transportLabel),
                    _InfoRow(label: 'TLS', value: tlsLabel),
                    _InfoRow(label: 'SNI', value: sni),
                    _InfoRow(label: context.l10n.server_08d0e9, value: node.server),
                    _InfoRow(label: context.l10n.port_9c2863, value: '${node.port}'),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                context.l10n.outbound_json_cc9eaa,
                style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: p.muted),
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
                      label: context.l10n.set_as_exit_035582,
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
                    label: context.l10n.ping_23b7f3,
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
                      label: context.l10n.edit_node_6b35b5,
                      icon: Icons.edit_outlined,
                      variant: RoutaButtonVariant.outline,
                      compact: true,
                      onPressed: () {
                        Navigator.of(context).pop();
                        onEdit!();
                      },
                    ),
                  RoutaButton(
                    label: context.l10n.qr_code_d1dfac,
                    icon: Icons.qr_code_2_rounded,
                    variant: RoutaButtonVariant.outline,
                    compact: true,
                    onPressed: () => _showQrDialog(context, isZh),
                  ),
                  if (node.rawLink != null && node.rawLink!.isNotEmpty)
                    RoutaButton(
                      label: context.l10n.copy_link_efe73a,
                      icon: Icons.link_rounded,
                      variant: RoutaButtonVariant.outline,
                      compact: true,
                      onPressed: () => copy(node.rawLink!, context.l10n.link_f7c5c2),
                    ),
                  RoutaButton(
                    label: context.l10n.copy_name_3c5cba,
                    icon: Icons.copy_rounded,
                    variant: RoutaButtonVariant.outline,
                    compact: true,
                    onPressed: () => copy(node.name, context.l10n.name_2ca1a7),
                  ),
                  RoutaButton(
                    label: context.l10n.copy_server_cdd0d9,
                    icon: Icons.dns_outlined,
                    variant: RoutaButtonVariant.outline,
                    compact: true,
                    onPressed: () => copy('${node.server}:${node.port}', context.l10n.server_8021ae),
                  ),
                  if (isManual)
                    RoutaButton(
                      label: context.l10n.delete_node_d10ecd,
                      icon: Icons.delete_outline_rounded,
                      variant: RoutaButtonVariant.danger,
                      compact: true,
                      onPressed: () async {
                        final ok = await showConfirmDialog(
                          context,
                          title: context.l10n.delete_arg0_b17ee5(l10nArg(node.name)),
                          message: context.l10n.rules_scenes_and_groups_referencing_7cf482,
                          confirmLabel: context.l10n.delete_7a8c3e,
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
          title: Text(context.l10n.share_node_9006dd, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  // QR needs an opaque white quiet zone for reliable scanning.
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
                context.l10n.scan_from_routa_home_to_import_d9dc69,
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
              child: Text(context.l10n.copy_51c518),
            ),
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(),
              child: Text(context.l10n.close_3d24bb),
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
