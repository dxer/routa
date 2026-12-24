import 'dart:io';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../l10n.dart';

/// Semantic color tokens for Routa's Material 3 interface.
@immutable
class RoutaPalette extends ThemeExtension<RoutaPalette> {
  const RoutaPalette({
    required this.brightness,
    required this.bg,
    required this.surface,
    required this.surfaceAlt,
    required this.surfaceRaised,
    required this.border,
    required this.borderStrong,
    required this.text,
    required this.textSecondary,
    required this.muted,
    required this.accent,
    required this.accentSoft,
    required this.accentContrast,
    required this.success,
    required this.warning,
    required this.danger,
    required this.shadow,
    required this.track,
  });

  final Brightness brightness;
  final Color bg;
  final Color surface;
  final Color surfaceAlt;
  final Color surfaceRaised;
  final Color border;
  final Color borderStrong;
  final Color text;
  final Color textSecondary;
  final Color muted;
  final Color accent;
  final Color accentSoft;
  final Color accentContrast;
  final Color success;
  final Color warning;
  final Color danger;
  final Color shadow;
  final Color track;

  bool get isDark => brightness == Brightness.dark;

  /// Tonal `primaryContainer` fill for prominent status cards (light ~`#D3E3FD`
  /// and dark ~`#1B2B44` for Google Blue), derived cleanly for every accent.
  Color get accentContainer {
    if (isDark) {
      final hsl = HSLColor.fromColor(accent);
      return hsl
          .withSaturation(math.min(hsl.saturation, 0.44))
          .withLightness(0.19)
          .toColor();
    }
    return Color.alphaBlend(accent.withValues(alpha: 0.16), surface);
  }

  /// Active pill fill inside a `surfaceAlt` segmented control trough.
  Color get segmentedSelected => isDark
      ? accentSoft
      : Color.alphaBlend(accent.withValues(alpha: 0.16), surface);

  /// Google Blue is the default brand accent, matching Google's Material 3
  /// apps (light `#0B57D0`, dark `#A8C7FA`).
  static const googleBlue = Color(0xFF0B57D0);
  static const cobalt = googleBlue;
  static const emerald = Color(0xFF146C2E);
  static const amber = Color(0xFF8F5000);
  // Legacy neutral accent, kept for source compatibility with older settings.
  static const obsidian = Color(0xFF5F6368);

  static const accentOptions = <AccentChoice>[
    AccentChoice('cobalt', 'Google 蓝', 'Google Blue', googleBlue),
    AccentChoice('emerald', '翡翠', 'Emerald', emerald),
    AccentChoice('amber', '琥珀', 'Amber', amber),
  ];

  static Color accentColor(String key) {
    for (final o in accentOptions) {
      if (o.key == key) return o.color;
    }
    // 'obsidian' was the old default; migrate it to Google Blue.
    return googleBlue;
  }

  static Color _tint(Color base, Color accent, double amount) =>
      Color.alphaBlend(accent.withValues(alpha: amount), base);

  /// Foreground colour with contrast against an arbitrary filled surface.
  static Color onColor(Color surface) =>
      ThemeData.estimateBrightnessForColor(surface) == Brightness.dark
      ? Colors.white
      : const Color(0xFF101418);

  static Color _onAccent(Color accent) => onColor(accent);

