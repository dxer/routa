import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n.dart';
import '../theme/routa_theme.dart';

/// Opens a full-screen editor dialog page. Replaces cramped bottom-sheet
/// editors while keeping existing form widgets intact.
Future<T?> showEditorPage<T>(
  BuildContext context,
  WidgetBuilder builder, {
  double maxWidth = 620,
}) {
  return Navigator.of(context).push<T>(
    MaterialPageRoute(
      fullscreenDialog: true,
      builder: (ctx) {
        final p = ctx.palette;
        return Scaffold(
          backgroundColor: p.bg,
          resizeToAvoidBottomInset: true,
          body: SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: maxWidth),
                child: MediaQuery.removeViewInsets(
                  context: ctx,
                  removeBottom: true,
                  child: builder(ctx),
                ),
              ),
            ),
          ),
        );
      },
    ),
  );
}

class RoutaCard extends StatelessWidget {
  const RoutaCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.color,
    this.gradient,
    this.onTap,
    this.borderRadius,
    this.border,
    this.clipBehavior = Clip.none,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color? color;
  final Gradient? gradient;
  final VoidCallback? onTap;
  final BorderRadius? borderRadius;
  final Border? border;
  final Clip clipBehavior;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final radius = borderRadius ?? BorderRadius.circular(RoutaTheme.radiusLg);
    if (gradient != null) {
      if (onTap == null) {
        return Container(
          padding: padding,
          clipBehavior: clipBehavior,
          decoration: BoxDecoration(
            gradient: gradient,
            borderRadius: radius,
            border: border,
          ),
          child: child,
        );
      }
      return Material(
        color: Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: Ink(
          decoration: BoxDecoration(
            gradient: gradient,
            borderRadius: radius,
            border: border,
          ),
          child: InkWell(
            borderRadius: radius,
            onTap: onTap,
            hoverColor: p.accent.withValues(alpha: p.isDark ? 0.06 : 0.03),
            child: Padding(padding: padding, child: child),
          ),
        ),
      );
    }
    final content = Padding(padding: padding, child: child);
    return Card(
      margin: EdgeInsets.zero,
      elevation: 0,
      shadowColor: p.shadow,
      color: color ?? p.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: border?.top ?? BorderSide.none,
      ),
      clipBehavior: onTap != null ? Clip.antiAlias : clipBehavior,
      child: onTap == null
          ? content
          : InkWell(
              borderRadius: radius,
              onTap: onTap,
              hoverColor: p.accent.withValues(alpha: p.isDark ? 0.06 : 0.03),
              child: content,
            ),
    );
  }
}

/// Material 3 page title bar: generous title, quiet icon actions.
class RoutaPageBar extends StatelessWidget {
  const RoutaPageBar({
    super.key,
    required this.title,
    this.actions = const [],
    this.leading,
    this.height = 64,
  });

  final String title;
  final List<Widget> actions;
  final Widget? leading;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Row(
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 12)],
          Expanded(
            child: Text(
              title,
              style: context.texts.headlineMedium?.copyWith(
                fontWeight: FontWeight.w600,
                letterSpacing: -0.2,
                fontSize: 26,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (actions.isNotEmpty) ...[
            const SizedBox(width: 8),
            Row(mainAxisSize: MainAxisSize.min, children: actions),
          ],
        ],
      ),
    );
  }
}

/// Full-width secondary page shell used by settings details and editors.
/// Keeps the back affordance, generous Material 3 title and a sane max width
/// on tablets and Windows.
class RoutaSubpageScaffold extends StatelessWidget {
  const RoutaSubpageScaffold({
    super.key,
    required this.title,
    required this.child,
    this.actions = const [],
    this.bottom,
    this.maxWidth = 760,
    this.resizeToAvoidBottomInset = true,
  });

