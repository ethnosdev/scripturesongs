import 'package:material_ui/material_ui.dart';

class EditorialColors extends ThemeExtension<EditorialColors> {
  final Color background;
  final Color surface;
  final Color surfaceElevated;
  final Color borderSubtle;
  final Color inkPrimary;
  final Color inkSecondary;
  final Color inkTertiary;
  final Color brandAccent;
  final Color success;

  const EditorialColors({
    required this.background,
    required this.surface,
    required this.surfaceElevated,
    required this.borderSubtle,
    required this.inkPrimary,
    required this.inkSecondary,
    required this.inkTertiary,
    required this.brandAccent,
    required this.success,
  });

  static const light = EditorialColors(
    background: Color(0xFFFAF7F2),
    surface: Color(0xFFF3EDE3),
    surfaceElevated: Color(0xFFFFFFFF),
    borderSubtle: Color(0xFFE4DCCE),
    inkPrimary: Color(0xFF1F1B17),
    inkSecondary: Color(0xFF665D53),
    inkTertiary: Color(0xFF998E82),
    brandAccent: Color(0xFF8B3A3A),
    success: Color(0xFF3E6F4E),
  );

  static const dark = EditorialColors(
    background: Color(0xFF12100E),
    surface: Color(0xFF1C1916),
    surfaceElevated: Color(0xFF26221E),
    borderSubtle: Color(0xFF322C26),
    inkPrimary: Color(0xFFF4EFE6),
    inkSecondary: Color(0xFFA99F94),
    inkTertiary: Color(0xFF6E665D),
    brandAccent: Color(0xFFD4A359),
    success: Color(0xFF6CA57D),
  );

  static EditorialColors of(BuildContext context) {
    final ext = Theme.of(context).extension<EditorialColors>();
    if (ext != null) return ext;
    return Theme.of(context).brightness == Brightness.dark ? dark : light;
  }

  @override
  EditorialColors copyWith({
    Color? background,
    Color? surface,
    Color? surfaceElevated,
    Color? borderSubtle,
    Color? inkPrimary,
    Color? inkSecondary,
    Color? inkTertiary,
    Color? brandAccent,
    Color? success,
  }) {
    return EditorialColors(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      surfaceElevated: surfaceElevated ?? this.surfaceElevated,
      borderSubtle: borderSubtle ?? this.borderSubtle,
      inkPrimary: inkPrimary ?? this.inkPrimary,
      inkSecondary: inkSecondary ?? this.inkSecondary,
      inkTertiary: inkTertiary ?? this.inkTertiary,
      brandAccent: brandAccent ?? this.brandAccent,
      success: success ?? this.success,
    );
  }

  @override
  EditorialColors lerp(ThemeExtension<EditorialColors>? other, double t) {
    if (other is! EditorialColors) return this;
    return EditorialColors(
      background: Color.lerp(background, other.background, t)!,
      surface: Color.lerp(surface, other.surface, t)!,
      surfaceElevated: Color.lerp(surfaceElevated, other.surfaceElevated, t)!,
      borderSubtle: Color.lerp(borderSubtle, other.borderSubtle, t)!,
      inkPrimary: Color.lerp(inkPrimary, other.inkPrimary, t)!,
      inkSecondary: Color.lerp(inkSecondary, other.inkSecondary, t)!,
      inkTertiary: Color.lerp(inkTertiary, other.inkTertiary, t)!,
      brandAccent: Color.lerp(brandAccent, other.brandAccent, t)!,
      success: Color.lerp(success, other.success, t)!,
    );
  }
}

class AppTheme {
  static const String displayFont = 'Newsreader';
  static const String bodyFont = 'PlusJakartaSans';

  static ThemeData light() => _build(Brightness.light, EditorialColors.light);
  static ThemeData dark() => _build(Brightness.dark, EditorialColors.dark);

