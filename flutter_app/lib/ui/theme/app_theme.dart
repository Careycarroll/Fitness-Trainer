import 'package:flutter/material.dart';

enum AppThemeMode {
  system('system', 'System'),
  dark('dark', 'Dark'),
  light('light', 'Light');

  const AppThemeMode(this.id, this.label);
  final String id;
  final String label;

  ThemeMode toFlutterThemeMode() => switch (this) {
        AppThemeMode.system => ThemeMode.system,
        AppThemeMode.dark => ThemeMode.dark,
        AppThemeMode.light => ThemeMode.light,
      };

  static AppThemeMode fromId(String? id) =>
      values.firstWhere((e) => e.id == id, orElse: () => AppThemeMode.dark);
}

enum AppColorTheme {
  slateBlue(
    'slate_blue',
    'Slate',
    bg: Color(0xFF12161C),
    surface: Color(0xFF1E2632),
    surfaceVariant: Color(0xFF273140),
    outline: Color(0xFF364354),
    onSurface: Color(0xFFE6EDF3),
    onSurfaceVariant: Color(0xFF9AA7B4),
  ),
  blackout(
    'blackout',
    'OLED Black',
    bg: Color(0xFF000000),
    surface: Color(0xFF0A0A0C),
    surfaceVariant: Color(0xFF141418),
    outline: Color(0xFF26262C),
    onSurface: Color(0xFFF0F4F8),
    onSurfaceVariant: Color(0xFF9CA3AF),
  ),
  darkGrey(
    'dark_grey',
    'Dark Grey',
    bg: Color(0xFF18181B),
    surface: Color(0xFF222227),
    surfaceVariant: Color(0xFF2D2D34),
    outline: Color(0xFF3F3F48),
    onSurface: Color(0xFFF4F4F5),
    onSurfaceVariant: Color(0xFFA1A1AA),
  );

  const AppColorTheme(
    this.id,
    this.label, {
    required this.bg,
    required this.surface,
    required this.surfaceVariant,
    required this.outline,
    required this.onSurface,
    required this.onSurfaceVariant,
  });

  final String id;
  final String label;
  final Color bg;
  final Color surface;
  final Color surfaceVariant;
  final Color outline;
  final Color onSurface;
  final Color onSurfaceVariant;

  static AppColorTheme fromId(String? id) =>
      values.firstWhere((e) => e.id == id, orElse: () => AppColorTheme.slateBlue);
}

enum AppAccentColor {
  blue('blue', 'Blue', Color(0xFF4C9AFF)),
  red('red', 'Red', Color(0xFFEF4444)),
  yellow('yellow', 'Yellow', Color(0xFFF0B429)),
  green('green', 'Green', Color(0xFF3FB950)),
  orange('orange', 'Orange', Color(0xFFFF8C42)),
  purple('purple', 'Purple', Color(0xFFB388FF)),
  white('white', 'White', Color(0xFFE6EDF3));

  const AppAccentColor(this.id, this.label, this.color);
  final String id;
  final String label;
  final Color color;

  static AppAccentColor fromId(String? id) =>
      values.firstWhere((e) => e.id == id, orElse: () => AppAccentColor.blue);
}

class AppTheme {
  static const List<double> uiScaleOptions = [0.85, 0.90, 1.00, 1.10, 1.20];

  static Color _onAccent(Color c) =>
      c.computeLuminance() > 0.45 ? const Color(0xFF12161C) : Colors.white;

  static ThemeData dark({
    required AppColorTheme palette,
    required AppAccentColor accent,
  }) {
    final primary = accent.color;
    final onPrimary = _onAccent(primary);
    final primaryContainer = Color.alphaBlend(
      primary.withValues(alpha: 0.24),
      palette.surface,
    );
    final secondaryContainer = Color.alphaBlend(
      primary.withValues(alpha: 0.22),
      palette.surfaceVariant,
    );
    final onContainer = palette.onSurface;

    final scheme = ColorScheme.dark(
      primary: primary,
      onPrimary: onPrimary,
      primaryContainer: primaryContainer,
      onPrimaryContainer: onContainer,
      secondary: primary,
      onSecondary: onPrimary,
      secondaryContainer: secondaryContainer,
      onSecondaryContainer: onContainer,
      tertiary: primary.withValues(alpha: 0.85),
      onTertiary: onPrimary,
      tertiaryContainer: primaryContainer,
      onTertiaryContainer: onContainer,
      surface: palette.surface,
      onSurface: palette.onSurface,
      surfaceContainerLowest: palette.bg,
      surfaceContainerLow: palette.surface,
      surfaceContainer: palette.surface,
      surfaceContainerHigh: palette.surfaceVariant,
      surfaceContainerHighest: palette.surfaceVariant,
      onSurfaceVariant: palette.onSurfaceVariant,
      outline: palette.outline,
      outlineVariant: palette.outline.withValues(alpha: 0.6),
      error: const Color(0xFFEF4444),
      onError: Colors.white,
    );

    return _buildTheme(
      brightness: Brightness.dark,
      scheme: scheme,
      scaffoldBg: palette.bg,
      cardColor: palette.surface,
      dividerColor: palette.outline,
      primary: primary,
      onPrimary: onPrimary,
    );
  }

