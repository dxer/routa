import 'dart:io';

import 'package:material_ui/material_ui.dart';

/// Semantic color tokens for Routa's obsidian-precision interface.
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

  static const obsidian = Color(0xFF15181E);
  static const emerald = Color(0xFF0FA97F);
  static const cobalt = Color(0xFF356CF4);
  static const amber = Color(0xFFD97E1F);

  static const accentOptions = <AccentChoice>[
    AccentChoice('obsidian', '曜石', 'Obsidian', obsidian),
    AccentChoice('emerald', '翡翠', 'Emerald', emerald),
    AccentChoice('cobalt', '钴蓝', 'Cobalt', cobalt),
    AccentChoice('amber', '琥珀', 'Amber', amber),
  ];

  static Color accentColor(String key) {
    for (final o in accentOptions) {
      if (o.key == key) return o.color;
    }
    return obsidian;
  }

  static RoutaPalette light(Color accent) {
    final isObsidian = accent == obsidian;
    final tunedAccent = isObsidian ? const Color(0xFF15181E) : Color.lerp(accent, Colors.black, 0.12)!;
    return RoutaPalette(
      brightness: Brightness.light,
      bg: const Color(0xFFF3F4F7),
      surface: const Color(0xFFFFFFFF),
      surfaceAlt: const Color(0xFFF1F3F7),
      surfaceRaised: const Color(0xFFFFFFFF),
      border: const Color(0xFFE6E8EE),
      borderStrong: const Color(0xFFD2D6DF),
      text: const Color(0xFF111318),
      textSecondary: const Color(0xFF4B5361),
      muted: const Color(0xFF6F7787),
      accent: tunedAccent,
      accentSoft: Color.alphaBlend(tunedAccent.withValues(alpha: isObsidian ? 0.07 : 0.10), Colors.white),
      accentContrast: Colors.white,
      success: const Color(0xFF108A64),
      warning: const Color(0xFFC77B12),
      danger: const Color(0xFFD93F3F),
      shadow: const Color(0x100F172A),
      track: const Color(0xFFE8EBF1),
    );
  }

  static RoutaPalette dark(Color accent) {
    final isObsidian = accent == obsidian;
    final brightAccent = isObsidian ? const Color(0xFFF2F4F8) : Color.lerp(accent, Colors.white, 0.18)!;
    const surface = Color(0xFF12161E);
    return RoutaPalette(
      brightness: Brightness.dark,
      bg: const Color(0xFF090B0F),
      surface: surface,
      surfaceAlt: const Color(0xFF1A202B),
      surfaceRaised: const Color(0xFF202632),
      border: const Color(0xFF1E2430),
      borderStrong: const Color(0xFF2C3442),
      text: const Color(0xFFF2F4F8),
      textSecondary: const Color(0xFFAEB6C4),
      muted: const Color(0xFF8A93A3),
      accent: brightAccent,
      accentSoft: Color.alphaBlend(brightAccent.withValues(alpha: isObsidian ? 0.13 : 0.15), surface),
      accentContrast: isObsidian ? const Color(0xFF0B0D11) : const Color(0xFF07110D),
      success: const Color(0xFF34D399),
      warning: const Color(0xFFF5B041),
      danger: const Color(0xFFF87171),
      shadow: const Color(0x55000000),
      track: const Color(0xFF232A36),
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
}

class RoutaTheme {
  /// Global concentric radius tokens (outer = inner + padding):
  /// XS micro badges, SM inner controls, MD segmented/input shells, LG cards.
  static const double radiusXs = 6;
  static const double radiusSm = 10;
  static const double radiusMd = 14;
  static const double radiusLg = 20;
  static const double gap = 12;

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
    final seed = ColorScheme.fromSeed(seedColor: p.accent, brightness: p.brightness);
    final scheme = seed.copyWith(
      primary: p.accent,
      onPrimary: p.accentContrast,
      primaryContainer: p.accentSoft,
      onPrimaryContainer: p.text,
      secondary: p.accent,
      onSecondary: p.accentContrast,
      secondaryContainer: p.surfaceAlt,
      onSecondaryContainer: p.text,
      tertiary: p.success,
      onTertiary: Colors.white,
      tertiaryContainer: Color.alphaBlend(p.success.withValues(alpha: 0.14), p.surface),
      onTertiaryContainer: p.text,
      error: p.danger,
      onError: Colors.white,
      errorContainer: Color.alphaBlend(p.danger.withValues(alpha: 0.12), p.surface),
      onErrorContainer: p.danger,
      surface: p.surface,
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
    TextStyle t(double size, FontWeight w, {double? height, double? spacing, Color? color}) => TextStyle(
          fontSize: size,
          fontWeight: w,
          height: height,
          letterSpacing: spacing,
          color: color ?? p.text,
          decoration: TextDecoration.none,
        );

    final cardShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(radiusLg),
      side: BorderSide(color: p.border),
    );
    final controlShape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusSm));

    return ThemeData(
      useMaterial3: true,
      brightness: p.brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: p.bg,
      canvasColor: p.bg,
      splashFactory: InkRipple.splashFactory,
      visualDensity: VisualDensity.standard,
      extensions: [p],
      textTheme: baseText.copyWith(
        displayLarge: t(34, FontWeight.w700, height: 1.1, spacing: -0.8),
        displayMedium: t(28, FontWeight.w700, height: 1.15, spacing: -0.5),
        displaySmall: t(22, FontWeight.w700, height: 1.2, spacing: -0.35),
        headlineMedium: t(20, FontWeight.w700, height: 1.25, spacing: -0.25),
        headlineSmall: t(17, FontWeight.w700, height: 1.3),
        titleLarge: t(15.5, FontWeight.w700, height: 1.3),
        titleMedium: t(14, FontWeight.w600, height: 1.35),
        titleSmall: t(13, FontWeight.w600, height: 1.35),
        bodyLarge: t(14, FontWeight.w400, height: 1.45),
        bodyMedium: t(13, FontWeight.w400, height: 1.45),
        bodySmall: t(12, FontWeight.w400, height: 1.4, color: p.textSecondary),
        labelLarge: t(13, FontWeight.w600, height: 1.2),
        labelMedium: t(12, FontWeight.w500, height: 1.2),
        labelSmall: t(11, FontWeight.w500, height: 1.2, color: p.muted),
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
          shape: controlShape,
          minimumSize: const Size(0, 40),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: p.textSecondary,
          shape: controlShape,
          minimumSize: const Size(0, 36),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: p.text,
          side: BorderSide(color: p.borderStrong),
          shape: controlShape,
          minimumSize: const Size(0, 40),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: p.surface,
          foregroundColor: p.text,
          elevation: 1,
          shadowColor: p.shadow,
          shape: controlShape,
          minimumSize: const Size(0, 40),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          textStyle: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
        ),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        height: 62,
        indicatorColor: p.accentSoft,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        iconTheme: WidgetStateProperty.resolveWith(
          (states) => IconThemeData(
            size: 22,
            color: states.contains(WidgetState.selected) ? p.accent : p.muted,
          ),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (states) => TextStyle(
            fontSize: 11,
            fontWeight: states.contains(WidgetState.selected) ? FontWeight.w700 : FontWeight.w500,
            color: states.contains(WidgetState.selected) ? p.accent : p.muted,
          ),
        ),
      ),
      navigationRailTheme: NavigationRailThemeData(
        backgroundColor: p.surface,
        indicatorColor: p.accentSoft,
        selectedIconTheme: IconThemeData(color: p.accent, size: 21),
        unselectedIconTheme: IconThemeData(color: p.muted, size: 21),
        selectedLabelTextStyle: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: p.text),
        unselectedLabelTextStyle: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: p.muted),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          shape: WidgetStatePropertyAll(controlShape),
          side: WidgetStateProperty.resolveWith(
            (states) => BorderSide(
              color: states.contains(WidgetState.selected) ? p.accent.withValues(alpha: 0.5) : p.border,
            ),
          ),
          backgroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.selected) ? p.accentSoft : p.surface,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? p.muted
                : (states.contains(WidgetState.selected) ? p.accent : p.textSecondary),
          ),
          textStyle: const WidgetStatePropertyAll(TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
          visualDensity: const VisualDensity(horizontal: -2, vertical: -2),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 10, vertical: 6)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: p.surfaceAlt,
        isDense: true,
        hintStyle: TextStyle(color: p.muted, fontSize: 13),
        labelStyle: TextStyle(color: p.textSecondary, fontSize: 13),
        floatingLabelStyle: TextStyle(color: p.accent, fontSize: 12.5),
        contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide(color: p.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide(color: p.border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide(color: p.accent, width: 1.3),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          borderSide: BorderSide(color: p.danger),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? (p.isDark && p.accentContrast.computeLuminance() < 0.5 ? p.accentContrast : Colors.white) : (p.isDark ? p.textSecondary : Colors.white)),
        trackColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? p.accent : p.track),
        trackOutlineColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? Colors.transparent : p.borderStrong),
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      checkboxTheme: CheckboxThemeData(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
        side: BorderSide(color: p.borderStrong, width: 1.5),
        fillColor: WidgetStateProperty.resolveWith((s) => s.contains(WidgetState.selected) ? p.accent : Colors.transparent),
        checkColor: WidgetStatePropertyAll(p.accentContrast),
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: p.accent,
        linearTrackColor: p.track,
      ),
      listTileTheme: ListTileThemeData(
        iconColor: p.textSecondary,
        textColor: p.text,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusSm)),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: p.surfaceAlt,
        selectedColor: p.accentSoft,
        side: BorderSide(color: p.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusSm)),
        labelStyle: TextStyle(fontSize: 12.5, color: p.textSecondary),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: p.isDark ? p.surfaceRaised : p.text,
        contentTextStyle: TextStyle(color: p.isDark ? p.text : Colors.white, fontSize: 13),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(radiusMd)),
        elevation: 0,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: p.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusLg),
          side: BorderSide(color: p.border),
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
          borderRadius: BorderRadius.vertical(top: Radius.circular(radiusLg)),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: p.surface,
        surfaceTintColor: Colors.transparent,
        elevation: 2,
        shadowColor: p.shadow,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radiusMd),
          side: BorderSide(color: p.border),
        ),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: p.isDark ? p.surfaceRaised : p.text,
          borderRadius: BorderRadius.circular(radiusXs),
          border: Border.all(color: p.border),
        ),
        textStyle: TextStyle(color: p.isDark ? p.text : Colors.white, fontSize: 12),
        waitDuration: const Duration(milliseconds: 450),
      ),
    );
  }
}

extension RoutaContext on BuildContext {
  RoutaPalette get palette => Theme.of(this).extension<RoutaPalette>()!;
  TextTheme get texts => Theme.of(this).textTheme;
}
