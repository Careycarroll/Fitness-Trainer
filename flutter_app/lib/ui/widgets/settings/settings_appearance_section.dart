import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/home_widget_provider.dart';
import '../../../providers/settings_provider.dart';
import '../../../services/home_widget_service.dart';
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
                    title: const Text('HD 3D Pose & Clip Lab'),
                    subtitle: const Text(
                      'Inspect all start/end poses and full movement clips on the GPU mannequin',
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
        if (ref.read(homeWidgetServiceProvider).isSupported) ...[
          const SizedBox(height: 14),
          _AndroidHomeWidgetsCard(
            highlightedSectionId: highlightedSectionId,
            sectionKeys: sectionKeys,
          ),
        ],
      ],
    );
  }
}

class _AndroidHomeWidgetsCard extends ConsumerWidget {
  const _AndroidHomeWidgetsCard({
    this.highlightedSectionId,
    this.sectionKeys,
  });

  final String? highlightedSectionId;
  final Map<String, GlobalKey>? sectionKeys;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final service = ref.watch(homeWidgetServiceProvider);
    return SettingsHighlightWrapper(
      sectionId: 'android_home_widgets',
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
                'Android Home-Screen Widgets',
                style: Theme.of(context)
                    .textTheme
                    .titleSmall
                    ?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 6),
              Text(
                'Pin quick-launch and progress widgets directly to your Android home screen. Widgets automatically match your active theme palette.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final kind in AndroidWidgetKind.values)
                    ActionChip(
                      avatar: const Icon(Icons.widgets_outlined, size: 16),
                      label: Text('Pin ${kind.label}'),
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        await ref
                            .read(homeWidgetSyncCoordinatorProvider)
                            .flushNow();
                        final ok = await service.requestPinWidget(kind);
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              ok
                                  ? 'Requested "${kind.label}" widget pin.'
                                  : 'Add "${kind.label}" from your launcher widget picker.',
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
              const Divider(height: 24),
              Text(
                'Preview & Layout Testing',
                style: Theme.of(context).textTheme.labelMedium,
              ),
              const SizedBox(height: 6),
              Text(
                'Push realistic sample data to all 5 widgets to test resizing on tablets without modifying your workout or meal logs.',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    icon: const Icon(Icons.science_outlined, size: 18),
                    label: const Text('Push Demo Data'),
                    onPressed: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      await ref
                          .read(homeWidgetSyncCoordinatorProvider)
                          .pushDemoPreview();
                      messenger.showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Demo preview data pushed to home-screen widgets (database untouched).',
                          ),
                        ),
                      );
                    },
                  ),
                  TextButton.icon(
                    icon: const Icon(Icons.refresh, size: 18),
                    label: const Text('Restore Live Data'),
                    onPressed: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      await ref
                          .read(homeWidgetSyncCoordinatorProvider)
                          .restoreLiveSnapshot();
                      messenger.showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Restored live app data to home-screen widgets.',
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
