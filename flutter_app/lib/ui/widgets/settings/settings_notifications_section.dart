import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../engine/reminder_schedule.dart';
import '../../../providers/reminder_provider.dart';
import '../../../providers/settings_provider.dart';
import '../../../services/audio_cue_service.dart';
import '../../../services/reminder_service.dart';
import 'settings_category.dart';

/// Category 3: Notifications, Timers & Haptics — workout & meal reminders,
/// habit nudges, global rest timer, audio cues, and tactile haptics.
class SettingsNotificationsSection extends ConsumerWidget {
  const SettingsNotificationsSection({
    super.key,
    this.highlightedSectionId,
    this.sectionKeys,
  });

  final String? highlightedSectionId;
  final Map<String, GlobalKey>? sectionKeys;

  Future<bool> _ensureNotificationPermission(
    BuildContext context,
    WidgetRef ref, {
    bool showDeniedSnackBar = true,
  }) async {
    final granted =
        await ref.read(audioCueServiceProvider).requestNotificationPermission();
    if (!granted && showDeniedSnackBar && context.mounted) {
      final reminderSvc = ref.read(reminderServiceProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
            'Enable notifications in system settings so reminders can appear.',
          ),
          action: reminderSvc.isSupported
              ? SnackBarAction(
                  label: 'Open Settings',
                  onPressed: reminderSvc.openNotificationSettings,
                )
              : null,
        ),
      );
    }
    return granted;
  }

  Future<TimeOfDay?> _pickTime(BuildContext context, int hour, int minute) {
    return showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: hour, minute: minute),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(appPreferencesProvider);
    final notifier = ref.read(appPreferencesProvider.notifier);
    final reminderSvc = ref.watch(reminderServiceProvider);
    final scheme = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Workout Reminder (Once a day at Preferred Workout Time)
        SettingsHighlightWrapper(
          sectionId: 'workout_reminders',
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
                    'Workout Reminder',
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Daily Workout Reminder'),
                    subtitle: const Text(
                      'Once-a-day nudge anchored to your preferred workout time',
                    ),
                    value: prefs.workoutRemindersEnabled,
                    onChanged: (enabled) async {
                      await notifier.setWorkoutRemindersEnabled(enabled);
                      if (enabled && context.mounted) {
                        await _ensureNotificationPermission(context, ref);
                      }
                    },
                  ),
                  if (prefs.workoutRemindersEnabled) ...[
                    const Divider(height: 1),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Preferred Workout Time'),
                      subtitle: const Text(
                        'Fires at most once per day so you aren\'t pinged randomly',
                      ),
                      trailing: OutlinedButton.icon(
                        icon: const Icon(Icons.schedule, size: 16),
                        label: Text(
                          ReminderSchedulePlanner.formatTimeLabel(
                            prefs.preferredWorkoutHour,
                            prefs.preferredWorkoutMinute,
                          ),
                        ),
                        onPressed: () async {
                          final picked = await _pickTime(
                            context,
                            prefs.preferredWorkoutHour,
                            prefs.preferredWorkoutMinute,
                          );
                          if (picked != null) {
                            await notifier.setPreferredWorkoutTime(
                              picked.hour,
                              picked.minute,
                            );
                          }
                        },
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Reminder Lead Time',
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final mins in const [0, 15, 30, 60])
                          ChoiceChip(
                            label: Text(
                              mins == 0
                                  ? 'At time'
                                  : mins == 60
                                      ? '1 hr before'
                                      : '$mins min before',
                            ),
                            selected: prefs.workoutLeadMinutes == mins,
                            onSelected: (_) =>
                                notifier.setWorkoutLeadMinutes(mins),
                          ),
                      ],
                    ),
                    const Divider(height: 16),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Planned Training Days Only'),
                      subtitle: const Text('Stay silent on rest days'),
                      value: prefs.reminderSkipRestDays,
                      onChanged: notifier.setReminderSkipRestDays,
                    ),
                    const Divider(height: 1),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Skip if Already Logged'),
                      subtitle: const Text(
                        'Suppress automatically when today\'s workout is completed or in progress',
                      ),
                      value: prefs.reminderSkipCompleted,
                      onChanged: notifier.setReminderSkipCompleted,
                    ),
                  ],
                  if (reminderSvc.isSupported) ...[
                    const Divider(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        OutlinedButton.icon(
                          icon: const Icon(
                            Icons.notifications_active_outlined,
                            size: 18,
                          ),
                          label: const Text('Send Test Reminder'),
                          onPressed: () async {
                            final messenger = ScaffoldMessenger.of(context);
                            await _ensureNotificationPermission(
                              context,
                              ref,
                              showDeniedSnackBar: false,
                            );
                            await ref
                                .read(reminderSyncCoordinatorProvider)
                                .flushNow();
                            final ok = await reminderSvc.sendTestReminder();
                            messenger.showSnackBar(
                              SnackBar(
                                content: Text(
                                  ok
                                      ? 'Test reminder sent.'
                                      : 'Notifications are disabled — enable them in system settings.',
                                ),
                                action: ok
                                    ? null
                                    : SnackBarAction(
                                        label: 'Open Settings',
                                        onPressed:
                                            reminderSvc.openNotificationSettings,
                                      ),
                              ),
                            );
                          },
                        ),
                        TextButton.icon(
                          icon: const Icon(Icons.open_in_new, size: 16),
                          label: const Text('System Notification Settings'),
                          onPressed: reminderSvc.openNotificationSettings,
                        ),
                      ],
                    ),
                  ] else ...[
                    const SizedBox(height: 4),
                    Text(
                      'Scheduled local reminder delivery is active on Android and macOS devices; preferences sync across devices.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),

        // 2. Meal Logging Reminders (Global toggle + Per-meal slots)
        SettingsHighlightWrapper(
          sectionId: 'meal_reminders',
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
                    'Meal Logging Reminders',
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Meal Reminders'),
                    subtitle: const Text(
                      'Global toggle — automatically skips any meal slot already logged today',
                    ),
                    value: prefs.mealRemindersEnabled,
                    onChanged: (enabled) async {
                      await notifier.setMealRemindersEnabled(enabled);
                      if (enabled && context.mounted) {
                        await _ensureNotificationPermission(context, ref);
                      }
                    },
                  ),
                  if (prefs.mealRemindersEnabled) ...[
                    const Divider(height: 1),
                    for (var i = 0; i < kReminderMealSlots.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      () {
                        final slot = kReminderMealSlots[i];
                        final cfg = prefs.mealSlotReminders[slot] ??
                            kDefaultMealSlotReminders[slot]!;
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            ReminderSchedulePlanner.mealSlotDisplayName(slot),
                          ),
                          subtitle: Text(
                            cfg.enabled
                                ? 'Reminds at ${ReminderSchedulePlanner.formatTimeLabel(cfg.hour, cfg.minute)}'
                                : 'Off',
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (cfg.enabled)
                                TextButton(
                                  onPressed: () async {
                                    final picked = await _pickTime(
                                      context,
                                      cfg.hour,
                                      cfg.minute,
                                    );
                                    if (picked != null) {
                                      await notifier.setMealSlotReminder(
                                        slot,
                                        hour: picked.hour,
                                        minute: picked.minute,
                                      );
                                    }
                                  },
                                  child: Text(
                                    ReminderSchedulePlanner.formatTimeLabel(
                                      cfg.hour,
                                      cfg.minute,
                                    ),
                                  ),
                                ),
                              Switch(
                                value: cfg.enabled,
                                onChanged: (val) => notifier.setMealSlotReminder(
                                  slot,
                                  enabled: val,
                                ),
                              ),
                            ],
                          ),
                        );
                      }(),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),

        // 3. Habit & Weekly Nudges
        SettingsHighlightWrapper(
          sectionId: 'habit_nudges',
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
                    'Habit & Weekly Nudges',
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Daily Weigh-In Reminder'),
                    subtitle: Text(
                      prefs.weighInReminderEnabled
                          ? 'Reminds at ${ReminderSchedulePlanner.formatTimeLabel(prefs.weighInHour, prefs.weighInMinute)} if not logged yet'
                          : 'Optional morning reminder to log bodyweight',
                    ),
                    value: prefs.weighInReminderEnabled,
                    onChanged: (enabled) async {
                      await notifier.setWeighInReminderEnabled(enabled);
                      if (enabled && context.mounted) {
                        await _ensureNotificationPermission(context, ref);
                      }
                    },
                  ),
                  if (prefs.weighInReminderEnabled)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.schedule, size: 16),
                          label: Text(
                            'Weigh-in time: ${ReminderSchedulePlanner.formatTimeLabel(prefs.weighInHour, prefs.weighInMinute)}',
                          ),
                          onPressed: () async {
                            final picked = await _pickTime(
                              context,
                              prefs.weighInHour,
                              prefs.weighInMinute,
                            );
                            if (picked != null) {
                              await notifier.setWeighInTime(
                                picked.hour,
                                picked.minute,
                              );
                            }
                          },
                        ),
                      ),
                    ),
                  const Divider(height: 1),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Weekly Target / Streak Protection'),
                    subtitle: const Text(
                      'Sunday evening nudge if you still need sessions to hit your weekly target',
                    ),
                    value: prefs.streakReminderEnabled,
                    onChanged: (enabled) async {
                      await notifier.setStreakReminderEnabled(enabled);
                      if (enabled && context.mounted) {
                        await _ensureNotificationPermission(context, ref);
                      }
                    },
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Weekly Digest Notification'),
                    subtitle: const Text(
                      'Show a local summary alert when a new training week wraps up',
                    ),
                    value: prefs.weeklyDigestNotificationsEnabled,
                    onChanged: notifier.setWeeklyDigestNotificationsEnabled,
                  ),
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),

        // 4. Global Timer & Audio Cues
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
                    'Global Timer & Audio Cues',
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Expanded(child: Text('Default Rest Timer')),
                      IconButton.outlined(
                        visualDensity: VisualDensity.compact,
                        onPressed: () =>
                            notifier.setDefaultRestSec(prefs.defaultRestSec - 15),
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
                        onPressed: () =>
                            notifier.setDefaultRestSec(prefs.defaultRestSec + 15),
                        icon: const Icon(Icons.add, size: 18),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'WOD Prep Countdown',
                    style: Theme.of(context).textTheme.labelMedium,
                  ),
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
                  const Divider(height: 16),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Timer Voiceover (TTS)'),
                    subtitle: const Text(
                      'Announces exercises & 5-second countdowns',
                    ),
                    value: prefs.timerVoiceEnabled,
                    onChanged: notifier.setTimerVoiceEnabled,
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Timer Notifications'),
                    subtitle: const Text(
                      'Lock-screen countdown & completion alerts',
                    ),
                    value: prefs.timerNotificationsEnabled,
                    onChanged: (enabled) async {
                      await notifier.setTimerNotificationsEnabled(enabled);
                      if (enabled && context.mounted) {
                        await _ensureNotificationPermission(context, ref);
                      }
                    },
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Visual Screen-Edge Pulse'),
                    subtitle: const Text(
                      'Flash screen edges when rest or WOD timers finish',
                    ),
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
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 14),

        // 5. Haptics & Alerts
        SettingsHighlightWrapper(
          sectionId: 'haptics_alerts',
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
                    'Haptics & Alerts',
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Haptic Feedback'),
                    subtitle: const Text(
                      'Tactile taps on steppers, set completions & PRs',
                    ),
                    value: prefs.hapticsEnabled,
                    onChanged: notifier.setHapticsEnabled,
                  ),
                  const Divider(height: 1),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Timer Buzzer / Haptic Alert'),
                    subtitle: const Text(
                      'Beep and vibrate when rest or interval timers end',
                    ),
                    value: prefs.timerBuzzerEnabled,
                    onChanged: notifier.setTimerBuzzerEnabled,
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