  /// Light palette follows Google's Material 3 tokens: white surfaces on a
  /// cool-gray canvas, `#1F1F1F` text, and the brand accent only on controls.
  static RoutaPalette light(Color accent) {
    final tunedAccent = accent;
    final surface = _tint(const Color(0xFFFFFFFF), accent, 0.012);
    final surfaceAlt = _tint(const Color(0xFFF0F4F9), accent, 0.05);
    final accentSoft = Color.alphaBlend(
      tunedAccent.withValues(alpha: 0.12),
      surface,
    );
    return RoutaPalette(
      brightness: Brightness.light,
      bg: _tint(const Color(0xFFF0F4F9), accent, 0.035),
      surface: surface,
      surfaceAlt: surfaceAlt,
      surfaceRaised: surface,
      border: _tint(const Color(0xFFDDE3EA), accent, 0.08),
      borderStrong: _tint(const Color(0xFFC4C7C5), accent, 0.10),
      text: _tint(const Color(0xFF1F1F1F), accent, 0.015),
      textSecondary: _tint(const Color(0xFF444746), accent, 0.025),
      muted: _tint(const Color(0xFF747775), accent, 0.025),
      accent: tunedAccent,
      accentSoft: accentSoft,
      accentContrast: _onAccent(tunedAccent),
      success: const Color(0xFF1E8E3E),
      warning: const Color(0xFFE37400),
      danger: const Color(0xFFD93025),
      shadow: const Color(0x1420242A),
      track: _tint(const Color(0xFFE1E5EA), accent, 0.06),
    );
  }

  /// Dark palette follows Google's neutral dark theme: `#131314` canvas,
  /// `#1E1F20` cards, `#282A2C` inputs, `#E3E3E3` text and a tone-80 accent
  /// (Google Blue becomes `#A8C7FA`). Accent stays on controls only.
  static RoutaPalette dark(Color accent) {
    final brightAccent = accent == cobalt
        ? const Color(0xFFA8C7FA)
        : HSLColor.fromColor(accent).withLightness(0.78).toColor();
    const surface = Color(0xFF1E1F20);
    final accentSoft = Color.alphaBlend(
      brightAccent.withValues(alpha: 0.18),
      surface,
    );
    return RoutaPalette(
      brightness: Brightness.dark,
      bg: const Color(0xFF131314),
      surface: surface,
      surfaceAlt: const Color(0xFF282A2C),
      surfaceRaised: const Color(0xFF333537),
      border: const Color(0xFF3C4043),
      borderStrong: const Color(0xFF5F6368),
      text: const Color(0xFFE3E3E3),
      textSecondary: const Color(0xFFC4C7C5),
      muted: const Color(0xFF9AA0A6),
      accent: brightAccent,
      accentSoft: accentSoft,
      accentContrast: _onAccent(brightAccent),
      success: const Color(0xFF81C995),
      warning: const Color(0xFFFDD663),
      danger: const Color(0xFFF28B82),
      shadow: const Color(0x66000000),
      track: const Color(0xFF3C4043),
    );
  }

  @override
  RoutaPalette copyWith({
    Brightness? brightness,
    Color? bg,
    Color? surface,
    Color? surfaceAlt,
    Color? surfaceRaised,
    Color? border,
    Color? borderStrong,
    Color? text,
    Color? textSecondary,
    Color? muted,
    Color? accent,
    Color? accentSoft,
    Color? accentContrast,
    Color? success,
    Color? warning,
    Color? danger,
    Color? shadow,
    Color? track,
  }) {
    return RoutaPalette(
      brightness: brightness ?? this.brightness,
      bg: bg ?? this.bg,
      surface: surface ?? this.surface,
      surfaceAlt: surfaceAlt ?? this.surfaceAlt,
      surfaceRaised: surfaceRaised ?? this.surfaceRaised,
      border: border ?? this.border,
      borderStrong: borderStrong ?? this.borderStrong,
      text: text ?? this.text,
      textSecondary: textSecondary ?? this.textSecondary,
      muted: muted ?? this.muted,
      accent: accent ?? this.accent,
      accentSoft: accentSoft ?? this.accentSoft,
      accentContrast: accentContrast ?? this.accentContrast,
      success: success ?? this.success,
      warning: warning ?? this.warning,
      danger: danger ?? this.danger,
      shadow: shadow ?? this.shadow,
      track: track ?? this.track,
    );
  }

