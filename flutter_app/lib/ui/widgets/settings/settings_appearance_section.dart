import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/settings_provider.dart';
import '../../screens/animation_prototype_screen.dart';
import '../../theme/app_theme.dart';
import 'settings_category.dart';

/// Category 5: Appearance & Accessibility — Theme/Palettes & Readability.
class SettingsAppearanceSection extends ConsumerWidget {
  const SettingsAppearanceSection({
    super.key,
    this.highlightedSectionId,
    this.sectionKeys,
  });

  final String? highlightedSectionId;
  final Map<String, GlobalKey>? sectionKeys;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(appPreferencesProvider);
    final notifier = ref.read(appPreferencesProvider.notifier);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Theme & Colors
        SettingsHighlightWrapper(
          sectionId: 'theme_colors',
          highlightedSectionId: highlightedSectionId,
          sectionKeys: sectionKeys,
          child: Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Theme & Colors',
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  Text('Theme Mode', style: Theme.of(context).textTheme.labelMedium),
                  const SizedBox(height: 6),
                  SegmentedButton<AppThemeMode>(
                    segments: [
                      for (final mode in AppThemeMode.values)
                        ButtonSegment(value: mode, label: Text(mode.label)),
                    ],
                    selected: {prefs.themeMode},
                    onSelectionChanged: (s) => notifier.setThemeMode(s.first),
                  ),
                  const SizedBox(height: 14),
                  Text('Dark Background Palette', style: Theme.of(context).textTheme.labelMedium),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final theme in AppColorTheme.values)
                        ChoiceChip(
                          label: Text(theme.label),
                          selected: prefs.colorTheme == theme,
                          onSelected: (_) => notifier.setColorTheme(theme),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text('Light Palette', style: Theme.of(context).textTheme.labelMedium),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final light in AppLightTheme.values)
                        ChoiceChip(
                          label: Text(light.label),
                          selected: prefs.lightTheme == light,
                          onSelected: (_) => notifier.setLightTheme(light),
                        ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  Text('Accent Color', style: Theme.of(context).textTheme.labelMedium),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final accent in AppAccentColor.values)
                        ChoiceChip(
                          avatar: CircleAvatar(backgroundColor: accent.color, radius: 8),
                          label: Text(accent.label),
                          selected: prefs.accentColor == accent,
                          onSelected: (_) => notifier.setAccentColor(accent),
                        ),
                    ],
                  ),
                  const Divider(height: 20),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Auto-Switch Theme by Gym'),
                    subtitle: const Text(
                      'Opt-in: override app theme when switching equipment profiles. Separate from System Default.',
                    ),
                    value: prefs.autoSwitchThemeByGym,
                    onChanged: notifier.setAutoSwitchThemeByGym,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),

        // 2. Readability & Accessibility
        SettingsHighlightWrapper(
          sectionId: 'readability_a11y',
          highlightedSectionId: highlightedSectionId,
          sectionKeys: sectionKeys,
          child: Card(
            margin: EdgeInsets.zero,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Readability & Accessibility',
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  Text('UI & Font Scale', style: Theme.of(context).textTheme.labelMedium),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final scale in AppTheme.uiScaleOptions)
                        ChoiceChip(
                          label: Text('${(scale * 100).round()}%'),
                          selected: (prefs.uiScale - scale).abs() < 0.01,
                          onSelected: (_) => notifier.setUiScale(scale),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.surfaceContainerHighest.withValues(alpha: 0.45),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Sample: 3 × 8 @ 225 ${prefs.weightUnit}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                  ),
                  const Divider(height: 20),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Status Icons (Colorblind Aid)'),
                    subtitle: const Text(
                      'Show shape icons alongside colors for MRV, fatigue, readiness, and volume indicators',
                    ),
                    value: prefs.colorblindStatusIconsEnabled,
                    onChanged: notifier.setColorblindStatusIconsEnabled,
                  ),
                  const Divider(height: 20),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.animation_outlined),
                    title: const Text('Exercise Animation Lab'),
                    subtitle: const Text(
                      'Inspect 3D ~1,200-tri Smooth meshes, shading, and side-by-side lifts',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const AnimationPrototypeScreen(),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