  static ThemeData _build(Brightness brightness, EditorialColors colors) {
    final isDark = brightness == Brightness.dark;
    final colorScheme = ColorScheme(
      brightness: brightness,
      primary: colors.brandAccent,
      onPrimary: isDark ? const Color(0xFF1A140D) : const Color(0xFFFAF5EC),
      primaryContainer: isDark
          ? const Color(0xFF3A2D1A)
          : const Color(0xFFF0DFDC),
      onPrimaryContainer: isDark
          ? const Color(0xFFF3D9A8)
          : const Color(0xFF561D20),
      secondary: isDark ? const Color(0xFFC49B66) : const Color(0xFF6B533E),
      onSecondary: isDark ? const Color(0xFF1A140D) : const Color(0xFFFFFFFF),
      secondaryContainer: colors.surface,
      onSecondaryContainer: colors.inkPrimary,
      tertiary: colors.success,
      onTertiary: const Color(0xFFFFFFFF),
      error: isDark ? const Color(0xFFE07A7A) : const Color(0xFFA63434),
      onError: const Color(0xFFFFFFFF),
      surface: colors.background,
      onSurface: colors.inkPrimary,
      surfaceContainerLowest: colors.surfaceElevated,
      surfaceContainerLow: colors.background,
      surfaceContainer: colors.surface,
      surfaceContainerHigh: colors.surfaceElevated,
      surfaceContainerHighest: isDark
          ? const Color(0xFF2F2A25)
          : const Color(0xFFEBE3D5),
      onSurfaceVariant: colors.inkSecondary,
      outline: colors.borderSubtle,
      outlineVariant: colors.borderSubtle.withValues(alpha: 0.6),
    );

    final baseText = ThemeData(brightness: brightness).textTheme;
    final textTheme = baseText.apply(
      fontFamily: bodyFont,
      bodyColor: colors.inkPrimary,
      displayColor: colors.inkPrimary,
    ).copyWith(
      displayLarge: TextStyle(
        fontFamily: displayFont,
        fontSize: 40,
        fontWeight: FontWeight.w500,
        letterSpacing: -0.6,
        color: colors.inkPrimary,
      ),
      displayMedium: TextStyle(
        fontFamily: displayFont,
        fontSize: 32,
        fontWeight: FontWeight.w500,
        letterSpacing: -0.5,
        color: colors.inkPrimary,
      ),
      headlineLarge: TextStyle(
        fontFamily: displayFont,
        fontSize: 28,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.4,
        color: colors.inkPrimary,
      ),
      headlineMedium: TextStyle(
        fontFamily: displayFont,
        fontSize: 24,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.3,
        color: colors.inkPrimary,
      ),
      headlineSmall: TextStyle(
        fontFamily: displayFont,
        fontSize: 21,
        fontWeight: FontWeight.w500,
        letterSpacing: -0.2,
        color: colors.inkPrimary,
      ),
      titleLarge: TextStyle(
        fontFamily: bodyFont,
        fontSize: 18,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
        color: colors.inkPrimary,
      ),
      titleMedium: TextStyle(
        fontFamily: bodyFont,
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: colors.inkPrimary,
      ),
      titleSmall: TextStyle(
        fontFamily: bodyFont,
        fontSize: 13,
        fontWeight: FontWeight.w600,
        color: colors.inkSecondary,
      ),
      bodyLarge: TextStyle(
        fontFamily: bodyFont,
        fontSize: 15,
        height: 1.5,
        color: colors.inkPrimary,
      ),
      bodyMedium: TextStyle(
        fontFamily: bodyFont,
        fontSize: 14,
        height: 1.45,
        color: colors.inkPrimary,
      ),
      bodySmall: TextStyle(
        fontFamily: bodyFont,
        fontSize: 12,
        height: 1.35,
        color: colors.inkSecondary,
      ),
      labelLarge: TextStyle(
        fontFamily: bodyFont,
        fontSize: 14,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.1,
        color: colors.inkPrimary,
      ),
      labelMedium: TextStyle(
        fontFamily: bodyFont,
        fontSize: 11,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.8,
        color: colors.inkSecondary,
      ),
      labelSmall: TextStyle(
        fontFamily: bodyFont,
        fontSize: 10,
        fontWeight: FontWeight.w600,
        letterSpacing: 1.0,
        color: colors.inkTertiary,
      ),
    );

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: bodyFont,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: colors.background,
      canvasColor: colors.background,
      textTheme: textTheme,
      extensions: [colors],
      appBarTheme: AppBarTheme(
        backgroundColor: colors.background,
        foregroundColor: colors.inkPrimary,
        elevation: 0,
        scrolledUnderElevation: 0.5,
        surfaceTintColor: Colors.transparent,
        centerTitle: false,
        titleTextStyle: TextStyle(
          fontFamily: displayFont,
          fontSize: 22,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.3,
          color: colors.inkPrimary,
        ),
      ),
      cardTheme: CardThemeData(
        color: colors.surfaceElevated,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: BorderSide(color: colors.borderSubtle, width: 1),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: colors.borderSubtle,
        thickness: 1,
        space: 1,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: isDark
            ? const Color(0xFF332D27)
            : const Color(0xFF2B241E),
        contentTextStyle: const TextStyle(
          fontFamily: bodyFont,
          color: Color(0xFFFAF5EC),
          fontSize: 13,
        ),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: colors.brandAccent,
          foregroundColor: isDark
              ? const Color(0xFF1A140D)
              : const Color(0xFFFAF5EC),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontFamily: bodyFont,
            fontWeight: FontWeight.w600,
            fontSize: 14,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: colors.inkPrimary,
          side: BorderSide(color: colors.borderSubtle),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(
            fontFamily: bodyFont,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: colors.surfaceElevated,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(color: colors.borderSubtle),
        ),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          side: WidgetStatePropertyAll(BorderSide(color: colors.borderSubtle)),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
      ),
    );
  }
}
