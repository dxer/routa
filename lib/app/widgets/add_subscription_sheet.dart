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
  return showEditorPage<void>(
    context,
    (_) => const _AddSubscriptionSheet(),
    maxWidth: 620,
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
      final url = _urlCtrl.text.trim();
      if (url.isEmpty) {
        setState(() {
          _busy = false;
          _headersError = context.l10n.cannot_be_empty_fedf41;
        });
        return;
      }
      final parsed = SubscriptionFetcher.parseHeaders(_headersCtrl.text);
      if (parsed.badLine != null) {
        setState(() {
          _busy = false;
          _advanced = true;
          _headersError = context.l10n.header_line_arg0_must_be_key_value_573757(l10nArg(parsed.badLine));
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
    final content = await LocalDialog.pickTextFileContent(title: context.l10n.select_file_6c9680);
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
    final importing = ref.watch(appControllerProvider.select((s) => s.importing));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 8, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  context.l10n.add_subscription_6c35d6,
                  style: context.texts.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              IconButton(
                tooltip: context.l10n.close_3d24bb,
                onPressed: () => Navigator.of(context).pop(),
                icon: Icon(Icons.close_rounded, color: p.muted),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(20, 2, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _ModeTabs(
              mode: _mode,
              onChanged: (i) => setState(() => _mode = i),
              labels: [context.l10n.url_a78d26, context.l10n.paste_file_9f4016],
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _nameCtrl,
              decoration: InputDecoration(
                labelText: context.l10n.name_optional_34306c,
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
                  label: Text(context.l10n.fetch_settings_optional_a3c5f7),
                ),
              ),
              if (_advanced) ...[
                TextField(
                  controller: _uaCtrl,
                  decoration: InputDecoration(
                    labelText: 'User-Agent',
                    hintText: context.l10n.auto_detect_when_empty_58fbb7,
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _headersCtrl,
                  maxLines: 3,
                  minLines: 2,
                  style: TextStyle(fontFamily: RoutaTheme.monoFont, fontSize: 12.5, height: 1.35),
                  decoration: InputDecoration(
                    labelText: context.l10n.headers_key_value_per_line_c1ee20,
                    hintText: 'X-Token: ...\nReferer: https://...',
                  ),
                ),
                if (_headersError != null && !_advanced) ...[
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
                    label: context.l10n.paste_3ac5c3,
                    icon: Icons.content_paste_rounded,
                    variant: RoutaButtonVariant.tonal,
                    compact: true,
                    onPressed: _pasteClipboard,
                  ),
                  const SizedBox(width: 8),
                  RoutaButton(
                    label: context.l10n.file_858dbb,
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
              context.l10n.base64_sing_box_clash_provider_vless_0e3edf,
              style: TextStyle(fontSize: 11.5, color: p.muted),
            ),
              ],
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
          decoration: BoxDecoration(
            color: p.surface,
            border: Border(top: BorderSide(color: p.border)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              RoutaButton(
                label: context.l10n.cancel_029402,
                variant: RoutaButtonVariant.ghost,
                onPressed: _busy ? null : () => Navigator.of(context).pop(),
              ),
              const SizedBox(width: 8),
              RoutaButton(
                label: context.l10n.import_2b96bb,
                busy: _busy || importing,
                onPressed: _busy ? null : _submit,
              ),
            ],
          ),
        ),
      ],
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
