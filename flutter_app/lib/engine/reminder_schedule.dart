import 'dart:convert';

import '../data/db/app_database.dart';
import 'coaching_engine.dart';
import 'home_widget_snapshot.dart';

/// Canonical meal slot keys matching `MealLogs.mealSlot`.
const List<String> kReminderMealSlots = [
  'breakfast',
  'lunch',
  'dinner',
  'snack',
];

class MealSlotReminderConfig {
  final bool enabled;
  final int hour;
  final int minute;

  const MealSlotReminderConfig({
    required this.enabled,
    required this.hour,
    required this.minute,
  });

  MealSlotReminderConfig copyWith({bool? enabled, int? hour, int? minute}) =>
      MealSlotReminderConfig(
        enabled: enabled ?? this.enabled,
        hour: hour ?? this.hour,
        minute: minute ?? this.minute,
      );

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'hour': hour,
        'minute': minute,
      };

  factory MealSlotReminderConfig.fromJson(
    Map<String, dynamic> j, {
    required MealSlotReminderConfig fallback,
  }) =>
      MealSlotReminderConfig(
        enabled: (j['enabled'] as bool?) ?? fallback.enabled,
        hour: ((j['hour'] as num?)?.toInt() ?? fallback.hour).clamp(0, 23),
        minute: ((j['minute'] as num?)?.toInt() ?? fallback.minute).clamp(0, 59),
      );
}

const Map<String, MealSlotReminderConfig> kDefaultMealSlotReminders = {
  'breakfast': MealSlotReminderConfig(enabled: true, hour: 8, minute: 30),
  'lunch': MealSlotReminderConfig(enabled: true, hour: 12, minute: 30),
  'dinner': MealSlotReminderConfig(enabled: true, hour: 18, minute: 30),
  'snack': MealSlotReminderConfig(enabled: false, hour: 15, minute: 30),
};

class ReminderPreferences {
  final bool workoutRemindersEnabled;
  final int preferredWorkoutHour;
  final int preferredWorkoutMinute;
  final int workoutLeadMinutes; // 0, 15, 30, 60
  final bool skipRestDays;
  final bool skipCompletedWorkout;

  final bool mealRemindersEnabled;
  final Map<String, MealSlotReminderConfig> mealSlots;

  final bool weighInReminderEnabled;
  final int weighInHour;
  final int weighInMinute;

  final bool streakReminderEnabled;

  const ReminderPreferences({
    this.workoutRemindersEnabled = false,
    this.preferredWorkoutHour = 7,
    this.preferredWorkoutMinute = 0,
    this.workoutLeadMinutes = 30,
    this.skipRestDays = true,
    this.skipCompletedWorkout = true,
    this.mealRemindersEnabled = false,
    this.mealSlots = kDefaultMealSlotReminders,
    this.weighInReminderEnabled = false,
    this.weighInHour = 7,
    this.weighInMinute = 30,
    this.streakReminderEnabled = false,
  });

  bool get anyEnabled =>
      workoutRemindersEnabled ||
      mealRemindersEnabled ||
      weighInReminderEnabled ||
      streakReminderEnabled;
}

class ScheduledReminder {
  final int id;
  final String kind; // 'workout' | 'meal' | 'weigh_in' | 'streak'
  final String isoDate;
  final int fireAtEpochMs;
  final String title;
  final String body;
  final String action; // 'start_session' | 'open_home' | 'log_meal' | 'log_weight' | 'open_trends'
  final String? sessionId;
  final String? mealSlot;

  const ScheduledReminder({
    required this.id,
    required this.kind,
    required this.isoDate,
    required this.fireAtEpochMs,
    required this.title,
    required this.body,
    required this.action,
    this.sessionId,
    this.mealSlot,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'kind': kind,
        'isoDate': isoDate,
        'fireAtEpochMs': fireAtEpochMs,
        'title': title,
        'body': body,
        'action': action,
        if (sessionId != null) 'sessionId': sessionId,
        if (mealSlot != null) 'mealSlot': mealSlot,
      };
}

/// Pure-Dart deterministic planner that builds the next 7 days of local
/// workout, meal, weigh-in, and streak-protection reminders.
class ReminderSchedulePlanner {
  static String formatTimeLabel(int hour, int minute) {
    final h12 = hour % 12 == 0 ? 12 : hour % 12;
    final mm = minute.toString().padLeft(2, '0');
    final suffix = hour < 12 ? 'AM' : 'PM';
    return '$h12:$mm $suffix';
  }

  static String mealSlotDisplayName(String slot) => switch (slot) {
        'breakfast' => 'Breakfast',
        'lunch' => 'Lunch',
        'dinner' => 'Dinner',
        'snack' => 'Snack',
        _ => HomeWidgetSnapshot.formatMuscleLabel(slot),
      };