  static ThemeData light({required AppAccentColor accent}) {
    const bg = Color(0xFFF6F8FA);
    const surface = Color(0xFFFFFFFF);
    const surfaceVariant = Color(0xFFEDF1F5);
    const outline = Color(0xFFD0D7DE);
    const onSurface = Color(0xFF1A212A);
    const onSurfaceVariant = Color(0xFF57606A);

    final primary =
        accent == AppAccentColor.white ? const Color(0xFF1A212A) : accent.color;
    final onPrimary = _onAccent(primary);
    final primaryContainer = Color.alphaBlend(
      primary.withValues(alpha: 0.14),
      surface,
    );
    final secondaryContainer = Color.alphaBlend(
      primary.withValues(alpha: 0.16),
      surface,
    );

    final scheme = ColorScheme.light(
      primary: primary,
      onPrimary: onPrimary,
      primaryContainer: primaryContainer,
      onPrimaryContainer: onSurface,
      secondary: primary,
      onSecondary: onPrimary,
      secondaryContainer: secondaryContainer,
      onSecondaryContainer: onSurface,
      tertiary: primary.withValues(alpha: 0.85),
      onTertiary: onPrimary,
      tertiaryContainer: primaryContainer,
      onTertiaryContainer: onSurface,
      surface: surface,
      onSurface: onSurface,
      surfaceContainerLowest: surface,
      surfaceContainerLow: const Color(0xFFFAFBFD),
      surfaceContainer: surface,
      surfaceContainerHigh: surfaceVariant,
      surfaceContainerHighest: surfaceVariant,
      onSurfaceVariant: onSurfaceVariant,
      outline: outline,
      outlineVariant: outline.withValues(alpha: 0.7),
      error: const Color(0xFFDC2626),
      onError: Colors.white,
    );

    return _buildTheme(
      brightness: Brightness.light,
      scheme: scheme,
      scaffoldBg: bg,
      cardColor: surface,
      dividerColor: outline,
      primary: primary,
      onPrimary: onPrimary,
    );
  }

  static ThemeData _buildTheme({
    required Brightness brightness,
    required ColorScheme scheme,
    required Color scaffoldBg,
    required Color cardColor,
    required Color dividerColor,
    required Color primary,
    required Color onPrimary,
  }) {
    final isDark = brightness == Brightness.dark;
    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: scheme,
      scaffoldBackgroundColor: scaffoldBg,
      cardColor: cardColor,
      dividerColor: dividerColor,
      appBarTheme: AppBarTheme(
        backgroundColor: scaffoldBg,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
      ),
      cardTheme: CardThemeData(
        color: cardColor,
        surfaceTintColor: Colors.transparent,
        elevation: isDark ? 0 : 1,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: dividerColor.withValues(alpha: isDark ? 0.55 : 0.7)),
        ),
      ),
      tabBarTheme: TabBarThemeData(
        labelColor: primary,
        unselectedLabelColor: scheme.onSurfaceVariant,
        indicatorColor: primary,
        dividerColor: dividerColor,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: cardColor,
        surfaceTintColor: Colors.transparent,
        indicatorColor: scheme.secondaryContainer,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color: selected ? primary : scheme.onSurfaceVariant,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
            color: selected ? primary : scheme.onSurfaceVariant,
          );
        }),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return primary;
            return Colors.transparent;
          }),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return onPrimary;
            return scheme.onSurface;
          }),
          iconColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.selected)) return onPrimary;
            return scheme.onSurfaceVariant;
          }),
          side: WidgetStateProperty.all(BorderSide(color: dividerColor)),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: Colors.transparent,
        selectedColor: scheme.secondaryContainer,
        checkmarkColor: primary,
        labelStyle: TextStyle(color: scheme.onSurface),
        secondaryLabelStyle: TextStyle(
          color: scheme.onSecondaryContainer,
          fontWeight: FontWeight.w600,
        ),
        side: WidgetStateBorderSide.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return BorderSide(color: primary, width: 1.4);
          }
          return BorderSide(color: dividerColor);
        }),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return onPrimary;
          return scheme.onSurfaceVariant;
        }),
        trackColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return primary;
          return scheme.surfaceContainerHighest;
        }),
        trackOutlineColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) return Colors.transparent;
          return dividerColor;
        }),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: primary,
        foregroundColor: onPrimary,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: isDark ? scheme.surfaceContainerHighest : scheme.onSurface,
        contentTextStyle: TextStyle(
          color: isDark ? scheme.onSurface : Colors.white,
        ),
        actionTextColor: primary,
      ),
    );
  }
}
