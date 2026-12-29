import 'package:drift/native.dart';
import 'package:fitness_trainer/data/db/app_database.dart';
import 'package:fitness_trainer/engine/food_staples_engine.dart';
import 'package:fitness_trainer/engine/workout_replay.dart';
import 'package:fitness_trainer/providers/app_providers.dart';
import 'package:fitness_trainer/providers/nutrition_providers.dart';
import 'package:fitness_trainer/ui/screens/meals_screen.dart';
import 'package:fitness_trainer/ui/widgets/logger/post_workout_replay_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('MealsScreen displays Adaptive TDEE card and offline food staples search', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    final staples = const [
      FoodStapleItem(
        id: 'chicken',
        name: 'Chicken Breast (cooked)',
        category: 'protein',
        servingLabel: '4 oz',
        servingGrams: 113,
        calories: 187,
        proteinG: 35,
        carbsG: 0,
        fatG: 4,
      ),
    ];

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          foodStaplesCatalogProvider.overrideWith((_) async => staples),
        ],
        child: const MaterialApp(
          home: MealsScreen(initialDate: '2026-12-29'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Adaptive TDEE'), findsOneWidget);

    await tester.tap(find.text('Add Meal'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextField, 'Search offline food staples…'),
      'chicken',
    );
    await tester.pumpAndSettle();
    expect(find.text('Chicken Breast (cooked)'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('PostWorkoutReplayDialog renders conditioning benchmark PR card', (tester) async {
    const replay = WorkoutReplayData(
      sessionId: 's_bm',
      title: 'Benchmark WOD',
      date: '2026-12-29',
      completedSets: 0,
      effectiveSets: 0,
      totalReps: 0,
      totalTonnageDisplay: 0,
      unit: 'lb',
      prs: [],
      topExercises: [],
      muscleDeltas: [],
      conditioningBlocks: [
        ConditioningBlockReplay(
          blockTitle: 'Fran',
          blockType: 'for_time',
          scoreDisplay: '4:18',
          priorBestDisplay: '4:32',
          deltaLabel: '−14s PR!',
          isBenchmarkPr: true,
        ),
      ],
      weeklyCompletedCount: 1,
      currentStreakWeeks: 1,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (ctx) => ElevatedButton(
              onPressed: () => showPostWorkoutReplay(ctx, data: replay),
              child: const Text('Open Replay'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open Replay'));
    await tester.pumpAndSettle();

    expect(find.text('Conditioning & Benchmarks'), findsOneWidget);
    expect(find.text('Fran'), findsOneWidget);
    expect(find.text('−14s PR!'), findsOneWidget);
  });
}