  final String title;
  final Widget child;
  final List<Widget> actions;
  final Widget? bottom;
  final double maxWidth;
  final bool resizeToAvoidBottomInset;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Scaffold(
      backgroundColor: p.bg,
      resizeToAvoidBottomInset: resizeToAvoidBottomInset,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: SafeArea(
              bottom: bottom == null,
              child: Center(
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxWidth),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(4, 8, 8, 4),
                        child: Row(
                          children: [
                            IconButton(
                              tooltip: MaterialLocalizations.of(context)
                                  .backButtonTooltip,
                              onPressed: () =>
                                  Navigator.of(context).maybePop(),
                              icon: Icon(
                                Icons.arrow_back_rounded,
                                color: p.text,
                              ),
                            ),
                            const SizedBox(width: 4),
                            Expanded(
                              child: Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: context.texts.headlineSmall?.copyWith(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (actions.isNotEmpty) ...[
                              const SizedBox(width: 8),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: actions,
                              ),
                            ],
                          ],
                        ),
                      ),
                      Expanded(child: child),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (bottom != null)
            ColoredBox(
              color: p.surface,
              child: SafeArea(
                top: false,
                child: Center(
                  child: ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxWidth),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
                      child: bottom,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Settings hub row: title + summary value + chevron, opens a detail page.
class SettingNavRow extends StatelessWidget {
  const SettingNavRow({
    super.key,
    required this.title,
    required this.onTap,
    this.subtitle,
    this.icon,
    this.value,
    this.monoValue = false,
    this.valueColor,
    this.iconWidget,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Widget? iconWidget;
  final String? value;
  final bool monoValue;
  final Color? valueColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SettingRow(
      title: title,
      subtitle: subtitle,
      icon: iconWidget == null ? icon : null,
      onTap: onTap,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (iconWidget != null) ...[iconWidget!, const SizedBox(width: 10)],
          if (value != null && value!.isNotEmpty)
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 150),
              child: Text(
                value!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: valueColor ?? p.textSecondary,
                  fontFamily: monoValue ? RoutaTheme.monoFont : null,
                  fontFeatures: monoValue ? RoutaTheme.tabular : null,
                ),
              ),
            ),
          const SizedBox(width: 2),
          Icon(Icons.chevron_right_rounded, size: 20, color: p.textSecondary),
        ],
      ),
    );
  }
}

/// Material 3 single-choice list row used inside secondary settings pages.
class RoutaChoiceRow extends StatelessWidget {
  const RoutaChoiceRow({
    super.key,
    required this.title,
    required this.selected,
    required this.onTap,
    this.subtitle,
    this.icon,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Row(
            children: [
              if (icon != null) ...[
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: selected ? p.accentSoft : p.surfaceAlt,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    icon,
                    size: 19,
                    color: selected ? p.accent : p.textSecondary,
                  ),
                ),
                const SizedBox(width: 14),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w500,
                        color: p.text,
                      ),
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: p.textSecondary,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_unchecked_rounded,
                size: 22,
                color: selected ? p.accent : p.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.padding,
  });
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: padding ?? const EdgeInsets.only(bottom: 10, left: 4, right: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: p.text,
                    letterSpacing: 0.1,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if (subtitle != null && subtitle!.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    style: TextStyle(
                      fontSize: 12.5,
                      color: p.muted,
                      height: 1.35,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ],
      ),
    );
  }
}

class RoutaPill extends StatelessWidget {
  const RoutaPill({
    super.key,
    required this.label,
    this.color,
    this.icon,
    this.mono = false,
    this.filled = false,
    this.fontSize = 11.5,
    this.maxWidth,
  });

  final String label;
  final Color? color;
  final IconData? icon;
  final bool mono;
  final bool filled;
  final double fontSize;
  final double? maxWidth;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final c = color ?? p.muted;
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, size: 14, color: filled ? p.accentContrast : c),
          const SizedBox(width: 4),
        ],
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: fontSize,
              fontWeight: FontWeight.w600,
              height: 1.15,
              color: filled ? p.accentContrast : c,
              fontFamily: mono ? RoutaTheme.monoFont : null,
              fontFeatures: mono ? RoutaTheme.tabular : null,
              letterSpacing: mono ? 0.1 : 0,
            ),
          ),
        ),
      ],
    );
    final box = Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: filled ? c : c.withValues(alpha: p.isDark ? 0.18 : 0.11),
        borderRadius: BorderRadius.circular(999),
      ),
      child: content,
    );
    if (maxWidth == null) return box;
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: maxWidth!),
      child: box,
    );
  }
}

/// Google Material 3 capsule search input decoration. Uses a crisp `surface`
/// pill on the page canvas (`bg`) so light-mode search bars stand out clearly,
/// and `surfaceAlt` when embedded inside a `surface` card or sheet.
InputDecoration routaSearchDecoration(
  BuildContext context, {
  required String hintText,
  IconData icon = Icons.search_rounded,
  Widget? suffixIcon,
  bool onSurface = false,
}) {
  final p = context.palette;
  final fill = onSurface
      ? p.surfaceAlt
      : (p.isDark ? p.surfaceAlt : p.surface);
  const border = OutlineInputBorder(
    borderRadius: BorderRadius.all(Radius.circular(999)),
    borderSide: BorderSide.none,
  );
  return InputDecoration(
    hintText: hintText,
    filled: true,
    fillColor: fill,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
    prefixIcon: Icon(icon, size: 19, color: p.textSecondary),
    suffixIcon: suffixIcon,
    border: border,
    enabledBorder: border,
    focusedBorder: OutlineInputBorder(
      borderRadius: const BorderRadius.all(Radius.circular(999)),
      borderSide: BorderSide(color: p.accent, width: 1.8),
    ),
  );
}

