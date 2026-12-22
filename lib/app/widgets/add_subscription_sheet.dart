import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/parser/subscription_fetcher.dart';
import '../../core/utils/local_dialog.dart';
import '../l10n.dart';
import '../state/app_controller.dart';
import '../theme/routa_theme.dart';
import 'routa_widgets.dart';

Future<void> showAddSubscriptionSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (_) => const _AddSubscriptionSheet(),
  );
}

class _AddSubscriptionSheet extends ConsumerStatefulWidget {
  const _AddSubscriptionSheet();

  @override
  ConsumerState<_AddSubscriptionSheet> createState() => _AddSubscriptionSheetState();
}

class _AddSubscriptionSheetState extends ConsumerState<_AddSubscriptionSheet> {
  int _mode = 0; // 0 url, 1 paste
  final _nameCtrl = TextEditingController();
  final _urlCtrl = TextEditingController();
  final _payloadCtrl = TextEditingController();
  final _uaCtrl = TextEditingController();
  final _headersCtrl = TextEditingController();
  bool _busy = false;
  bool _advanced = false;
  String? _headersError;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _urlCtrl.dispose();
    _payloadCtrl.dispose();
    _uaCtrl.dispose();
    _headersCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final ctrl = ref.read(appControllerProvider.notifier);
    setState(() => _busy = true);
    bool ok = false;
    if (_mode == 0) {
      final isZh = context.isZh;
      final url = _urlCtrl.text.trim();
      if (url.isEmpty) {
        setState(() => _busy = false);
        return;
      }
      final parsed = SubscriptionFetcher.parseHeaders(_headersCtrl.text);
      if (parsed.badLine != null) {
        setState(() {
          _busy = false;
          _headersError = isZh
              ? '请求头第 ${parsed.badLine} 行格式应为 Key: Value'
              : 'Header line ${parsed.badLine} must be Key: Value';
        });
        return;
      }
      setState(() => _headersError = null);
      ok = await ctrl.addSubscriptionFromUrl(
        url,
        customName: _nameCtrl.text,
        userAgent: _uaCtrl.text.trim(),
        headers: parsed.headers,
      );
    } else {
      ok = await ctrl.importPayload(_payloadCtrl.text, customName: _nameCtrl.text);
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) Navigator.of(context).pop();
  }

  Future<void> _pickFile() async {
    final content = await LocalDialog.pickTextFileContent(title: context.t.t('选择文件', 'Select file'));
    if (!mounted || content == null) return;
    _payloadCtrl.text = content;
    if (_mode != 1) setState(() => _mode = 1);
  }

  Future<void> _pasteClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (!mounted) return;
    if (text != null && text.trim().isNotEmpty) {
      _payloadCtrl.text = text;
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isZh = context.isZh;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    final importing = ref.watch(appControllerProvider.select((s) => s.importing));
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, 18 + bottomInset),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(isZh ? '添加订阅' : 'Add subscription', style: context.texts.headlineSmall?.copyWith(fontWeight: FontWeight.w700)),
                ),
                IconButton(
                  tooltip: isZh ? '关闭' : 'Close',
                  onPressed: () => Navigator.of(context).pop(),
                  icon: Icon(Icons.close_rounded, color: p.muted),
                ),
              ],
            ),
            const SizedBox(height: 10),
            _ModeTabs(
              mode: _mode,
              onChanged: (i) => setState(() => _mode = i),
              labels: [isZh ? '订阅链接' : 'URL', isZh ? '粘贴 / 文件' : 'Paste / File'],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _nameCtrl,
              decoration: InputDecoration(
                labelText: isZh ? '名称（可选）' : 'Name (optional)',
              ),
            ),
            const SizedBox(height: 10),
            if (_mode == 0) ...[
              TextField(
                controller: _urlCtrl,
                keyboardType: TextInputType.url,
                autofocus: true,
                onSubmitted: (_) => _submit(),
                decoration: InputDecoration(
                  labelText: 'URL',
                  hintText: 'https://...',
                  prefixIcon: Icon(Icons.link_rounded, size: 18, color: p.muted),
                ),
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () => setState(() => _advanced = !_advanced),
                  icon: Icon(_advanced ? Icons.expand_less_rounded : Icons.tune_rounded, size: 17),
                  label: Text(isZh ? '抓取设置（可选）' : 'Fetch settings (optional)'),
                ),
              ),
              if (_advanced) ...[
                TextField(
                  controller: _uaCtrl,
                  decoration: InputDecoration(
                    labelText: 'User-Agent',
                    hintText: isZh ? '留空则自动尝试常见客户端' : 'Auto-detect when empty',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _headersCtrl,
                  maxLines: 3,
                  minLines: 2,
                  style: TextStyle(fontFamily: RoutaTheme.monoFont, fontSize: 12.5, height: 1.35),
                  decoration: InputDecoration(
                    labelText: isZh ? '请求头（每行 Key: Value）' : 'Headers (Key: Value per line)',
                    hintText: 'X-Token: ...\nReferer: https://...',
                  ),
                ),
                if (_headersError != null) ...[
                  const SizedBox(height: 6),
                  Text(_headersError!, style: TextStyle(fontSize: 12, color: p.danger)),
                ],
              ],
            ] else ...[
              TextField(
                controller: _payloadCtrl,
                maxLines: 6,
                minLines: 5,
                style: TextStyle(fontFamily: RoutaTheme.monoFont, fontSize: 12.5, height: 1.4),
                decoration: const InputDecoration(
                  alignLabelWithHint: true,
                  hintText: 'vless:// / tuic:// / Base64 / Clash / sing-box',
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  RoutaButton(
                    label: isZh ? '粘贴' : 'Paste',
                    icon: Icons.content_paste_rounded,
                    variant: RoutaButtonVariant.tonal,
                    compact: true,
                    onPressed: _pasteClipboard,
                  ),
                  const SizedBox(width: 8),
                  RoutaButton(
                    label: isZh ? '文件' : 'File',
                    icon: Icons.folder_open_rounded,
                    variant: RoutaButtonVariant.tonal,
                    compact: true,
                    onPressed: _pickFile,
                  ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            Text(
              isZh
                  ? '支持 Base64 · sing-box · Clash · Provider · VLESS · TUIC 等'
                  : 'Base64 · sing-box · Clash · Provider · VLESS · TUIC',
              style: TextStyle(fontSize: 11.5, color: p.muted),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                RoutaButton(
                  label: isZh ? '取消' : 'Cancel',
                  variant: RoutaButtonVariant.ghost,
                  onPressed: _busy ? null : () => Navigator.of(context).pop(),
                ),
                const SizedBox(width: 8),
                RoutaButton(
                  label: isZh ? '导入' : 'Import',
                  busy: _busy || importing,
                  onPressed: _busy ? null : _submit,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ModeTabs extends StatelessWidget {
  const _ModeTabs({required this.mode, required this.onChanged, required this.labels});
  final int mode;
  final ValueChanged<int> onChanged;
  final List<String> labels;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<int>(
      segments: [
        for (var i = 0; i < labels.length; i++)
          ButtonSegment<int>(
            value: i,
            label: Text(labels[i], maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
      ],
      selected: {mode},
      showSelectedIcon: false,
      expandedInsets: EdgeInsets.zero,
      onSelectionChanged: (selection) {
        if (selection.isEmpty) return;
        final next = selection.first;
        if (next == mode) return;
        onChanged(next);
      },
      style: const ButtonStyle(
        padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 10, vertical: 8)),
        textStyle: WidgetStatePropertyAll(TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
      ),
    );
  }
}