  @override
  RoutaPalette lerp(covariant RoutaPalette? other, double t) {
    if (other == null) return this;
    return RoutaPalette(
      brightness: t < 0.5 ? brightness : other.brightness,
      bg: Color.lerp(bg, other.bg, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceAlt: Color.lerp(surfaceAlt, other.surfaceAlt, t)!,
      surfaceRaised: Color.lerp(surfaceRaised, other.surfaceRaised, t)!,
      border: Color.lerp(border, other.border, t)!,
      borderStrong: Color.lerp(borderStrong, other.borderStrong, t)!,
      text: Color.lerp(text, other.text, t)!,
      textSecondary: Color.lerp(textSecondary, other.textSecondary, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t)!,
      accentContrast: Color.lerp(accentContrast, other.accentContrast, t)!,
      success: Color.lerp(success, other.success, t)!,
      warning: Color.lerp(warning, other.warning, t)!,
      danger: Color.lerp(danger, other.danger, t)!,
      shadow: Color.lerp(shadow, other.shadow, t)!,
      track: Color.lerp(track, other.track, t)!,
    );
  }
}

class AccentChoice {
  const AccentChoice(this.key, this.labelZh, this.labelEn, this.color);
  final String key;
  final String labelZh;
  final String labelEn;
  final Color color;

  String label(bool isZh) {
    final l = L10n.resolve(isZh);
    return switch (key) {
      'obsidian' => l.accent_obsidian,
      'emerald' => l.accent_emerald,
      'cobalt' => l.accent_cobalt,
      'amber' => l.accent_amber,
      _ => isZh ? labelZh : labelEn,
    };
  }
}

class RoutaTheme {
  /// Global concentric radius tokens (outer = inner + padding).
  static const double radiusXs = 8;
  static const double radiusSm = 12;
  static const double radiusMd = 16;
  static const double radiusLg = 24;
  static const double radiusXl = 28;
  static const double gap = 16;

  /// Consolas exists on Windows; Android/iOS fall back to their system
  /// monospace families so numeric columns stay aligned everywhere.
  static String get monoFont {
    if (Platform.isWindows) return 'Consolas';
    if (Platform.isAndroid) return 'monospace';
    if (Platform.isIOS) return 'Menlo';
    if (Platform.isMacOS) return 'Menlo';
    return 'monospace';
  }

  static const List<FontFeature> tabular = [FontFeature.tabularFigures()];

  static ThemeData light(Color accent) => _base(RoutaPalette.light(accent));
  static ThemeData dark(Color accent) => _base(RoutaPalette.dark(accent));

  static ThemeData _base(RoutaPalette p) {
    final seed = ColorScheme.fromSeed(
      seedColor: p.accent,
      brightness: p.brightness,
    );
    final scheme = seed.copyWith(
      primary: p.accent,
      onPrimary: p.accentContrast,
      primaryContainer: p.accentContainer,
      onPrimaryContainer: p.text,
      secondary: p.textSecondary,
      onSecondary: p.isDark ? p.bg : Colors.white,
      secondaryContainer: p.surfaceAlt,
      onSecondaryContainer: p.text,
      tertiary: p.success,
      onTertiary: Colors.white,
      tertiaryContainer: Color.alphaBlend(
        p.success.withValues(alpha: 0.16),
        p.surface,
      ),
      onTertiaryContainer: p.text,
      error: p.danger,
      onError: Colors.white,
      errorContainer: Color.alphaBlend(
        p.danger.withValues(alpha: 0.14),
        p.surface,
      ),
      onErrorContainer: p.danger,
      surface: p.surface,
      surfaceTint: Colors.transparent,
      onSurface: p.text,
      onSurfaceVariant: p.textSecondary,
      surfaceContainerLowest: p.bg,
      surfaceContainerLow: p.surface,
      surfaceContainer: p.surfaceAlt,
      surfaceContainerHigh: p.surfaceRaised,
      surfaceContainerHighest: p.surfaceAlt,
      outline: p.borderStrong,
      outlineVariant: p.border,
      shadow: p.shadow,
      scrim: Colors.black,
      inverseSurface: p.isDark ? p.surfaceRaised : p.text,
      onInverseSurface: p.isDark ? p.text : Colors.white,
      inversePrimary: p.accent,
    );
    final baseText = Typography.material2021(platform: TargetPlatform.android)
        .black
        .apply(bodyColor: p.text, displayColor: p.text);
    TextStyle t(
      double size,
      FontWeight w, {
      double? height,
      double? spacing,
      Color? color,
    }) => TextStyle(
      fontSize: size,
      fontWeight: w,
      height: height,
      letterSpacing: spacing,
      color: color ?? p.text,
      decoration: TextDecoration.none,
    );

    final cardShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radiusLg),
    );
    final pillShape = const StadiumBorder();

