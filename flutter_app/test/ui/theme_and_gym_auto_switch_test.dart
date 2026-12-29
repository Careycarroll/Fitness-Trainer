import 'dart:math' as math;

import 'package:drift/native.dart';
import 'package:fitness_trainer/data/db/app_database.dart';
import 'package:fitness_trainer/providers/app_providers.dart';
import 'package:fitness_trainer/providers/feature_providers.dart';
import 'package:fitness_trainer/providers/settings_provider.dart';
import 'package:fitness_trainer/ui/theme/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

double _relativeLuminance(Color c) {
  double linearize(double channel) {
    return channel <= 0.03928
        ? channel / 12.92
        : math.pow((channel + 0.055) / 1.055, 2.4).toDouble();
  }

  return 0.2126 * linearize(c.r) +
      0.7152 * linearize(c.g) +
      0.0722 * linearize(c.b);
}

double _contrastRatio(Color a, Color b) {
  final l1 = _relativeLuminance(a);
  final l2 = _relativeLuminance(b);
  final lighter = math.max(l1, l2);
  final darker = math.min(l1, l2);
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  test('Gym Daylight light theme clears WCAG AAA contrast across all accents', () {
    for (final accent in AppAccentColor.values) {
      final theme = AppTheme.light(
        accent: accent,
        palette: AppLightTheme.gymDaylight,
      );
      final scheme = theme.colorScheme;
      expect(scheme.surface, const Color(0xFFFFFFFF));
      expect(scheme.onSurface, const Color(0xFF0B0F14));
      expect(
        _contrastRatio(scheme.onSurface, scheme.surface),
        greaterThanOrEqualTo(16.0),
        reason: 'onSurface contrast on white for ${accent.name}',
      );
      expect(
        _contrastRatio(scheme.primary, scheme.surface),
        greaterThanOrEqualTo(7.0),
        reason: 'WCAG AAA contrast failed for Gym Daylight accent ${accent.name}',
      );
    }
  });

  test('effectiveThemeProvider respects opt-in autoSwitchThemeByGym toggle', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    final garage = EquipmentProfile(
      id: 'garage',
      name: 'Garage',
      availableJson: '["barbell","dumbbell"]',
      isCustom: true,
      isActive: true,
      updatedAt: '2026-12-29T00:00:00Z',
    );
    final basement = EquipmentProfile(
      id: 'basement',
      name: 'Basement',
      availableJson: '["barbell"]',
      isCustom: true,
      isActive: false,
      updatedAt: '2026-12-29T00:00:00Z',
    );

    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        activeProfileProvider.overrideWithValue(garage),
      ],
    );
    addTearDown(container.dispose);

    // Explicitly pick System Default; autoSwitchThemeByGym starts false.
    await container.read(appPreferencesProvider.notifier).setThemeMode(AppThemeMode.system);
    await container
        .read(gymThemeOverridesProvider.notifier)
        .setPreset(garage.id, GymThemePreset.lightGymDaylight);
    await container
        .read(gymThemeOverridesProvider.notifier)
        .setPreset(basement.id, GymThemePreset.darkOled);

    var eff = container.read(effectiveThemeProvider);
    expect(eff.themeMode, AppThemeMode.system);
    expect(eff.lightPalette, AppLightTheme.standard);

    // Opt in: switches immediately to Garage's Light · Gym Daylight override.
    await container.read(appPreferencesProvider.notifier).setAutoSwitchThemeByGym(true);
    eff = container.read(effectiveThemeProvider);
    expect(eff.themeMode, AppThemeMode.light);
    expect(eff.lightPalette, AppLightTheme.gymDaylight);

    // Switching active profile switches theme automatically.
    final container2 = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        activeProfileProvider.overrideWithValue(basement),
      ],
    );
    addTearDown(container2.dispose);
    await container2
        .read(appPreferencesProvider.notifier)
        .setAutoSwitchThemeByGym(true);
    await container2
        .read(gymThemeOverridesProvider.notifier)
        .setPreset(basement.id, GymThemePreset.darkOled);
    final eff2 = container2.read(effectiveThemeProvider);
    expect(eff2.themeMode, AppThemeMode.dark);
    expect(eff2.darkPalette, AppColorTheme.blackout);
  });
}
