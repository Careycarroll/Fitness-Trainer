import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:fitness_trainer/data/assets/exercise_def.dart';
import 'package:fitness_trainer/data/db/app_database.dart';
import 'package:fitness_trainer/providers/app_providers.dart';
import 'package:fitness_trainer/ui/screens/workout_logger_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('WorkoutLoggerScreen supports Focus/List/Card, steppers, plates, and rest timer', (tester) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await db.into(db.workoutSessions).insert(
          WorkoutSessionsCompanion.insert(
            id: 's1',
            date: '2026-12-28',
            title: 'Test Workout',
            status: const Value('in_progress'),
          ),
        );
    await db.into(db.workoutBlocks).insert(
          WorkoutBlocksCompanion.insert(
            id: 'b1',
            sessionId: 's1',
            orderIndex: 0,
            title: const Value('Back Squat'),
          ),
        );
    await db.into(db.loggedSets).insert(
          LoggedSetsCompanion.insert(
            id: 'st1',
            sessionId: 's1',
            blockId: 'b1',
            exerciseId: 'back-squat',
            orderIndex: 0,
            weightKg: const Value(61.235), // ~135 lb
            reps: const Value(5),
            restSec: const Value(90),
          ),
        );

    final fakeCatalog = <String, ExerciseDef>{
      'back-squat': const ExerciseDef(
        id: 'back-squat',
        name: 'Back Squat',
        pattern: 'squat',
        equipment: ['barbell'],
        primaryMuscles: ['quads'],
        isCompound: true,
      ),
      'goblet-squat': const ExerciseDef(
        id: 'goblet-squat',
        name: 'Goblet Squat',
        pattern: 'squat',
        equipment: ['dumbbell'],
        primaryMuscles: ['quads'],
        loadType: 'dumbbell',
      ),
    };

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          exercisesProvider.overrideWith((_) async => fakeCatalog),
        ],
        child: const MaterialApp(
          home: WorkoutLoggerScreen(sessionId: 's1'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Barbell inline plate math shown on Focus mode
    expect(find.textContaining('45 per side on a 45 lb bar'), findsOneWidget);

    // Switch to List mode via ⋮ modal and verify split steppers
    await tester.tap(find.byTooltip('View & Workout Options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('List'));
    await tester.pumpAndSettle();
    expect(find.textContaining('45 per side on a 45 lb bar'), findsOneWidget);

    // Switch to Card mode via ⋮ modal
    await tester.tap(find.byTooltip('View & Workout Options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Card'));
    await tester.pumpAndSettle();
    expect(find.text('Add Set'), findsOneWidget);

    // Back to Focus mode via ⋮ modal: increment weight and complete set to start rest timer
    await tester.tap(find.byTooltip('View & Workout Options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Focus'));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.add).first);
    await tester.pumpAndSettle();
    expect(find.text('140'), findsOneWidget);

    await tester.tap(find.text('Complete Set'));
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pumpAndSettle();
    expect(find.textContaining('Rest '), findsOneWidget);
    expect(find.text('Skip'), findsOneWidget);

    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Rest '), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
