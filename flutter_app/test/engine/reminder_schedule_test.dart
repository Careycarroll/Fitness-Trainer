import 'package:fitness_trainer/data/db/app_database.dart';
import 'package:fitness_trainer/engine/coaching_engine.dart';
import 'package:fitness_trainer/engine/reminder_schedule.dart';
import 'package:flutter_test/flutter_test.dart';

WorkoutSession _sess(String id, String date, String title, String status) =>
    WorkoutSession(
      id: id,
      date: date,
      title: title,
      source: 'plan',
      status: status,
      notes: '',
      updatedAt: '',
    );

void main() {
  group('ReminderSchedulePlanner.buildNext7Days', () {
    test('schedules strictly once per planned workout day with lead time', () {
      // Thursday 2027-01-01 at 06:00
      final now = DateTime(2027, 1, 1, 6, 0);
      final sessions = [
        _sess('s1', '2027-01-01', 'Upper Strength A', 'planned'),
        _sess('s2', '2027-01-01', 'Optional Mobility', 'planned'), // 2nd session same day
        _sess('s3', '2027-01-02', 'Lower Hypertrophy', 'planned'),
      ];
      final consistency = CoachingEngine.computeWeeklyConsistency(
        sessions,
        weeklyTarget: 4,
        now: now,
      );

      final list = ReminderSchedulePlanner.buildNext7Days(
        now: now,
        prefs: const ReminderPreferences(
          workoutRemindersEnabled: true,
          preferredWorkoutHour: 7,
          preferredWorkoutMinute: 0,
          workoutLeadMinutes: 30,
          skipRestDays: true,
          skipCompletedWorkout: true,
        ),
        sessions: sessions,
        consistency: consistency,
        todayLoggedMealSlots: const {},
        sessionExerciseCounts: const {'s1': 5},
      );

      // Exactly 1 reminder on Jan 1 (6:30 AM) and 1 on Jan 2 (6:30 AM); none on rest days
      expect(list.length, 2);
      expect(list[0].isoDate, '2027-01-01');
      expect(list[0].fireAtEpochMs, DateTime(2027, 1, 1, 6, 30).millisecondsSinceEpoch);
      expect(list[0].title, 'Upper Strength A in 30 min');
      expect(list[0].body, contains('5 exercises'));
      expect(list[0].sessionId, 's1');

      expect(list[1].isoDate, '2027-01-02');
      expect(list[1].fireAtEpochMs, DateTime(2027, 1, 2, 6, 30).millisecondsSinceEpoch);
    });

    test('suppresses workout reminder if today is already completed', () {
      final now = DateTime(2027, 1, 1, 6, 0);
      final sessions = [
        _sess('s1', '2027-01-01', 'Upper Strength A', 'completed'),
        _sess('s2', '2027-01-02', 'Lower Hypertrophy', 'planned'),
      ];
      final consistency = CoachingEngine.computeWeeklyConsistency(
        sessions,
        weeklyTarget: 4,
        now: now,
      );

      final list = ReminderSchedulePlanner.buildNext7Days(
        now: now,
        prefs: const ReminderPreferences(
          workoutRemindersEnabled: true,
          preferredWorkoutHour: 7,
          preferredWorkoutMinute: 0,
          workoutLeadMinutes: 0,
        ),
        sessions: sessions,
        consistency: consistency,
        todayLoggedMealSlots: const {},
      );

      expect(list.length, 1);
      expect(list.first.isoDate, '2027-01-02');
    });

    test('respects global meal toggle, per-slot toggles, and today logged suppression', () {
      final now = DateTime(2027, 1, 1, 7, 0);
      final consistency = CoachingEngine.computeWeeklyConsistency(
        const [],
        weeklyTarget: 4,
        now: now,
      );

      // Global off -> 0 meal reminders
      final offList = ReminderSchedulePlanner.buildNext7Days(
        now: now,
        prefs: const ReminderPreferences(mealRemindersEnabled: false),
        sessions: const [],
        consistency: consistency,
        todayLoggedMealSlots: const {},
      );
      expect(offList, isEmpty);

      // Global on with breakfast already logged today, snack disabled
      final onList = ReminderSchedulePlanner.buildNext7Days(
        now: now,
        prefs: const ReminderPreferences(mealRemindersEnabled: true),
        sessions: const [],
        consistency: consistency,
        todayLoggedMealSlots: const {'breakfast'},
      );
      final todayMeals = onList.where((r) => r.isoDate == '2027-01-01').toList();
      expect(todayMeals.map((r) => r.mealSlot).toList(), ['lunch', 'dinner']);
      final tomorrowMeals = onList.where((r) => r.isoDate == '2027-01-02').toList();
      expect(tomorrowMeals.map((r) => r.mealSlot).toList(), ['breakfast', 'lunch', 'dinner']);
    });

    test('weigh-in suppresses when logged today and streak fires on Sunday when under target', () {
      // Friday Jan 1, 2027 -> Sunday is Jan 3, 2027
      final now = DateTime(2027, 1, 1, 6, 0);
      final consistency = CoachingEngine.computeWeeklyConsistency(
        const [],
        weeklyTarget: 4,
        now: now,
      );

      final list = ReminderSchedulePlanner.buildNext7Days(
        now: now,
        prefs: const ReminderPreferences(
          weighInReminderEnabled: true,
          weighInHour: 7,
          weighInMinute: 30,
          streakReminderEnabled: true,
        ),
        sessions: const [],
        consistency: consistency,
        todayLoggedMealSlots: const {},
        latestBodyweightDateIso: '2027-01-01',
      );

      final weighIns = list.where((r) => r.kind == 'weigh_in').toList();
      expect(weighIns.any((r) => r.isoDate == '2027-01-01'), isFalse);
      expect(weighIns.length, 6);

      final streaks = list.where((r) => r.kind == 'streak').toList();
      expect(streaks.length, 1);
      expect(streaks.first.isoDate, '2027-01-03');
    });
  });
}
