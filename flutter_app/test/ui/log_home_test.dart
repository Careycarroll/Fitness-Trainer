import 'package:drift/native.dart';
import 'package:fitness_trainer/app.dart';
import 'package:fitness_trainer/data/db/app_database.dart';
import 'package:fitness_trainer/providers/app_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('LogHomeScreen creates empty workout and navigates to logger', (tester) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: const FitnessTrainerApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('+ Start Empty Workout'), findsOneWidget);
    await tester.tap(find.text('+ Start Empty Workout'));
    await tester.pumpAndSettle();

    expect(find.text('Finish'), findsOneWidget);
    await tester.tap(find.byTooltip('View & Workout Options'));
    await tester.pumpAndSettle();
    expect(find.text('Focus'), findsOneWidget);
    expect(find.text('List'), findsOneWidget);
    expect(find.text('Card'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
