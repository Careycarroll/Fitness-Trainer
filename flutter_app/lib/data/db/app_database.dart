import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'tables.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    WorkoutSessions,
    WorkoutBlocks,
    LoggedSets,
    EquipmentProfiles,
    UserSettings,
    WorkoutTemplates,
    BodyMetrics,
    MealLogs,
    CustomExercises,
    ExerciseGymSetups,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? executor])
      : super(executor ?? driftDatabase(name: 'fitness_trainer'));

  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (m) async {
          await m.createAll();
        },
        onUpgrade: (m, from, to) async {
          if (from < 2) {
            await m.createTable(customExercises);
          }
          if (from < 3) {
            // Pre-FK orphan cleanup so legacy DBs never fail FK enforcement.
            await customStatement(
              'DELETE FROM workout_blocks WHERE session_id NOT IN (SELECT id FROM workout_sessions)',
            );
            await customStatement(
              'DELETE FROM logged_sets WHERE session_id NOT IN (SELECT id FROM workout_sessions) '
              'OR block_id NOT IN (SELECT id FROM workout_blocks)',
            );

            await m.addColumn(workoutSessions, workoutSessions.updatedAt);
            await m.addColumn(workoutSessions, workoutSessions.deviceId);
            await m.addColumn(bodyMetrics, bodyMetrics.updatedAt);
            await m.addColumn(bodyMetrics, bodyMetrics.deviceId);
            await m.addColumn(mealLogs, mealLogs.updatedAt);
            await m.addColumn(mealLogs, mealLogs.deviceId);
            if (from >= 2) {
              await m.addColumn(customExercises, customExercises.fatigueCost);
              await m.addColumn(customExercises, customExercises.loadType);
              await m.addColumn(customExercises, customExercises.isCompound);
              await m.addColumn(customExercises, customExercises.jointLoadJson);
            }

            await customStatement('PRAGMA foreign_keys = OFF');
            try {
              // ignore: experimental_member_use
              await m.alterTable(TableMigration(workoutBlocks));
              // ignore: experimental_member_use
              await m.alterTable(TableMigration(
                loggedSets,
                newColumns: [loggedSets.updatedAt, loggedSets.deviceId],
              ));
            } finally {
              await customStatement('PRAGMA foreign_keys = ON');
            }

            await m.createTable(exerciseGymSetups);

            await m.createIndex(idxLoggedSetsSessionOrder);
            await m.createIndex(idxLoggedSetsExerciseComplete);
            await m.createIndex(idxLoggedSetsBlock);
            await m.createIndex(idxWorkoutBlocksSessionOrder);
            await m.createIndex(idxWorkoutSessionsDateStatus);
            await m.createIndex(idxWorkoutSessionsPlanStatus);
            await m.createIndex(idxMealLogsDate);
            await m.createIndex(idxBodyMetricsDate);
          }
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA journal_mode = WAL');
          await customStatement('PRAGMA synchronous = NORMAL');
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );
}