/// Flat, borderless Material 3 tonal segmented pill control (`surfaceAlt`
/// trough + `segmentedSelected` active pill, zero shadow or text jitter).
class RoutaSegmented<T> extends StatelessWidget {
  const RoutaSegmented({
    super.key,
    required this.value,
    required this.options,
    required this.onChanged,
    this.expand = true,
    this.height = 42,
    this.fontSize = 13,
    this.tabular = false,
  });

  final T value;
  final List<(T, String)> options;
  final ValueChanged<T> onChanged;
  final bool expand;
  final double height;
  final double fontSize;
  final bool tabular;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      height: height,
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
                child: _RoutaSegmentedOption(
                  label: option.$2,
                  selected: option.$1 == value,
                  fontSize: fontSize,
                  tabular: tabular,
                  onTap: () {
                    if (option.$1 == value) return;
                    hapticSelect();
                    onChanged(option.$1);
                  },
                ),
              )
            else
              _RoutaSegmentedOption(
                label: option.$2,
                selected: option.$1 == value,
                compact: true,
                fontSize: fontSize,
                tabular: tabular,
                onTap: () {
                  if (option.$1 == value) return;
                  hapticSelect();
                  onChanged(option.$1);
                },
              ),
        ],
      ),
    );
  }
}

class _RoutaSegmentedOption extends StatelessWidget {
  const _RoutaSegmentedOption({
    required this.label,
    required this.selected,
    required this.onTap,
    required this.fontSize,
    required this.tabular,
    this.compact = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final double fontSize;
  final bool tabular;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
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
              color: selected ? p.segmentedSelected : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: fontSize,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                fontFeatures: tabular ? RoutaTheme.tabular : null,
                color: selected ? p.accent : p.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

enum RoutaButtonVariant { primary, tonal, ghost, danger, outline }

/// Material 3 button wrapper that keeps Routa's compact sizing and variants.
class RoutaButton extends StatelessWidget {
  const RoutaButton({
    super.key,
    required this.label,
    this.icon,
    this.onPressed,
    this.variant = RoutaButtonVariant.primary,
    this.busy = false,
    this.expand = false,
    this.compact = false,
  });

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final RoutaButtonVariant variant;
  final bool busy;
  final bool expand;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final disabled = onPressed == null;
    final interactive = !disabled && !busy;
    final fg = switch (variant) {
      RoutaButtonVariant.primary => p.accentContrast,
      RoutaButtonVariant.tonal => p.accent,
      RoutaButtonVariant.ghost => p.textSecondary,
      RoutaButtonVariant.danger => p.danger,
      RoutaButtonVariant.outline => p.text,
    };
    final content = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (busy)
          SizedBox(
            width: compact ? 13 : 14,
            height: compact ? 13 : 14,
            child: CircularProgressIndicator(strokeWidth: 2, color: fg),
          )
        else if (icon != null)
          Icon(icon, size: compact ? 15.5 : 17, color: fg),
        if (busy || icon != null) const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: compact ? 13 : 14.5,
              fontWeight: FontWeight.w600,
              color: fg,
              height: 1.2,
            ),
          ),
        ),
      ],
    );
    final style = ButtonStyle(
      shape: const WidgetStatePropertyAll(StadiumBorder()),
      minimumSize: WidgetStatePropertyAll(Size(0, compact ? 44 : 48)),
      padding: WidgetStatePropertyAll(
        EdgeInsets.symmetric(
          horizontal: compact ? 16 : 24,
          vertical: compact ? 8 : 12,
        ),
      ),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity.standard,
      textStyle: WidgetStatePropertyAll(
        TextStyle(fontSize: compact ? 13 : 14.5, fontWeight: FontWeight.w600),
      ),
    );
    final VoidCallback? press = interactive ? onPressed : null;
    Widget button;
    switch (variant) {
      case RoutaButtonVariant.primary:
        button = FilledButton(onPressed: press, style: style, child: content);
      case RoutaButtonVariant.tonal:
        button = FilledButton(
          onPressed: press,
          style: style.copyWith(
            backgroundColor: WidgetStatePropertyAll(p.accentSoft),
            foregroundColor: WidgetStatePropertyAll(p.accent),
          ),
          child: content,
        );
      case RoutaButtonVariant.ghost:
        button = TextButton(
          onPressed: press,
          style: style.copyWith(
            foregroundColor: WidgetStatePropertyAll(p.textSecondary),
            minimumSize: WidgetStatePropertyAll(Size(0, compact ? 40 : 44)),
          ),
          child: content,
        );
      case RoutaButtonVariant.danger:
        button = FilledButton(
          onPressed: press,
          style: style.copyWith(
            backgroundColor: WidgetStatePropertyAll(
              p.danger.withValues(alpha: 0.12),
            ),
            foregroundColor: WidgetStatePropertyAll(p.danger),
          ),
          child: content,
        );
      case RoutaButtonVariant.outline:
        button = OutlinedButton(
          onPressed: press,
          style: style.copyWith(
            foregroundColor: WidgetStatePropertyAll(p.text),
            side: WidgetStatePropertyAll(BorderSide(color: p.borderStrong)),
          ),
          child: content,
        );
    }
    final result = expand
        ? SizedBox(width: double.infinity, child: button)
        : button;
    return Opacity(opacity: disabled && !busy ? 0.48 : 1, child: result);
  }
}

