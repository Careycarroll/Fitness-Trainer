import 'package:fitness_trainer/engine/fatigue_budget_engine.dart';
import 'package:fitness_trainer/ui/widgets/logger/fatigue_budget_strip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

LiveFatigueSnapshot _buildSnapshot({
  double completed = 9,
  double remaining = 3,
  double budget = 18,
  LiveMrvZone zone = LiveMrvZone.productive,
  FatigueZone fZone = FatigueZone.fresh,
}) =>
    LiveFatigueSnapshot(
      baseBudget: budget,
      readinessMultiplier: 1.0,
      effectiveBudget: budget,
      completedFatigue: completed,
      projectedRemainingFatigue: remaining,
      currentZone: fZone,
      projectedZone: fZone,
      muscles: [
        LiveMuscleMrvStatus(
          muscle: 'quads',
          prior7DaySets: 10,
          sessionCompletedSets: 4,
          sessionRemainingSets: 2,
          mv: 6,
          mev: 8,
          mav: 14,
          mrv: zone == LiveMrvZone.overMrv ? 12 : 20,
          currentZone: zone,
          projectedZone: zone,
        ),
      ],
      exerciseBreakdown: const [
        ExerciseFatigueContribution(
          exerciseId: 'squat',
          exerciseName: 'Back Squat',
          completedFatigue: 9,
          projectedRemainingFatigue: 3,
          completedWorkingSets: 3,
          remainingWorkingSets: 1,
        ),
      ],
    );

void main() {
  testWidgets('FatigueBudgetStrip renders MRV OK and opens sheet on tap',
      (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FatigueBudgetStrip(
            snapshot: _buildSnapshot(),
            onTap: () => tapped = true,
          ),
        ),
      ),
    );

    expect(find.text('Fatigue 9 / 18'), findsOneWidget);
    expect(find.text('MRV OK'), findsOneWidget);

    await tester.tap(find.byType(FatigueBudgetStrip));
    expect(tapped, isTrue);
  });

  testWidgets('FatigueBudgetStrip shows alert chip when muscle is over MRV',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FatigueBudgetStrip(
            snapshot: _buildSnapshot(
              completed: 20,
              zone: LiveMrvZone.overMrv,
              fZone: FatigueZone.overBudget,
            ),
            onTap: () {},
          ),
        ),
      ),
    );

    expect(find.text('1 over MRV'), findsOneWidget);
  });

  testWidgets('FatigueBudgetSheetContent invokes trim callback when over limit',
      (tester) async {
    var trimmed = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: FatigueBudgetSheetContent(
            snapshot: _buildSnapshot(
              completed: 20,
              zone: LiveMrvZone.overMrv,
              fZone: FatigueZone.overBudget,
            ),
            onClose: () {},
            onTrimExcessSets: () => trimmed = true,
          ),
        ),
      ),
    );

    expect(find.text('Live Fatigue & MRV Budget'), findsOneWidget);
    expect(find.text('Quads'), findsOneWidget);
    expect(find.text('Trim 1 Set from Over-Limit Lifts'), findsOneWidget);

    await tester.tap(find.text('Trim 1 Set from Over-Limit Lifts'));
    expect(trimmed, isTrue);
  });
}
