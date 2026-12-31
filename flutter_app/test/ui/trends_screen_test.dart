import 'package:drift/native.dart';
import 'package:fitness_trainer/data/db/app_database.dart';
import 'package:fitness_trainer/providers/app_providers.dart';
import 'package:fitness_trainer/ui/screens/trends_screen.dart';
import 'package:fitness_trainer/ui/widgets/trends/distribution_charts.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('TrendsScreen supports timeframe chips, presets, and adding a card', (tester) async {
    tester.view.physicalSize = const Size(1000, 3200);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: const MaterialApp(home: TrendsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('1M'), findsOneWidget);
    expect(find.text('3M'), findsOneWidget);
    expect(find.text('All'), findsOneWidget);
    expect(find.text('chest'), findsOneWidget);

    await tester.tap(find.byTooltip('Presets'));
    await tester.pumpAndSettle();
    expect(find.text('Hypertrophy & Volume'), findsOneWidget);
    await tester.tap(find.text('Hypertrophy & Volume'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();

    expect(find.textContaining('bullet'), findsWidgets);

    // Toggle global chart labels button (#298)
    expect(find.byTooltip('Show/Hide Chart Labels'), findsOneWidget);
    await tester.tap(find.byTooltip('Show/Hide Chart Labels'));
    await tester.pumpAndSettle();

    // Switch to Strength & Powerlifting preset and verify dumbbell card is not mislabeled
    await tester.tap(find.byTooltip('Presets'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Strength & Powerlifting'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();

    expect(find.text('Top Lifts · e1RM Progress'), findsOneWidget);
    expect(find.textContaining('Back Squat · e1rm (dumbbell)'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('TrendDonutChart wraps legend without overflow for 12+ muscles', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: EdgeInsets.all(16),
            child: TrendDonutChart(
              data: {
                'chest': 3,
                'lats': 17,
                'mid_back': 14,
                'quads': 6,
                'hamstrings': 4,
                'glutes': 9,
                'calves': 1,
                'front_delts': 7,
                'rear_delts': 6,
                'biceps': 18,
                'triceps': 4,
                'abs': 3,
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(find.text('mid back: 14'), findsOneWidget);
    expect(find.text('front delts: 7'), findsOneWidget);
  });
}
