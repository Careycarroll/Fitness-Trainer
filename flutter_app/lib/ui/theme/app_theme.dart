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
    'Blackout',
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

  static ThemeData dark({
    required AppColorTheme palette,
    required AppAccentColor accent,
  }) {
    final scheme = ColorScheme.dark(
      primary: accent.color,
      onPrimary: accent == AppAccentColor.white ? const Color(0xFF12161C) : Colors.black,
      surface: palette.surface,
      onSurface: palette.onSurface,
      surfaceContainerHighest: palette.surfaceVariant,
      onSurfaceVariant: palette.onSurfaceVariant,
      outline: palette.outline,
      error: const Color(0xFFEF4444),
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: palette.bg,
      cardColor: palette.surface,
      dividerColor: palette.outline,
      appBarTheme: AppBarTheme(
        backgroundColor: palette.bg,
        foregroundColor: palette.onSurface,
        elevation: 0,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: palette.surface,
        indicatorColor: accent.color.withValues(alpha: 0.2),
      ),
    );
  }

  static ThemeData light({required AppAccentColor accent}) {
    const bg = Color(0xFFF6F8FA);
    const surface = Color(0xFFFFFFFF);
    const surfaceVariant = Color(0xFFF0F4F8);
    const outline = Color(0xFFD7DEE6);
    const onSurface = Color(0xFF1A212A);
    const onSurfaceVariant = Color(0xFF5B6773);

    final primary = accent == AppAccentColor.white ? const Color(0xFF1A212A) : accent.color;
    final scheme = ColorScheme.light(
      primary: primary,
      onPrimary: Colors.white,
      surface: surface,
      onSurface: onSurface,
      surfaceContainerHighest: surfaceVariant,
      onSurfaceVariant: onSurfaceVariant,
      outline: outline,
      error: const Color(0xFFDC2626),
    );
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      colorScheme: scheme,
      scaffoldBackgroundColor: bg,
      cardColor: surface,
      dividerColor: outline,
      appBarTheme: const AppBarTheme(
        backgroundColor: bg,
        foregroundColor: onSurface,
        elevation: 0,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: surface,
        indicatorColor: primary.withValues(alpha: 0.16),
      ),
    );
  }
}
