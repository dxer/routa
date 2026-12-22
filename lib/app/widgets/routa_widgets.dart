import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../l10n.dart';
import '../theme/routa_theme.dart';

class RoutaCard extends StatelessWidget {
  const RoutaCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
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
      final decorated = Container(
        padding: padding,
        clipBehavior: clipBehavior,
        decoration: BoxDecoration(
          gradient: gradient,
          borderRadius: radius,
          border: border ?? Border.all(color: p.border),
        ),
        child: child,
      );
      if (onTap == null) return decorated;
      return Material(
        color: Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          hoverColor: p.accent.withValues(alpha: p.isDark ? 0.06 : 0.03),
          child: decorated,
        ),
      );
    }
    final borderColor = border?.top.color ?? p.border;
    final content = Padding(padding: padding, child: child);
    return Card(
      margin: EdgeInsets.zero,
      elevation: p.isDark ? 0 : 1,
      shadowColor: p.shadow,
      color: color ?? p.surface,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(color: borderColor),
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

/// FlClash-inspired compact top bar: crisp title, icon actions, zero tagline noise.
class RoutaPageBar extends StatelessWidget {
  const RoutaPageBar({
    super.key,
    required this.title,
    this.actions = const [],
    this.leading,
  });

  final String title;
  final List<Widget> actions;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 52,
      child: Row(
        children: [
          if (leading != null) ...[leading!, const SizedBox(width: 10)],
          Expanded(
            child: Text(
              title,
              style: context.texts.displaySmall?.copyWith(
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
                fontSize: 22,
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

class SectionHeader extends StatelessWidget {
  const SectionHeader({super.key, required this.title, this.subtitle, this.trailing, this.padding});
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: padding ?? const EdgeInsets.only(bottom: 8, left: 2, right: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: p.textSecondary,
                letterSpacing: 0.1,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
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
    this.fontSize = 11,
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
          Icon(icon, size: 12, color: filled ? p.accentContrast : c),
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
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: filled ? c : c.withValues(alpha: p.isDark ? 0.15 : 0.09),
        borderRadius: BorderRadius.circular(RoutaTheme.radiusXs),
        border: filled ? null : Border.all(color: c.withValues(alpha: 0.18)),
      ),
      child: content,
    );
    if (maxWidth == null) return box;
    return ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth!), child: box);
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
              fontSize: compact ? 12.5 : 13.5,
              fontWeight: FontWeight.w600,
              color: fg,
              height: 1.2,
            ),
          ),
        ),
      ],
    );
    final style = ButtonStyle(
      shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.circular(RoutaTheme.radiusSm))),
      minimumSize: WidgetStatePropertyAll(Size(0, compact ? 32 : 40)),
      padding: WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: compact ? 11 : 14, vertical: compact ? 7 : 10),
      ),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity.compact,
      textStyle: WidgetStatePropertyAll(TextStyle(fontSize: compact ? 12.5 : 13.5, fontWeight: FontWeight.w600)),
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
            minimumSize: WidgetStatePropertyAll(Size(0, compact ? 32 : 36)),
          ),
          child: content,
        );
      case RoutaButtonVariant.danger:
        button = FilledButton(
          onPressed: press,
          style: style.copyWith(
            backgroundColor: WidgetStatePropertyAll(p.danger.withValues(alpha: 0.12)),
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
    final result = expand ? SizedBox(width: double.infinity, child: button) : button;
    return Opacity(opacity: disabled && !busy ? 0.48 : 1, child: result);
  }
}

Color latencyColor(BuildContext context, int? latency) {
  final p = context.palette;
  if (latency == null) return p.muted;
  if (latency <= 120) return p.success;
  if (latency <= 260) return p.warning;
  return p.danger;
}

class LatencyPill extends StatelessWidget {
  const LatencyPill({super.key, required this.latency, this.testing = false, this.untested = false});
  final int? latency;
  final bool testing;
  final bool untested;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isZh = context.isZh;
    if (testing) {
      return SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2, color: p.accent));
    }
    if (untested) {
      return Text('—', style: TextStyle(color: p.muted, fontSize: 12, fontFamily: RoutaTheme.monoFont));
    }
    final c = latencyColor(context, latency);
    return Text(
      latency == null ? (isZh ? '超时' : 'Timeout') : '$latency ms',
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
        border: Border.all(color: p.border),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: size * 0.34,
          fontWeight: FontWeight.w700,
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
        color: Colors.black,
        borderRadius: BorderRadius.circular(size * 0.24),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: p.isDark ? 0.45 : 0.14),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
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
        Text('Routa', style: context.texts.headlineSmall?.copyWith(fontWeight: FontWeight.w800, letterSpacing: -0.3)),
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
    final list = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      if (i > 0) {
        list.add(Padding(
          padding: const EdgeInsets.only(left: 56, right: 16),
          child: Divider(height: 1, color: p.border.withValues(alpha: 0.7)),
        ));
      }
      list.add(children[i]);
    }
    return RoutaCard(
      padding: padding ?? const EdgeInsets.symmetric(vertical: 2),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: list),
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
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: p.surfaceAlt,
                    borderRadius: BorderRadius.circular(RoutaTheme.radiusSm),
                  ),
                  child: Icon(icon, size: 17, color: p.textSecondary),
                ),
                const SizedBox(width: 12),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: context.texts.bodyLarge?.copyWith(fontWeight: FontWeight.w600, fontSize: 14),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (subtitle != null && subtitle!.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 1.5),
                        child: Text(
                          subtitle!,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: context.texts.bodySmall?.copyWith(
                            color: p.muted,
                            fontFamily: monoSubtitle ? RoutaTheme.monoFont : null,
                            fontSize: monoSubtitle ? 11.5 : 12,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (trailing != null) ...[const SizedBox(width: 10), trailing!],
            ],
          ),
          if (bottom != null) ...[
            const SizedBox(height: 10),
            bottom!,
          ],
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
        padding: EdgeInsets.symmetric(horizontal: 20, vertical: compact ? 18 : 30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 46,
              height: 46,
              decoration: BoxDecoration(color: p.surfaceAlt, shape: BoxShape.circle),
              child: Icon(icon, size: 22, color: p.muted),
            ),
            const SizedBox(height: 12),
            Text(title, style: context.texts.titleMedium?.copyWith(fontWeight: FontWeight.w700), textAlign: TextAlign.center),
            if (description.isNotEmpty) ...[
              const SizedBox(height: 4),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 320),
                child: Text(description, style: context.texts.bodySmall?.copyWith(color: p.muted, height: 1.45), textAlign: TextAlign.center),
              ),
            ],
            if (action != null) ...[const SizedBox(height: 14), action!],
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
  if (h > 0) return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
}
