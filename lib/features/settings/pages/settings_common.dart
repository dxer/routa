import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/l10n.dart';
import '../../../app/state/app_controller.dart';
import '../../../app/theme/routa_theme.dart';
import '../../../app/widgets/routa_widgets.dart';
import '../../../core/models/app_settings.dart';

void updateSettings(WidgetRef ref, AppSettings next) {
  ref.read(appControllerProvider.notifier).updateSettings(next);
}

void showSettingsSnack(BuildContext context, String message) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(SnackBar(content: Text(message)));
}

class SettingsSegmented<T> extends StatelessWidget {
  const SettingsSegmented({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.expand = false,
  });

  final T value;
  final List<(T, String)> options;
  final ValueChanged<T> onChanged;
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final track = Container(
      height: 40,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        children: [
          for (final option in options)
            if (expand)
              Expanded(
                child: _SegmentedOption<T>(
                  label: option.$2,
                  selected: option.$1 == value,
                  onTap: () {
                    if (option.$1 == value) return;
                    hapticSelect();
                    onChanged(option.$1);
                  },
                ),
              )
            else
              _SegmentedOption<T>(
                label: option.$2,
                selected: option.$1 == value,
                compact: true,
                onTap: () {
                  if (option.$1 == value) return;
                  hapticSelect();
                  onChanged(option.$1);
                },
              ),
        ],
      ),
    );
    return track;
  }
}

class _SegmentedOption<T> extends StatelessWidget {
  const _SegmentedOption({
    required this.label,
    required this.selected,
    required this.onTap,
    this.compact = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(999),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          alignment: Alignment.center,
          padding: EdgeInsets.symmetric(horizontal: compact ? 14 : 6),
          decoration: BoxDecoration(
            color: selected
                ? (p.isDark ? p.surfaceRaised : p.surface)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
            boxShadow: selected && !p.isDark
                ? [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.06),
                      blurRadius: 6,
                      offset: const Offset(0, 1),
                    ),
                  ]
                : null,
          ),
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
              color: selected ? p.text : p.textSecondary,
            ),
          ),
        ),
      ),
    );
  }
}

class MonoValue extends StatelessWidget {
  const MonoValue(this.value, {super.key});
  final String value;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: TextStyle(
            fontFamily: RoutaTheme.monoFont,
            fontFeatures: RoutaTheme.tabular,
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: p.textSecondary,
          ),
        ),
        const SizedBox(width: 2),
        Icon(Icons.chevron_right_rounded, size: 18, color: p.textSecondary),
      ],
    );
  }
}

/// Full-page single-field editor. Keeps text entry out of cramped dialogs and
/// supports inline validation with a sticky save button.
Future<String?> showSettingsTextPage({
  required BuildContext context,
  required String title,
  required String label,
  required String initial,
  String? hint,
  String? helper,
  String? Function(String value)? validate,
  int maxLines = 1,
  TextInputType? keyboardType,
  bool obscureText = false,
}) {
  return Navigator.of(context).push<String>(
    MaterialPageRoute(
      builder: (_) => _SettingsTextPage(
        title: title,
        label: label,
        initial: initial,
        hint: hint,
        helper: helper,
        validate: validate,
        maxLines: maxLines,
        keyboardType: keyboardType,
        obscureText: obscureText,
      ),
    ),
  );
}

class _SettingsTextPage extends StatefulWidget {
  const _SettingsTextPage({
    required this.title,
    required this.label,
    required this.initial,
    this.hint,
    this.helper,
    this.validate,
    this.maxLines = 1,
    this.keyboardType,
    this.obscureText = false,
  });

  final String title;
  final String label;
  final String initial;
  final String? hint;
  final String? helper;
  final String? Function(String value)? validate;
  final int maxLines;
  final TextInputType? keyboardType;
  final bool obscureText;

  @override
  State<_SettingsTextPage> createState() => _SettingsTextPageState();
}

class _SettingsTextPageState extends State<_SettingsTextPage> {
  late final TextEditingController _ctrl;
  String? _error;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initial);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _save() {
    final value = _ctrl.text.trim();
    final error = widget.validate?.call(value);
    if (error != null && error.isNotEmpty) {
      setState(() => _error = error);
      return;
    }
    Navigator.of(context).pop(value);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return RoutaSubpageScaffold(
      title: widget.title,
      bottom: RoutaButton(
        label: context.l10n.save_78ee9d,
        icon: Icons.check_rounded,
        expand: true,
        onPressed: _save,
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        children: [
          TextField(
            controller: _ctrl,
            autofocus: true,
            keyboardType: widget.keyboardType,
            obscureText: widget.obscureText,
            maxLines: widget.maxLines,
            textInputAction: widget.maxLines == 1
                ? TextInputAction.done
                : TextInputAction.newline,
            onSubmitted: widget.maxLines == 1 ? (_) => _save() : null,
            decoration: InputDecoration(
              labelText: widget.label,
              hintText: widget.hint,
              helperText: widget.helper,
              helperMaxLines: 3,
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.error_outline_rounded, size: 16, color: p.danger),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      _error!,
                      style: TextStyle(fontSize: 12.5, color: p.danger),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

Future<void> editNumberSetting({
  required BuildContext context,
  required String title,
  required int current,
  required int min,
  required int max,
  required ValueChanged<int> onSaved,
  int? mustDifferFrom,
}) async {
  final value = await showSettingsTextPage(
    context: context,
    title: title,
    label: context.l10n.port_arg0_arg1_0e2691(l10nArg(min), l10nArg(max)),
    initial: '$current',
    keyboardType: TextInputType.number,
    validate: (v) {
      final parsed = int.tryParse(v);
      if (parsed == null || parsed < min || parsed > max) {
        return context.l10n.range_arg0_arg1_d221b6(l10nArg(min), l10nArg(max));
      }
      if (mustDifferFrom != null && parsed == mustDifferFrom) {
        return context.l10n.ports_must_be_different_a41763;
      }
      return null;
    },
  );
  if (value == null) return;
  final parsed = int.tryParse(value.trim());
  if (parsed == null) return;
  onSaved(parsed);
}

/// Small helper for masked secrets such as Tailscale auth keys.
String maskSecret(String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) return '';
  if (trimmed.length <= 4) return '••••';
  return '••••••${trimmed.substring(trimmed.length - 4)}';
}

/// Validates an http(s) URL field.
String? validateHttpUrl(String value, {bool allowEmpty = false}) {
  final v = value.trim();
  if (v.isEmpty) {
    return allowEmpty
        ? null
        : L10n.current.enter_a_valid_http_s_url_38cf78;
  }
  final uri = Uri.tryParse(v);
  final ok =
      uri != null &&
      (uri.scheme == 'http' || uri.scheme == 'https') &&
      uri.host.isNotEmpty;
  return ok ? null : L10n.current.enter_a_valid_http_s_url_38cf78;
}