Color latencyColor(BuildContext context, int? latency) {
  final p = context.palette;
  if (latency == null) return p.muted;
  if (latency < 200) return p.success;
  if (latency <= 400) return p.warning;
  return p.danger;
}

class LatencyProbeButton extends StatefulWidget {
  const LatencyProbeButton({
    super.key,
    required this.tooltip,
    required this.onTest,
    this.size = 40,
  });

  final String tooltip;
  final Future<void> Function()? onTest;
  final double size;

  @override
  State<LatencyProbeButton> createState() => _LatencyProbeButtonState();
}

class _LatencyProbeButtonState extends State<LatencyProbeButton> {
  bool _testing = false;

  Future<void> _run() async {
    if (_testing || widget.onTest == null) return;
    hapticSelect();
    setState(() => _testing = true);
    try {
      await widget.onTest!();
    } finally {
      if (mounted) setState(() => _testing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final enabled = widget.onTest != null && !_testing;
    return Tooltip(
      message: widget.tooltip,
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        enabled: enabled,
        label: widget.tooltip,
        excludeSemantics: true,
        child: InkWell(
          canRequestFocus: false,
          borderRadius: BorderRadius.circular(999),
          onTap: enabled ? _run : null,
          child: SizedBox(
            width: widget.size,
            height: widget.size,
            child: Center(
              child: _testing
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
                      size: 18,
                      color: enabled ? p.accent : p.muted,
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class LatencyPill extends StatelessWidget {
  const LatencyPill({
    super.key,
    required this.latency,
    this.testing = false,
    this.untested = false,
  });
  final int? latency;
  final bool testing;
  final bool untested;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (testing) {
      return SizedBox(
        width: 14,
        height: 14,
        child: CircularProgressIndicator(strokeWidth: 2, color: p.accent),
      );
    }
    if (untested) {
      return const SizedBox.shrink();
    }
    final c = latencyColor(context, latency);
    return Text(
      latency == null ? (context.l10n.timeout_6b9cb8) : '$latency ms',
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: c,
        fontFamily: RoutaTheme.monoFont,
        fontFeatures: RoutaTheme.tabular,
      ),
    );
  }
}

/// Tiny dots showing recent probe outcomes.
class HealthDots extends StatelessWidget {
  const HealthDots({super.key, required this.history, this.dots = 4});
  final List<bool> history;
  final int dots;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: List.generate(dots, (i) {
        final idx = history.length - dots + i;
        final value = idx >= 0 ? history[idx] : null;
        final color = value == null
            ? p.track
            : value
            ? p.success
            : p.danger;
        return Container(
          width: 4.5,
          height: 4.5,
          margin: const EdgeInsets.only(left: 2.5),
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        );
      }),
    );
  }
}

class RegionBadge extends StatelessWidget {
  const RegionBadge({super.key, required this.code, this.size = 34});
  final String code;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final label = code == 'other' ? '··' : code.toUpperCase();
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(RoutaTheme.radiusSm),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: size * 0.34,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.3,
          color: p.textSecondary,
          fontFamily: RoutaTheme.monoFont,
        ),
      ),
    );
  }
}

