import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/settings_provider.dart';
import '../../theme/app_theme.dart';
import '../guide/guide_glossary_sheet.dart';
import 'byok_ai_settings_card.dart';
import 'settings_data_tab.dart';

class SettingsPreferencesTab extends ConsumerWidget {
  const SettingsPreferencesTab({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(appPreferencesProvider);
    final notifier = ref.read(appPreferencesProvider.notifier);
    final isWide = MediaQuery.sizeOf(context).width >= 840;

    final appearanceColumn = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _PrefSectionTitle('Units'),
        Row(
          children: [
            Expanded(
              child: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'lb', label: Text('lb')),
                  ButtonSegment(value: 'kg', label: Text('kg')),
                ],
                selected: {prefs.weightUnit},
                onSelectionChanged: (s) => notifier.setWeightUnit(s.first),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'mi', label: Text('mi')),
                  ButtonSegment(value: 'km', label: Text('km')),
                ],
                selected: {prefs.distanceUnit},
                onSelectionChanged: (s) => notifier.setDistanceUnit(s.first),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        const _PrefSectionTitle('Theme Mode'),
        SegmentedButton<AppThemeMode>(
          segments: [
            for (final mode in AppThemeMode.values)
              ButtonSegment(value: mode, label: Text(mode.label)),
          ],
          selected: {prefs.themeMode},
          onSelectionChanged: (s) => notifier.setThemeMode(s.first),
        ),
        const SizedBox(height: 20),
        const _PrefSectionTitle('Dark Background Palette'),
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
        const SizedBox(height: 20),
        const _PrefSectionTitle('Light Palette'),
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
        const SizedBox(height: 20),
        const _PrefSectionTitle('Accent Color'),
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
        const SizedBox(height: 20),
        const _PrefSectionTitle('UI & Font Scale'),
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
        const SizedBox(height: 8),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Text(
              'Sample: 3 × 8 @ 225 ${prefs.weightUnit}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
        ),
        const SizedBox(height: 20),
        const _PrefSectionTitle('Accessibility'),
        Card(
          child: Column(
            children: [
              SwitchListTile(
                title: const Text('Auto-Switch Theme by Gym'),
                subtitle: const Text(
                  'Opt-in: override app theme when switching equipment profiles. Separate from System Default.',
                ),
                value: prefs.autoSwitchThemeByGym,
                onChanged: notifier.setAutoSwitchThemeByGym,
              ),
              const Divider(height: 1),
              SwitchListTile(
                title: const Text('Status Icons (Colorblind Aid)'),
                subtitle: const Text(
                  'Show shape icons alongside colors for MRV, fatigue, readiness, and volume indicators',
                ),
                value: prefs.colorblindStatusIconsEnabled,
                onChanged: notifier.setColorblindStatusIconsEnabled,
              ),
            ],
          ),
        ),
        const SizedBox(height: 20),
        const _PrefSectionTitle('Gym Ergonomics & Gestures'),
        Card(
          child: SwitchListTile(
            title: const Text('Gym Gesture Shortcuts (Focus & Wallboard)'),
            subtitle: const Text(
              'Swipe left/right to switch sets, double-tap card to complete set',
            ),
            value: prefs.gestureShortcutsEnabled,
            onChanged: notifier.setGestureShortcutsEnabled,
          ),
        ),
        const SizedBox(height: 20),
        const _PrefSectionTitle('Weekly Digest & Coaching'),
        Card(
          child: SwitchListTile(
            title: const Text('Weekly Digest Notification'),
            subtitle: const Text(
              'Show a local summary alert when a new training week wraps up',
            ),
            value: prefs.weeklyDigestNotificationsEnabled,
            onChanged: notifier.setWeeklyDigestNotificationsEnabled,
          ),
        ),
        const SizedBox(height: 20),
        const _PrefSectionTitle('AI Coach (Optional BYOK)'),
        const ByokAiSettingsCard(),
        const SizedBox(height: 20),
        const _PrefSectionTitle('Guide & Reference'),
        Card(
          child: ListTile(
            leading: const Icon(Icons.menu_book_outlined),
            title: const Text('Training Guide & Glossary'),
            subtitle: const Text('RIR, e1RM, MV/MEV/MAV/MRV, patterns, WODs & sync'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => showGuideGlossarySheet(context),
          ),
        ),
      ],
    );

    const backupColumn = SettingsDataSection();

    if (isWide) {
      return Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1160),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: appearanceColumn),
                  const SizedBox(width: 20),
                  const Expanded(child: backupColumn),
                ],
              ),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        appearanceColumn,
        const SizedBox(height: 24),
        backupColumn,
      ],
    );
  }
}

class _PrefSectionTitle extends StatelessWidget {
  const _PrefSectionTitle(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        text,
        style: Theme.of(context).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
      ),
    );
  }
}
