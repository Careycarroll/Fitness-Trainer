import 'package:drift/native.dart';
import 'package:fitness_trainer/data/assets/exercise_def.dart';
import 'package:fitness_trainer/data/db/app_database.dart';
import 'package:fitness_trainer/data/repositories/drift_data_repository.dart';
import 'package:fitness_trainer/engine/fatigue_budget_engine.dart';
import 'package:fitness_trainer/providers/app_providers.dart';
import 'package:fitness_trainer/providers/engine_providers.dart';
import 'package:fitness_trainer/providers/fatigue_budget_provider.dart';
import 'package:fitness_trainer/providers/feature_providers.dart';
import 'package:fitness_trainer/providers/session_providers.dart';
import 'package:fitness_trainer/providers/settings_provider.dart';
import 'package:fitness_trainer/ui/widgets/logger/wallboard_mode_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _SeededPrefsNotifier extends AppPreferencesNotifier {
  _SeededPrefsNotifier(super.repo, AppPreferencesState initial) {
    state = initial;
  }
}

void main() {
  const bench = ExerciseDef(
    id: 'barbell-bench-press',
    name: 'Barbell Bench Press',
    pattern: 'push_h',
    equipment: ['barbell', 'bench'],
    primaryMuscles: ['chest'],
    isCompound: true,
  );
  const block = WorkoutBlock(
    id: 'b1',
    sessionId: 's1',
    orderIndex: 0,
    blockType: 'straight',
    title: 'Bench',
  );
  const set = LoggedSet(
    id: 'st1',
    sessionId: 's1',
    blockId: 'b1',
    exerciseId: 'barbell-bench-press',
    orderIndex: 0,
    setType: 'working',
    weightKg: 80.0,
    reps: 8,
    isComplete: 0,
    isPr: 0,
    updatedAt: '',
  );
  const emptyFatigue = LiveFatigueSnapshot(
    baseBudget: 18,
    readinessMultiplier: 1.0,
    effectiveBudget: 18,
    completedFatigue: 0,
    projectedRemainingFatigue: 3,
    currentZone: FatigueZone.fresh,
    projectedZone: FatigueZone.fresh,
    muscles: [],
    exerciseBreakdown: [],
  );

  Future<void> pumpWallboard(
    WidgetTester tester, {
    required bool showRirStrip,
    required void Function(LoggedSet set, double? rir) onSetRir,
  }) async {
    tester.view.physicalSize = const Size(2400, 1600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase(NativeDatabase.memory());
    final repo = DriftDataRepository(db);
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          appPreferencesProvider.overrideWith(
            (_) => _SeededPrefsNotifier(
              repo,
              AppPreferencesState(showWallboardRirStrip: showRirStrip),
            ),
          ),
          instructionsProvider.overrideWith((_) async => const {}),
          exercisesProvider.overrideWith((_) async => const {'barbell-bench-press': bench}),
          equipmentProfilesProvider.overrideWith((_) => Stream.value(const [])),
          activeGymSetupNotesProvider.overrideWith((_) => Stream.value(const {})),
          sessionSetsProvider('s1').overrideWith((_) => Stream.value(const [set])),
          completedSetsInWindowProvider(30).overrideWith((_) => Stream.value(const [])),
          liveFatigueBudgetProvider('s1').overrideWithValue(emptyFatigue),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: WallboardModeView(
              sessionId: 's1',
              onOpenFatigueSheet: () {},
              blocks: const [block],
              sets: const [set],
              exercises: const {'barbell-bench-press': bench},
              focusedIndex: 0,
              unit: 'lb',
              defaultRestSec: 90,
              prepSec: 5,
              onChangeFocus: (_) {},
              onStepWeight: (_, __) {},
              onSetWeight: (_, __) {},
              onStepReps: (_, __) {},
              onSetReps: (_, __) {},
              onSetDuration: (_, __) {},
              onSetRir: onSetRir,
              onToggleComplete: (_) {},
              onOpenSetSettings: (_, __) {},
              onOpenPlateCalculator: (_) {},
              onSaveWodScore: (_, __, ___, ____) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('renders 0-4+ RIR pills when enabled and tapping 1 invokes onSetRir', (tester) async {
    double? captured;
    await pumpWallboard(
      tester,
      showRirStrip: true,
      onSetRir: (_, rir) => captured = rir,
    );

    expect(find.text('RIR (REPS IN RESERVE)'), findsOneWidget);
    expect(find.text('0'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('4+'), findsOneWidget);

    await tester.tap(find.text('1'));
    await tester.pumpAndSettle();
    expect(captured, 1.0);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('hides RIR strip when showWallboardRirStrip is false', (tester) async {
    await pumpWallboard(
      tester,
      showRirStrip: false,
      onSetRir: (_, __) {},
    );

    expect(find.text('RIR (REPS IN RESERVE)'), findsNothing);
    expect(find.text('4+'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
