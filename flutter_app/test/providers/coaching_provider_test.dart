import 'package:drift/native.dart';
import 'package:fitness_trainer/data/db/app_database.dart';
import 'package:fitness_trainer/providers/app_providers.dart';
import 'package:fitness_trainer/providers/coaching_provider.dart';
import 'package:fitness_trainer/providers/feature_providers.dart';
import 'package:fitness_trainer/providers/session_providers.dart';
import 'package:fitness_trainer/providers/settings_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('lift_e1rm goal auto-achieves once known 1RM crosses target and returns once', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        recentSessionsProvider.overrideWith((_) => Stream.value(const [])),
        bodyMetricsProvider.overrideWith((_) => Stream.value(const [])),
        completedSetsWithDateProvider.overrideWith((_) => Stream.value(const [])),
      ],
    );
    addTearDown(container.dispose);

    final notifier = container.read(trainingGoalsProvider.notifier);
    await notifier.addGoal(
      title: '100 kg Bench',
      type: 'lift_e1rm',
      exerciseId: 'barbell-bench-press',
      targetValue: 100,
      unit: 'kg',
    );

    final firstCheck = await notifier.evaluateAndMarkAchievedGoals();
    expect(firstCheck, isEmpty);
    expect(container.read(trainingGoalsProvider).single.isAchieved, isFalse);

    await container.read(knownMaxesProvider.notifier).setKnownMax(
          'barbell-bench-press',
          105.0,
        );

    final crossed = await notifier.evaluateAndMarkAchievedGoals();
    expect(crossed.length, 1);
    expect(crossed.single.title, '100 kg Bench');
    expect(container.read(trainingGoalsProvider).single.isAchieved, isTrue);

    // Subsequent evaluations do not re-emit already achieved goals.
    final secondCheck = await notifier.evaluateAndMarkAchievedGoals();
    expect(secondCheck, isEmpty);
  });

  test('archiving a mesocycle report persists to mesocycle_reports_v1', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        recentSessionsProvider.overrideWith((_) => Stream.value(const [])),
        completedSetsWithDateProvider.overrideWith((_) => Stream.value(const [])),
        exercisesProvider.overrideWith((_) async => const {}),
      ],
    );
    addTearDown(container.dispose);

    final report = await container.read(mesocycleReportsProvider.notifier).archiveBlock(
          title: 'Hypertrophy Block',
          weeks: 4,
          startDate: '2026-12-01',
          endDate: '2026-12-28',
        );

    expect(report.title, 'Hypertrophy Block');
    expect(container.read(mesocycleReportsProvider).length, 1);

    final raw = await container.read(dataRepositoryProvider).getSetting(
          MesocycleReportsNotifier.storageKey,
        );
    expect(raw, contains('Hypertrophy Block'));
  });
}
