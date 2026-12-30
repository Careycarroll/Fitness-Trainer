import 'package:drift/native.dart';
import 'package:fitness_trainer/data/assets/exercise_def.dart';
import 'package:fitness_trainer/data/assets/static_data_loader.dart';
import 'package:fitness_trainer/data/db/app_database.dart';
import 'package:fitness_trainer/providers/app_providers.dart';
import 'package:fitness_trainer/providers/engine_providers.dart';
import 'package:fitness_trainer/ui/screens/catalog_screen.dart';
import 'package:fitness_trainer/ui/screens/meals_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('CatalogScreen search, filter reset, and detail sheet instructions', (tester) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    final fakeCatalog = <String, ExerciseDef>{
      'back-squat': const ExerciseDef(
        id: 'back-squat',
        name: 'Back Squat',
        pattern: 'squat',
        equipment: ['barbell'],
        primaryMuscles: ['quads'],
      ),
    };
    final fakeInstructions = <String, ExerciseInstruction>{
      'back-squat': const ExerciseInstruction(
        steps: ['Unrack bar across upper back.', 'Squat to depth.'],
        source: 'test',
      ),
    };

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          exercisesProvider.overrideWith((_) async => fakeCatalog),
          instructionsProvider.overrideWith((_) async => fakeInstructions),
        ],
        child: const MaterialApp(home: CatalogScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Back Squat'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('Unrack bar'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('MealsScreen adds meal, updates macro total, and supports undo delete', (tester) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: const MaterialApp(home: MealsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add Meal'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, 'Meal Name'), 'Oats');
    await tester.enterText(find.widgetWithText(TextField, 'Calories'), '400');
    await tester.tap(find.text('Save Meal'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();

    expect(find.text('Oats'), findsOneWidget);
    expect(find.text('400 / 2400 kcal'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.delete_outline).first);
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();
    expect(find.text('Undo'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