    return ThemeData(
      useMaterial3: true,
      brightness: p.brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: p.bg,
      canvasColor: p.bg,
      splashFactory: InkSparkle.splashFactory,
      pageTransitionsTheme: const PageTransitionsTheme(
        builders: {
          TargetPlatform.android: PredictiveBackPageTransitionsBuilder(),
          TargetPlatform.iOS: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.windows: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.macOS: FadeForwardsPageTransitionsBuilder(),
          TargetPlatform.linux: FadeForwardsPageTransitionsBuilder(),
        },
      ),
      visualDensity: VisualDensity.standard,
      extensions: [p],
      textTheme: baseText.copyWith(
        displayLarge: t(40, FontWeight.w600, height: 1.12, spacing: -0.6),
        displayMedium: t(34, FontWeight.w600, height: 1.15, spacing: -0.4),
        displaySmall: t(30, FontWeight.w600, height: 1.2, spacing: -0.2),
        headlineMedium: t(26, FontWeight.w600, height: 1.25),
        headlineSmall: t(22, FontWeight.w600, height: 1.3),
        titleLarge: t(20, FontWeight.w600, height: 1.3),
        titleMedium: t(16, FontWeight.w600, height: 1.35),
        titleSmall: t(14, FontWeight.w600, height: 1.4),
        bodyLarge: t(15, FontWeight.w400, height: 1.5),
        bodyMedium: t(14, FontWeight.w400, height: 1.5),
        bodySmall: t(
          12.5,
          FontWeight.w400,
          height: 1.45,
          color: p.textSecondary,
        ),
        labelLarge: t(14, FontWeight.w600, height: 1.3),
        labelMedium: t(12.5, FontWeight.w500, height: 1.3),
        labelSmall: t(11.5, FontWeight.w500, height: 1.3, color: p.muted),
      ),
      dividerTheme: DividerThemeData(color: p.border, thickness: 1, space: 1),
      cardTheme: CardThemeData(
        color: p.surface,
        surfaceTintColor: Colors.transparent,
        shadowColor: p.shadow,
        elevation: 0,
        margin: EdgeInsets.zero,
        shape: cardShape,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: p.accent,
          foregroundColor: p.accentContrast,
          disabledBackgroundColor: p.track,
          disabledForegroundColor: p.muted,
          elevation: 0,
          shape: pillShape,
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          textStyle: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.accent,
          shape: pillShape,
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.text,
          side: BorderSide(color: p.borderStrong),
          shape: pillShape,
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          textStyle: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: p.surfaceRaised,
          foregroundColor: p.text,
          elevation: 0,
          shadowColor: p.shadow,
          shape: pillShape,
          minimumSize: const Size(0, 48),
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
          textStyle: const TextStyle(
            fontSize: 14.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      iconButtonTheme: IconButtonThemeData(
        style: ButtonStyle(
          shape: const WidgetStatePropertyAll(CircleBorder()),
          minimumSize: const WidgetStatePropertyAll(Size(48, 48)),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? p.muted.withValues(alpha: 0.45)
                : p.textSecondary,
          ),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 76,
        indicatorColor: p.accentSoft,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 24,
            color: states.contains(WidgetState.selected)
                ? p.accent
                : p.textSecondary,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 12,
            fontWeight: states.contains(WidgetState.selected)
                ? FontWeight.w600
                : FontWeight.w500,
            color: states.contains(WidgetState.selected)
                ? p.accent
                : p.textSecondary,
          ),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: p.surface,
        indicatorColor: p.accentSoft,
        selectedIconTheme: IconThemeData(color: p.accent, size: 24),
        unselectedIconTheme: IconThemeData(color: p.textSecondary, size: 24),
        selectedLabelTextStyle: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: p.accent,
        ),
        unselectedLabelTextStyle: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w500,
          color: p.textSecondary,
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: const WidgetStatePropertyAll(StadiumBorder()),
          side: WidgetStateProperty.resolveWith(
            (states) => BorderSide(
              color: states.contains(WidgetState.selected)
                  ? Colors.transparent
                  : p.border,
            ),
          ),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected)
                ? p.accentSoft
                : p.surface,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? p.muted
                : (states.contains(WidgetState.selected)
                      ? p.accent
                      : p.textSecondary),
          ),
          textStyle: const WidgetStatePropertyAll(
            TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
          minimumSize: const WidgetStatePropertyAll(Size(0, 44)),
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          ),
          visualDensity: const VisualDensity(horizontal: 0, vertical: 0),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.surfaceAlt,
        isDense: false,
        hintStyle: TextStyle(color: p.muted, fontSize: 14),
        labelStyle: TextStyle(color: p.textSecondary, fontSize: 14),
        floatingLabelStyle: TextStyle(color: p.accent, fontSize: 13),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide(color: p.accent, width: 2),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide(color: p.danger, width: 1.5),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide(color: p.danger, width: 2),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? (p.accent.computeLuminance() > 0.62
                    ? p.accentContrast
                    : Colors.white)
              : (p.isDark ? p.textSecondary : Colors.white),
        ),
        thumbIcon: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? Icon(
                  Icons.check_rounded,
                  size: 16,
                  color: p.accent.computeLuminance() > 0.62
                      ? Colors.white
                      : p.accent,
                )
              : null,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? p.accent : p.track,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected)
              ? Colors.transparent
              : p.borderStrong,
        ),
        materialTapTargetSize: MaterialTapTargetSize.padded,
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        side: BorderSide(color: p.borderStrong, width: 1.6),
        fillColor: WidgetStateProperty.resolveWith(
          (s) =>
              s.contains(WidgetState.selected) ? p.accent : Colors.transparent,
        ),
        checkColor: WidgetStatePropertyAll(p.accentContrast),
        materialTapTargetSize: MaterialTapTargetSize.padded,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: p.accent,
        linearTrackColor: p.track,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: p.textSecondary,
        textColor: p.text,
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        minVerticalPadding: 10,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMd),
        ),
        titleTextStyle: t(15, FontWeight.w500),
        subtitleTextStyle: t(12.5, FontWeight.w400, color: p.textSecondary),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: p.surfaceAlt,
        selectedColor: p.accentSoft,
        disabledColor: p.surfaceAlt,
        side: const BorderSide(color: Colors.transparent),
        shape: const StadiumBorder(),
        labelStyle: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: p.textSecondary,
        ),
        secondaryLabelStyle: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w600,
          color: p.accent,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        labelPadding: const EdgeInsets.symmetric(horizontal: 4),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: p.isDark ? p.surfaceRaised : p.text,
        contentTextStyle: TextStyle(
          color: p.isDark ? p.text : Colors.white,
          fontSize: 14,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        elevation: 0,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        titleTextStyle: t(22, FontWeight.w600, height: 1.3),
        contentTextStyle: t(
          14,
          FontWeight.w400,
          height: 1.5,
          color: p.textSecondary,
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        modalBackgroundColor: p.surface,
        elevation: 0,
        modalElevation: 0,
        showDragHandle: true,
        dragHandleColor: p.borderStrong,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: p.surfaceRaised,
        surfaceTintColor: Colors.transparent,
        elevation: 2,
        shadowColor: p.shadow,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: p.isDark ? p.surfaceRaised : p.text,
          borderRadius: BorderRadius.circular(radiusXs),
        ),
        textStyle: TextStyle(
          color: p.isDark ? p.text : Colors.white,
          fontSize: 12,
        ),
        waitDuration: const Duration(milliseconds: 450),
      ),
    );
  }
}

extension RoutaContext on BuildContext {
  RoutaPalette get palette => Theme.of(this).extension<RoutaPalette>()!;
  TextTheme get texts => Theme.of(this).textTheme;
}
