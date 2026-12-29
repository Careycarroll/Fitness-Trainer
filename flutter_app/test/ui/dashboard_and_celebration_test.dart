import 'package:drift/native.dart';
import 'package:fitness_trainer/data/db/app_database.dart';
import 'package:fitness_trainer/data/repositories/drift_data_repository.dart';
import 'package:fitness_trainer/engine/coaching_engine.dart';
import 'package:fitness_trainer/engine/workout_replay.dart';
import 'package:fitness_trainer/providers/app_providers.dart';
import 'package:fitness_trainer/providers/coaching_provider.dart';
import 'package:fitness_trainer/providers/feature_providers.dart';
import 'package:fitness_trainer/providers/session_providers.dart';
import 'package:fitness_trainer/providers/settings_provider.dart';
import 'package:fitness_trainer/ui/widgets/dashboard/today_macros_card.dart';
import 'package:fitness_trainer/ui/widgets/dashboard/weekly_consistency_card.dart';
import 'package:fitness_trainer/ui/widgets/logger/post_workout_replay_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('WeeklyConsistencyCard renders ring ratio and adherent-week streak', (tester) async {
    final summary = ConsistencySummary(
      thisWeekCompleted: 3,
      weeklyTarget: 4,
      adherentWeekStreak: 5,
      totalAdherentWeeksLast8: 6,
      last8Weeks: List.generate(
        8,
        (i) => WeekConsistencyBucket(
          weekStartIso: '2026-11-0${i + 1}',
          completedCount: i >= 2 ? 4 : 2,
          targetCount: 4,
          isAdherent: i >= 2,
        ),
      ),
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: Scaffold(
            body: WeeklyConsistencyCard(summaryOverride: summary),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('3/4'), findsOneWidget);
    expect(find.text('5 adherent weeks'), findsOneWidget);
    expect(find.text('6 / 8 weeks on target'), findsOneWidget);
  });

  testWidgets('TodayMacrosCard toggles collapsed and expanded states cleanly', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = DriftDataRepository(db);
    final todayIso = formatIsoDate(DateTime.now());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          appPreferencesProvider.overrideWith((_) => AppPreferencesNotifier(repo)),
          mealsByDateProvider(todayIso).overrideWith((_) => Stream.value(const [])),
          todayMacroTargetsProvider.overrideWith(
            (_) async => (cal: 2400, p: 180, c: 250, f: 70),
          ),
        ],
        child: const MaterialApp(
          home: Scaffold(
            body: TodayMacrosCard(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining("Today's Macros"), findsOneWidget);
    expect(find.text('Log Meal'), findsOneWidget);

    await tester.tap(find.textContaining("Today's Macros"));
    await tester.pumpAndSettle();
    expect(find.text('Log Meal'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('PostWorkoutReplayDialog shows celebration banner only when PRs or achievedGoals exist', (tester) async {
    const emptyReplay = WorkoutReplayData(
      sessionId: 's1',
      title: 'Push Day',
      date: '2026-12-29',
      completedSets: 6,
      effectiveSets: 6,
      totalReps: 48,
      totalTonnageDisplay: 5000,
      unit: 'lb',
      prs: [],
      topExercises: [],
      muscleDeltas: [],
      weeklyCompletedCount: 2,
      currentStreakWeeks: 1,
    );

    const achieved = [
      TrainingGoal(
        id: 'g1',
        title: '225 lb Bench',
        type: 'lift_e1rm',
        targetValue: 225,
        currentValue: 225,
        unit: 'lb',
        achievedAtIso: '2026-12-29T12:00:00Z',
        createdAtIso: '2026-12-01T12:00:00Z',
      ),
    ];

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (ctx) => Column(
              children: [
                ElevatedButton(
                  onPressed: () => showPostWorkoutReplay(ctx, data: emptyReplay),
                  child: const Text('Open Plain'),
                ),
                ElevatedButton(
                  onPressed: () => showPostWorkoutReplay(
                    ctx,
                    data: emptyReplay,
                    achievedGoals: achieved,
                  ),
                  child: const Text('Open Milestone'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open Plain'));
    await tester.pumpAndSettle();
    expect(find.text('New Milestone Unlocked!'), findsNothing);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open Milestone'));
    await tester.pumpAndSettle();
    expect(find.text('New Milestone Unlocked!'), findsOneWidget);
    expect(find.text('225 lb Bench'), findsOneWidget);
  });
}