  /// Computes concrete future reminders across `[today .. today + 6]`.
  static List<ScheduledReminder> buildNext7Days({
    required DateTime now,
    required ReminderPreferences prefs,
    required List<WorkoutSession> sessions,
    required ConsistencySummary consistency,
    required Set<String> todayLoggedMealSlots,
    String? latestBodyweightDateIso,
    Map<String, int> sessionExerciseCounts = const {},
  }) {
    if (!prefs.anyEnabled) return const [];

    final today = DateTime(now.year, now.month, now.day);
    final todayIso = HomeWidgetSnapshot.isoDate(today);
    final out = <ScheduledReminder>[];

    // Group sessions by date
    final byDate = <String, List<WorkoutSession>>{};
    for (final s in sessions) {
      byDate.putIfAbsent(s.date, () => []).add(s);
    }

    for (var dayOffset = 0; dayOffset < 7; dayOffset++) {
      final day = today.add(Duration(days: dayOffset));
      final iso = HomeWidgetSnapshot.isoDate(day);
      final daySessions = byDate[iso] ?? const <WorkoutSession>[];

      // 1. Workout Reminder — strictly ONCE per day at Preferred Workout Time minus lead time
      if (prefs.workoutRemindersEnabled) {
        final hasCompletedOrActive = daySessions.any(
          (s) => s.status == 'completed' || s.status == 'in_progress',
        );
        final planned = daySessions
            .where((s) => s.status == 'planned')
            .firstOrNull;

        final suppressCompleted =
            prefs.skipCompletedWorkout && hasCompletedOrActive;
        final suppressRest = prefs.skipRestDays && planned == null;

        if (!suppressCompleted && !suppressRest) {
          final totalMin =
              (prefs.preferredWorkoutHour * 60 + prefs.preferredWorkoutMinute) -
                  prefs.workoutLeadMinutes;
          final clampedMin = totalMin < 0 ? 0 : totalMin;
          final fireDt = DateTime(
            day.year,
            day.month,
            day.day,
            clampedMin ~/ 60,
            clampedMin % 60,
          );
          if (fireDt.isAfter(now)) {
            final exCount = planned != null
                ? (sessionExerciseCounts[planned.id] ?? 0)
                : 0;
            final title = planned != null
                ? (prefs.workoutLeadMinutes > 0
                    ? '${planned.title} in ${prefs.workoutLeadMinutes} min'
                    : 'Time for ${planned.title}')
                : 'Time to train';
            final body = planned != null
                ? (exCount > 0
                    ? '$exCount exercises scheduled · Tap to start'
                    : 'Scheduled for ${formatTimeLabel(prefs.preferredWorkoutHour, prefs.preferredWorkoutMinute)} · Tap to start')
                : 'Open Fitness Trainer to start a workout or Quick WOD';

            out.add(
              ScheduledReminder(
                id: 1000 + dayOffset,
                kind: 'workout',
                isoDate: iso,
                fireAtEpochMs: fireDt.millisecondsSinceEpoch,
                title: title,
                body: body,
                action: planned != null ? 'start_session' : 'open_home',
                sessionId: planned?.id,
              ),
            );
          }
        }
      }

      // 2. Meal Reminders — global toggle + per-meal slot toggles & times
      if (prefs.mealRemindersEnabled) {
        for (var sIdx = 0; sIdx < kReminderMealSlots.length; sIdx++) {
          final slot = kReminderMealSlots[sIdx];
          final cfg =
              prefs.mealSlots[slot] ?? kDefaultMealSlotReminders[slot]!;
          if (!cfg.enabled) continue;
          if (iso == todayIso && todayLoggedMealSlots.contains(slot)) continue;

          final fireDt = DateTime(
            day.year,
            day.month,
            day.day,
            cfg.hour,
            cfg.minute,
          );
          if (!fireDt.isAfter(now)) continue;

          final slotLabel = mealSlotDisplayName(slot);
          out.add(
            ScheduledReminder(
              id: 2000 + dayOffset * 10 + sIdx,
              kind: 'meal',
              isoDate: iso,
              fireAtEpochMs: fireDt.millisecondsSinceEpoch,
              title: 'Log $slotLabel',
              body: 'Keep today\'s calories & protein on track',
              action: 'log_meal',
              mealSlot: slot,
            ),
          );
        }
      }

      // 3. Daily Weigh-In Reminder
      if (prefs.weighInReminderEnabled) {
        final alreadyWeighedToday =
            iso == todayIso && latestBodyweightDateIso == todayIso;
        if (!alreadyWeighedToday) {
          final fireDt = DateTime(
            day.year,
            day.month,
            day.day,
            prefs.weighInHour,
            prefs.weighInMinute,
          );
          if (fireDt.isAfter(now)) {
            out.add(
              ScheduledReminder(
                id: 3000 + dayOffset,
                kind: 'weigh_in',
                isoDate: iso,
                fireAtEpochMs: fireDt.millisecondsSinceEpoch,
                title: 'Morning Weigh-In',
                body: 'Tap to log today\'s bodyweight',
                action: 'log_weight',
              ),
            );
          }
        }
      }

      // 4. Weekly Target / Streak Protection (Sunday 6:00 PM if under target)
      if (prefs.streakReminderEnabled && day.weekday == DateTime.sunday) {
        final remaining = consistency.weeklyTarget - consistency.thisWeekCompleted;
        if (remaining > 0) {
          final fireDt = DateTime(day.year, day.month, day.day, 18, 0);
          if (fireDt.isAfter(now)) {
            out.add(
              ScheduledReminder(
                id: 4000 + dayOffset,
                kind: 'streak',
                isoDate: iso,
                fireAtEpochMs: fireDt.millisecondsSinceEpoch,
                title: 'Protect Your Weekly Target',
                body:
                    '${consistency.thisWeekCompleted}/${consistency.weeklyTarget} workouts logged this week — $remaining more to stay on target',
                action: 'open_trends',
              ),
            );
          }
        }
      }
    }

    out.sort((a, b) => a.fireAtEpochMs.compareTo(b.fireAtEpochMs));
    return out;
  }

  static String encodePayload({
    required DateTime now,
    required ReminderPreferences prefs,
    required List<ScheduledReminder> reminders,
  }) {
    return jsonEncode({
      'version': 1,
      'generatedAtEpochMs': now.millisecondsSinceEpoch,
      'skipCompletedWorkout': prefs.skipCompletedWorkout,
      'reminders': reminders.map((r) => r.toJson()).toList(),
    });
  }
}
