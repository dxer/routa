import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/l10n.dart';
import '../theme/routa_theme.dart';
import '../state/app_controller.dart';
import 'routa_widgets.dart';

Future<void> showNetworkCheckDialog(BuildContext context) {
  return showDialog<void>(
    context: context,
    builder: (_) => const _NetworkCheckDialog(),
  );
}

class _NetworkCheckDialog extends ConsumerStatefulWidget {
  const _NetworkCheckDialog();

  @override
  ConsumerState<_NetworkCheckDialog> createState() =>
      _NetworkCheckDialogState();
}

class _NetworkCheckDialogState extends ConsumerState<_NetworkCheckDialog> {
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
    return AlertDialog(
      scrollable: true,
      title: Row(
        children: [
          Icon(Icons.network_check_rounded, size: 20, color: p.accent),
          const SizedBox(width: 8),
          Text(
            tr('网络自检', 'Network check'),
            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
          ),
        ],
      ),
      content: SizedBox(
        width: 400,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (_running)
              Row(
                children: [
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    tr(
                      '正在检测 DNS、连通性与当前节点…',
                      'Checking DNS, connectivity and active node…',
                    ),
                    style: TextStyle(fontSize: 12.5, color: p.textSecondary),
                  ),
                ],
              )
            else if (_error != null)
              Text(_error!, style: TextStyle(fontSize: 12.5, color: p.danger))
            else
              for (final item in _items ?? const <NetworkCheckItem>[])
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        item.ok
                            ? Icons.check_circle_rounded
                            : Icons.error_outline_rounded,
                        size: 18,
                        color: item.ok ? p.success : p.danger,
                      ),
                      const SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.label(isZh),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (item.detail != null &&
                                item.detail!.isNotEmpty) ...[
                              const SizedBox(height: 1),
                              SelectableText(
                                item.detail!,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: p.textSecondary,
                                  fontFamily: RoutaThemeLike.mono,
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
      ),
      actions: [
        TextButton(
          onPressed: _running ? null : _run,
          child: Text(tr('重新检测', 'Run again')),
        ),
        RoutaButton(
          label: tr('关闭', 'Close'),
          variant: RoutaButtonVariant.ghost,
          compact: true,
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    );
  }
}

/// Keeps the monospace font token local to avoid importing the whole theme.
class RoutaThemeLike {
  static const String mono = 'monospace';
}
