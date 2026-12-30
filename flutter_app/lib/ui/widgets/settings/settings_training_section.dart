import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/engine_providers.dart';
import '../../../providers/settings_provider.dart';
import '../../../services/audio_cue_service.dart';
import 'settings_category.dart';

/// Category 2: Training & Logger — 4 focused sub-cards replacing the old mega-card.
class SettingsTrainingSection extends ConsumerWidget {
  const SettingsTrainingSection({
    super.key,
    this.highlightedSectionId,
    this.sectionKeys,
  });

  final String? highlightedSectionId;
  final Map<String, GlobalKey>? sectionKeys;

  static const _dayLabels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];

  int _daysRemaining(String isoExpiry) {
    final exp = DateTime.tryParse(isoExpiry);
    if (exp == null) return 0;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final diff = exp.difference(today).inDays;
    return diff < 0 ? 0 : diff;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(appPreferencesProvider);
    final notifier = ref.read(appPreferencesProvider.notifier);
    final pd = ref.watch(plannerDefaultsProvider);
    final pdNotifier = ref.read(plannerDefaultsProvider.notifier);
    final defs = ref.watch(engineDefsProvider).valueOrNull;
    final unit = prefs.weightUnit;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Units & Bar Math
        SettingsHighlightWrapper(
          sectionId: 'units_bar_math',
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
                    'Units & Bar Math',
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Expanded(child: Text('Weight Unit')),
                      SegmentedButton<String>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(value: 'lb', label: Text('lb')),
                          ButtonSegment(value: 'kg', label: Text('kg')),
                        ],
                        selected: {prefs.weightUnit},
                        onSelectionChanged: (s) => notifier.setWeightUnit(s.first),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Expanded(child: Text('Distance Unit')),
                      SegmentedButton<String>(
                        showSelectedIcon: false,
                        segments: const [
                          ButtonSegment(value: 'mi', label: Text('mi')),
                          ButtonSegment(value: 'km', label: Text('km')),
                        ],
                        selected: {prefs.distanceUnit},
                        onSelectionChanged: (s) => notifier.setDistanceUnit(s.first),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Expanded(child: Text('Default Rest Timer')),
                      IconButton.outlined(
                        visualDensity: VisualDensity.compact,
                        onPressed: () => notifier.setDefaultRestSec(prefs.defaultRestSec - 15),
                        icon: const Icon(Icons.remove, size: 18),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text(
                          '${prefs.defaultRestSec}s',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      IconButton.outlined(
                        visualDensity: VisualDensity.compact,
                        onPressed: () => notifier.setDefaultRestSec(prefs.defaultRestSec + 15),
                        icon: const Icon(Icons.add, size: 18),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Expanded(child: Text('Target RIR')),
                      IconButton.outlined(
                        visualDensity: VisualDensity.compact,
                        onPressed: () => notifier.setDefaultRir(prefs.defaultRir - 0.5),
                        icon: const Icon(Icons.remove, size: 18),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        child: Text(
                          prefs.defaultRir.toStringAsFixed(1),
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      IconButton.outlined(
                        visualDensity: VisualDensity.compact,
                        onPressed: () => notifier.setDefaultRir(prefs.defaultRir + 0.5),
                        icon: const Icon(Icons.add, size: 18),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text('Plate Increment', style: Theme.of(context).textTheme.labelMedium),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: unit == 'kg'
                        ? [
                            for (final v in const [1.25, 2.5, 5.0])
                              ChoiceChip(
                                label: Text('$v kg'),
                                selected: prefs.plateIncrementKg == v,
                                onSelected: (_) => notifier.setPlateIncrementKg(v),
                              ),
                          ]
                        : [
                            for (final v in const [2.5, 5.0, 10.0])
                              ChoiceChip(
                                label: Text('$v lb'),
                                selected: prefs.plateIncrementLb == v,
                                onSelected: (_) => notifier.setPlateIncrementLb(v),
                              ),
                          ],
                  ),
                  const SizedBox(height: 10),
                  Text('Barbell Weight', style: Theme.of(context).textTheme.labelMedium),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: unit == 'kg'
                        ? [
                            for (final v in const [20.0, 15.0])
                              ChoiceChip(
                                label: Text('${v.round()} kg'),
                                selected: prefs.barWeightKg == v,
                                onSelected: (_) => notifier.setBarWeightKg(v),
                              ),
                          ]
                        : [
                            for (final v in const [45.0, 35.0])
                              ChoiceChip(
                                label: Text('${v.round()} lb'),
                                selected: prefs.barWeightLb == v,
                                onSelected: (_) => notifier.setBarWeightLb(v),
                              ),
                          ],
                  ),
                  const SizedBox(height: 10),
                  Text('Drop-Set Reduction', style: Theme.of(context).textTheme.labelMedium),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final pct in const [15, 20, 25])
                        ChoiceChip(
                          label: Text('$pct%'),
                          selected: prefs.dropSetPct == pct,
                          onSelected: (_) => notifier.setDropSetPct(pct),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),

        // 2. Timers & Audio Cues
        SettingsHighlightWrapper(
          sectionId: 'timers_audio',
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
                    'Timers & Audio Cues',
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Timer Voiceover (TTS)'),
                    subtitle: const Text('Announces exercises & 5-second countdowns'),
                    value: prefs.timerVoiceEnabled,
                    onChanged: notifier.setTimerVoiceEnabled,
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Timer Buzzer / Haptic Alert'),
                    value: prefs.timerBuzzerEnabled,
                    onChanged: notifier.setTimerBuzzerEnabled,
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Timer Notifications'),
                    subtitle: const Text('Lock-screen countdown & completion alerts'),
                    value: prefs.timerNotificationsEnabled,
                    onChanged: (enabled) async {
                      await notifier.setTimerNotificationsEnabled(enabled);
                      if (enabled) {
                        await ref.read(audioCueServiceProvider).requestNotificationPermission();
                      }
                    },
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Visual Screen-Edge Pulse'),
                    subtitle: const Text('Flash screen edges when rest or WOD timers finish'),
                    value: prefs.timerVisualPulseEnabled,
                    onChanged: notifier.setTimerVisualPulseEnabled,
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Auto-Complete Timed Sets'),
                    subtitle: const Text(
                      'Check off interval & timed sets automatically when the work timer finishes',
                    ),
                    value: prefs.autoCompleteTimedSets,
                    onChanged: notifier.setAutoCompleteTimedSets,
                  ),
                  const Divider(height: 16),
                  Text('WOD Prep Countdown', style: Theme.of(context).textTheme.labelMedium),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final sec in const [0, 3, 5, 10])
                        ChoiceChip(
                          label: Text(sec == 0 ? 'Off' : '${sec}s'),
                          selected: prefs.wodPrepSec == sec,
                          onSelected: (_) => notifier.setWodPrepSec(sec),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),

        // 3. Logger HUD & Ergonomics
        SettingsHighlightWrapper(
          sectionId: 'logger_hud',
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
                    'Logger HUD & Ergonomics',
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Keep Screen Awake (Workouts)'),
                    subtitle: const Text('Prevents display sleep while logging sets'),
                    value: prefs.keepScreenOn,
                    onChanged: notifier.setKeepScreenOn,
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Haptic Feedback'),
                    subtitle: const Text('Tactile taps on steppers, set completions & PRs'),
                    value: prefs.hapticsEnabled,
                    onChanged: notifier.setHapticsEnabled,
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Volume-Down Completes Set (Android)'),
                    subtitle: const Text('Press hardware Volume Down to check off focused set'),
                    value: prefs.volumeKeyCompleteEnabled,
                    onChanged: notifier.setVolumeKeyCompleteEnabled,
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Wallboard 1-Tap RIR Strip'),
                    subtitle: const Text('Show quick 0–4+ RIR pills on Wallboard view'),
                    value: prefs.showWallboardRirStrip,
                    onChanged: notifier.setShowWallboardRirStrip,
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Gym Gesture Shortcuts (Focus & Wallboard)'),
                    subtitle: const Text(
                      'Swipe left/right to switch sets, double-tap card to complete set',
                    ),
                    value: prefs.gestureShortcutsEnabled,
                    onChanged: notifier.setGestureShortcutsEnabled,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),

        // 4. Joint Safety & Planner Defaults
        SettingsHighlightWrapper(
          sectionId: 'joint_safety_planner',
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
                    'Joint Safety & Planner Defaults',
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 10),
                  Text('Avoid Joints', style: Theme.of(context).textTheme.labelMedium),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final joint in kCanonicalJoints)
                        FilterChip(
                          label: Text(joint.replaceAll('_', ' ')),
                          selected: prefs.avoidJoints.contains(joint),
                          onSelected: (_) => notifier.toggleAvoidJoint(joint),
                        ),
                    ],
                  ),
                  if (prefs.timedAvoidJoints.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Active Timed Twinge Flags',
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            color: const Color(0xFFD29922),
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final entry in prefs.timedAvoidJoints.entries)
                          InputChip(
                            avatar: const Icon(
                              Icons.healing_outlined,
                              size: 16,
                              color: Color(0xFFD29922),
                            ),
                            label: Text(
                              '${entry.key.replaceAll('_', ' ')} (${_daysRemaining(entry.value)}d left)',
                            ),
                            onDeleted: () => notifier.clearJointTwinge(entry.key),
                          ),
                      ],
                    ),
                  ],
                  const Divider(height: 24),
                  Text(
                    'Planner Defaults',
                    style: Theme.of(context)
                        .textTheme
                        .labelLarge
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 10),
                  if (defs != null && defs.styles.isNotEmpty) ...[
                    DropdownButtonFormField<String>(
                      key: ValueKey('planner_style_${pd.styleId}'),
                      initialValue: defs.styles.any((s) => s.id == pd.styleId)
                          ? pd.styleId
                          : defs.styles.first.id,
                      decoration: const InputDecoration(
                        labelText: 'Default Training Style',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: defs.styles
                          .map((s) => DropdownMenuItem(value: s.id, child: Text(s.name)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) pdNotifier.update(pd.copyWith(styleId: v));
                      },
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String?>(
                      key: ValueKey('planner_split_${pd.splitId}'),
                      initialValue: pd.splitId,
                      decoration: const InputDecoration(
                        labelText: 'Default Split',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: [
                        const DropdownMenuItem<String?>(value: null, child: Text('Auto')),
                        ...defs.splits.map(
                          (s) => DropdownMenuItem<String?>(value: s.id, child: Text(s.name)),
                        ),
                      ],
                      onChanged: (v) => pdNotifier.update(
                        v == null ? pd.copyWith(clearSplit: true) : pd.copyWith(splitId: v),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  Text('Days / Week: ${pd.daysPerWeek}', style: Theme.of(context).textTheme.labelMedium),
                  const SizedBox(height: 4),
                  SegmentedButton<int>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: 2, label: Text('2')),
                      ButtonSegment(value: 3, label: Text('3')),
                      ButtonSegment(value: 4, label: Text('4')),
                      ButtonSegment(value: 5, label: Text('5')),
                      ButtonSegment(value: 6, label: Text('6')),
                    ],
                    selected: {pd.daysPerWeek.clamp(2, 6)},
                    onSelectionChanged: (s) => pdNotifier.update(pd.copyWith(daysPerWeek: s.first)),
                  ),
                  const SizedBox(height: 10),
                  Text('Preferred Days', style: Theme.of(context).textTheme.labelMedium),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      for (var i = 1; i <= 7; i++)
                        FilterChip(
                          label: Text(_dayLabels[i - 1]),
                          selected: pd.availableDays.contains(i),
                          onSelected: (sel) {
                            final next = List<int>.from(pd.availableDays);
                            if (sel && !next.contains(i)) {
                              next.add(i);
                              next.sort();
                            } else if (!sel && next.length > 1) {
                              next.remove(i);
                            }
                            pdNotifier.update(pd.copyWith(availableDays: next));
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text('Block Length', style: Theme.of(context).textTheme.labelMedium),
                  const SizedBox(height: 4),
                  SegmentedButton<int>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: 4, label: Text('4 wk')),
                      ButtonSegment(value: 6, label: Text('6 wk')),
                      ButtonSegment(value: 8, label: Text('8 wk')),
                    ],
                    selected: {const [4, 6, 8].contains(pd.blockWeeks) ? pd.blockWeeks : 4},
                    onSelectionChanged: (s) => pdNotifier.update(pd.copyWith(blockWeeks: s.first)),
                  ),
                  const SizedBox(height: 10),
                  Text('Skill Level', style: Theme.of(context).textTheme.labelMedium),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      ChoiceChip(
                        label: const Text('Beginner'),
                        selected: pd.skillLevel == 1,
                        onSelected: (_) => pdNotifier.update(pd.copyWith(skillLevel: 1)),
                      ),
                      ChoiceChip(
                        label: const Text('Intermediate'),
                        selected: pd.skillLevel == 2,
                        onSelected: (_) => pdNotifier.update(pd.copyWith(skillLevel: 2)),
                      ),
                      ChoiceChip(
                        label: const Text('Advanced'),
                        selected: pd.skillLevel == 3,
                        onSelected: (_) => pdNotifier.update(pd.copyWith(skillLevel: 3)),
                      ),
                    ],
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
