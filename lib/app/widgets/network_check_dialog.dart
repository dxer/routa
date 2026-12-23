import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n.dart';
import '../state/app_controller.dart';
import '../theme/routa_theme.dart';
import 'routa_widgets.dart';

/// Opens network self-check as a full secondary page.
Future<void> showNetworkCheckPage(BuildContext context) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute(builder: (_) => const _NetworkCheckPage()),
  );
}

/// Backwards-compatible alias; now opens a full page instead of a dialog.
Future<void> showNetworkCheckDialog(BuildContext context) =>
    showNetworkCheckPage(context);

class _NetworkCheckPage extends ConsumerStatefulWidget {
  const _NetworkCheckPage();

  @override
  ConsumerState<_NetworkCheckPage> createState() => _NetworkCheckPageState();
}

class _NetworkCheckPageState extends ConsumerState<_NetworkCheckPage> {
  List<NetworkCheckItem>? _items;
  bool _running = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    setState(() {
      _running = true;
      _error = null;
    });
    try {
      final items = await ref
          .read(appControllerProvider.notifier)
          .runNetworkCheck();
      if (!mounted) return;
      setState(() {
        _items = items;
        _running = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _running = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isZh = context.isZh;
    return RoutaSubpageScaffold(
      title: tr('网络自检', 'Network check'),
      bottom: RoutaButton(
        label: tr('重新检测', 'Run again'),
        icon: Icons.refresh_rounded,
        expand: true,
        busy: _running,
        onPressed: _running ? null : _run,
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          if (_running) ...[
            const SizedBox(height: 40),
            Center(
              child: Column(
                children: [
                  const SizedBox(
                    width: 32,
                    height: 32,
                    child: CircularProgressIndicator(strokeWidth: 3),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    tr(
                      '正在检测内核、DNS、连通性与当前节点…',
                      'Checking core, DNS, connectivity and active node…',
                    ),
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 14, color: p.textSecondary),
                  ),
                ],
              ),
            ),
          ] else if (_error != null)
            RoutaCard(
              color: Color.alphaBlend(
                p.danger.withValues(alpha: 0.10),
                p.surface,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.error_outline_rounded, color: p.danger, size: 22),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      _error!,
                      style: TextStyle(fontSize: 13.5, color: p.danger),
                    ),
                  ),
                ],
              ),
            )
          else
            SettingsGroup(
              children: [
                for (final item in _items ?? const <NetworkCheckItem>[])
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: 32,
                          height: 32,
                          decoration: BoxDecoration(
                            color: (item.ok ? p.success : p.danger).withValues(
                              alpha: p.isDark ? 0.20 : 0.12,
                            ),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            item.ok
                                ? Icons.check_rounded
                                : Icons.error_outline_rounded,
                            size: 18,
                            color: item.ok ? p.success : p.danger,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.label(isZh),
                                style: TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w500,
                                  color: p.text,
                                ),
                              ),
                              if (item.detail != null &&
                                  item.detail!.isNotEmpty) ...[
                                const SizedBox(height: 3),
                                SelectableText(
                                  item.detail!,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: p.textSecondary,
                                    fontFamily: RoutaTheme.monoFont,
                                    height: 1.4,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