class RoutaLogo extends StatelessWidget {
  const RoutaLogo({super.key, this.size = 38, this.showWordmark = false});
  final double size;
  final bool showWordmark;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final mark = Container(
      width: size,
      height: size,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(size * 0.24),
        border: p.isDark
            ? null
            : Border.all(color: p.border.withValues(alpha: 0.8), width: 1),
      ),
      child: Image.asset(
        'assets/images/routa_logo.png',
        width: size,
        height: size,
        fit: BoxFit.cover,
        filterQuality: FilterQuality.medium,
      ),
    );
    if (!showWordmark) return mark;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        mark,
        const SizedBox(width: 10),
        Text(
          'Routa',
          style: context.texts.headlineSmall?.copyWith(
            fontWeight: FontWeight.w600,
            letterSpacing: -0.3,
          ),
        ),
      ],
    );
  }
}

class SettingsGroup extends StatelessWidget {
  const SettingsGroup({super.key, required this.children, this.padding});
  final List<Widget> children;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final count = children.length;
    if (count == 0) return const SizedBox.shrink();
    const outer = Radius.circular(RoutaTheme.radiusLg);
    const inner = Radius.circular(4);
    final items = <Widget>[];
    for (var i = 0; i < count; i++) {
      final isFirst = i == 0;
      final isLast = i == count - 1;
      final radius = BorderRadius.vertical(
        top: isFirst ? outer : inner,
        bottom: isLast ? outer : inner,
      );
      if (i > 0) items.add(const SizedBox(height: 2));
      items.add(
        Material(
          color: p.surface,
          borderRadius: radius,
          clipBehavior: Clip.antiAlias,
          child: children[i],
        ),
      );
    }
    if (padding != null) {
      return Padding(
        padding: padding!,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: items,
        ),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: items,
    );
  }
}

class SettingRow extends StatelessWidget {
  const SettingRow({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.trailing,
    this.bottom,
    this.onTap,
    this.monoSubtitle = false,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final Widget? trailing;
  final Widget? bottom;
  final VoidCallback? onTap;
  final bool monoSubtitle;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final row = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                SizedBox(
                  width: 24,
                  height: 24,
                  child: Icon(icon, size: 22, color: p.textSecondary),
                ),
                const SizedBox(width: 16),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: context.texts.bodyLarge?.copyWith(
                        fontWeight: FontWeight.w500,
                        fontSize: 15,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 3),
                        child: Text(
                          subtitle!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: context.texts.bodySmall?.copyWith(
                            color: p.muted,
                            fontFamily: monoSubtitle
                                ? RoutaTheme.monoFont
                                : null,
                            fontSize: monoSubtitle ? 12 : 12.5,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 12), trailing!],
            ],
          ),
          if (bottom != null) ...[const SizedBox(height: 10), bottom!],
        ],
      ),
    );
    if (onTap == null) return row;
    return Material(
      color: Colors.transparent,
      child: InkWell(onTap: onTap, child: row),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.description = '',
    this.action,
    this.compact = false,
  });
  final IconData icon;
  final String title;
  final String description;
  final Widget? action;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: 24,
          vertical: compact ? 20 : 36,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: compact ? 60 : 72,
              height: compact ? 60 : 72,
              decoration: BoxDecoration(
                color: p.accentSoft,
                shape: BoxShape.circle,
              ),
              child: Icon(icon, size: compact ? 26 : 32, color: p.accent),
            ),
            const SizedBox(height: 16),
            Text(
              title,
              style: context.texts.titleMedium?.copyWith(
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
            if (description.isNotEmpty) ...[
              const SizedBox(height: 6),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 340),
                child: Text(
                  description,
                  style: context.texts.bodyMedium?.copyWith(
                    color: p.textSecondary,
                    height: 1.5,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ],
            if (action != null) ...[const SizedBox(height: 18), action!],
          ],
        ),
      ),
    );
  }
}

/// Subtle native haptic used for tab, mode and node selection.
void hapticSelect() {
  HapticFeedback.selectionClick();
}

/// Slightly stronger haptic used for connect / disconnect actions.
void hapticImpact() {
  HapticFeedback.lightImpact();
}

String formatBytes(int bytes, {int decimals = 1}) {
  if (bytes < 1024) return '$bytes B';
  const units = ['KB', 'MB', 'GB', 'TB'];
  var value = bytes / 1024.0;
  var unit = 0;
  while (value >= 1024 && unit < units.length - 1) {
    value /= 1024;
    unit++;
  }
  return '${value.toStringAsFixed(value >= 100 ? 0 : decimals)} ${units[unit]}';
}

String formatDuration(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60);
  final s = d.inSeconds.remainder(60);
  if (h > 0) {
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }
  return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
}

/// Fixed-width HH:MM:SS clock used by the dashboard's focal session timer.
String formatDurationHms(Duration d) {
  final h = d.inHours;
  final m = d.inMinutes.remainder(60);
  final s = d.inSeconds.remainder(60);
  return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
}
