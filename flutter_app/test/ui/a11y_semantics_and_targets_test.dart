import 'package:drift/native.dart';
import 'package:fitness_trainer/data/db/app_database.dart';
import 'package:fitness_trainer/engine/fatigue_budget_engine.dart';
import 'package:fitness_trainer/providers/app_providers.dart';
import 'package:fitness_trainer/providers/session_providers.dart';
import 'package:fitness_trainer/providers/settings_provider.dart';
import 'package:fitness_trainer/ui/widgets/a11y/timer_edge_pulse_overlay.dart';
import 'package:fitness_trainer/ui/widgets/calendar/month_calendar_card.dart';
import 'package:fitness_trainer/ui/widgets/logger/fatigue_budget_strip.dart';
import 'package:fitness_trainer/ui/widgets/logger/rest_timer_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const sampleSnapshot = LiveFatigueSnapshot(
    baseBudget: 18,
    readinessMultiplier: 1.0,
    effectiveBudget: 18,
    completedFatigue: 9,
    projectedRemainingFatigue: 4,
    currentZone: FatigueZone.productive,
    projectedZone: FatigueZone.nearCap,
    muscles: [
      LiveMuscleMrvStatus(
        muscle: 'chest',
        prior7DaySets: 14,
        sessionCompletedSets: 3,
        sessionRemainingSets: 2,
        mv: 4,
        mev: 8,
        mav: 14,
        mrv: 18,
        currentZone: LiveMrvZone.nearMrv,
        projectedZone: LiveMrvZone.overMrv,
      ),
    ],
    exerciseBreakdown: [],
  );

  testWidgets('FatigueBudgetStrip passes tap target and label guidelines and toggles icons', (tester) async {
    final handle = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FatigueBudgetStrip(
              snapshot: sampleSnapshot,
              onTap: () {},
              showStatusIcons: false,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.trending_up), findsNothing);
      expect(find.byIcon(Icons.warning_amber_rounded), findsNothing);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FatigueBudgetStrip(
              snapshot: sampleSnapshot,
              onTap: () {},
              showStatusIcons: true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.trending_up), findsOneWidget);
      expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
    } finally {
      handle.dispose();
    }
  });

  testWidgets('RestTimerBar meets 48dp tap target and label guidelines', (tester) async {
    final handle = tester.ensureSemantics();
    try {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final container = ProviderContainer(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
      );
      addTearDown(container.dispose);

      container.read(restTimerProvider.notifier).start(60, nextLabel: 'Bench Press');

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(
            home: Scaffold(body: RestTimerBar()),
          ),
        ),
      );
      await tester.pump();

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));

      container.read(restTimerProvider.notifier).skip();
    } finally {
      handle.dispose();
    }
  });

  testWidgets('MonthCalendarCard meets 48dp tap target and label guidelines', (tester) async {
    final handle = tester.ensureSemantics();
    try {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MonthCalendarCard(
              displayedMonth: DateTime(2026, 12, 1),
              selectedDate: DateTime(2026, 12, 15),
              sessions: const [],
              onSelectDate: (_) {},
              onChangeMonth: (_) {},
              onGoToday: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    } finally {
      handle.dispose();
    }
  });

  testWidgets('TimerEdgePulseOverlay pulses on event and respects disabled setting', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final container = ProviderContainer(
      overrides: [appDatabaseProvider.overrideWithValue(db)],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const MaterialApp(
          home: TimerEdgePulseOverlay(
            child: Scaffold(body: Text('Workout')),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byKey(const ValueKey('timer_edge_pulse_border')), findsNothing);

    container.read(timerPulseEventProvider.notifier).state = const TimerPulseEvent(
      seq: 1,
      kind: TimerPulseKind.restComplete,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.byKey(const ValueKey('timer_edge_pulse_border')), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1400));
    expect(find.byKey(const ValueKey('timer_edge_pulse_border')), findsNothing);

    // Disable visual pulse and verify no overlay renders.
    await container
        .read(appPreferencesProvider.notifier)
        .setTimerVisualPulseEnabled(false);
    container.read(timerPulseEventProvider.notifier).state = const TimerPulseEvent(
      seq: 2,
      kind: TimerPulseKind.wodComplete,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));
    expect(find.byKey(const ValueKey('timer_edge_pulse_border')), findsNothing);
  });
}
