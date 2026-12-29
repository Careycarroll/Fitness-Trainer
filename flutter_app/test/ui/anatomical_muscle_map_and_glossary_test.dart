import 'package:fitness_trainer/ui/widgets/anatomy/anatomical_muscle_map.dart';
import 'package:fitness_trainer/ui/widgets/guide/guide_glossary_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('anterior + posterior vector paths cover all 22 canonical muscle tokens', () {
    final anterior = buildAnteriorMusclePaths();
    final posterior = buildPosteriorMusclePaths();
    final covered = <String>{...anterior.keys, ...posterior.keys};

    for (final token in kCanonicalMuscleTokens) {
      expect(covered, contains(token), reason: 'Missing muscle path for $token');
    }
    expect(kCanonicalMuscleTokens.length, 22);
    expect(hitTestMuscleRegion(const Offset(50, 75), anterior), 'abs');
    expect(hitTestMuscleRegion(const Offset(40, 108), posterior), 'glutes');
  });

  testWidgets('AnatomicalMuscleMap renders target mode and fires onSelectMuscle in heatmap mode', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: AnatomicalMuscleMap(
            primaryMuscles: ['chest'],
            secondaryMuscles: ['triceps', 'front_delts'],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('FRONT'), findsOneWidget);
    expect(find.text('BACK'), findsOneWidget);
    expect(find.text('Primary'), findsOneWidget);
    expect(find.text('Secondary'), findsOneWidget);

    String? tapped;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: AnatomicalMuscleMap(
              muscleColors: const {'abs': Color(0xFF3FB950)},
              onSelectMuscle: (m) => tapped = m,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('< MEV'), findsOneWidget);

    final frontBox = tester.getRect(find.byKey(const ValueKey('muscle_map_front')));
    // Tap center of abs region (50/100 x, 82/220 y)
    await tester.tapAt(
      Offset(
        frontBox.left + frontBox.width * 0.50,
        frontBox.top + frontBox.height * (82.0 / 220.0),
      ),
    );
    await tester.pumpAndSettle();
    expect(tapped, 'abs');
  });

  testWidgets('GuideGlossarySheet filters by search query and category chip', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: GuideGlossarySheet(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Training Guide & Glossary'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'MRV');
    await tester.pumpAndSettle();
    expect(find.text('MRV (Maximum Recoverable Volume)'), findsOneWidget);
    expect(find.text('AMRAP'), findsNothing);

    await tester.tap(find.byIcon(Icons.clear));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Conditioning Formats'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Conditioning Formats'));
    await tester.pumpAndSettle();
    expect(find.text('AMRAP'), findsOneWidget);
  });
}
