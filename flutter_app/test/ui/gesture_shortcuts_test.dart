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
import 'package:fitness_trainer/ui/widgets/logger/focus_mode_view.dart';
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
  const set1 = LoggedSet(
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
  const set2 = LoggedSet(
    id: 'st2',
    sessionId: 's1',
    blockId: 'b1',
    exerciseId: 'barbell-bench-press',
    orderIndex: 1,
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

  testWidgets('FocusModeView ignores swipe and double-tap when gestureShortcutsEnabled is false', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    final repo = DriftDataRepository(db);
    addTearDown(db.close);

    int? changedFocus;
    LoggedSet? toggled;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          appPreferencesProvider.overrideWith(
            (_) => _SeededPrefsNotifier(
              repo,
              const AppPreferencesState(gestureShortcutsEnabled: false),
            ),
          ),
          equipmentProfilesProvider.overrideWith((_) => Stream.value(const [])),
          activeGymSetupNotesProvider.overrideWith((_) => Stream.value(const {})),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: FocusModeView(
              blocks: const [block],
              sets: const [set1, set2],
              exercises: const {'barbell-bench-press': bench},
              focusedIndex: 0,
              unit: 'lb',
              onChangeFocus: (i) => changedFocus = i,
              onStepWeight: (_, __) {},
              onSetWeight: (_, __) {},
              onStepReps: (_, __) {},
              onSetReps: (_, __) {},
              onSetDuration: (_, __) {},
              onToggleComplete: (s) => toggled = s,
              onOpenSetSettings: (_, __) {},
              onOpenPlateCalculator: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Double-tap card'), findsNothing);
    await tester.fling(find.byType(Card), const Offset(-250, 0), 800);
    await tester.pumpAndSettle();
    expect(changedFocus, isNull);

    await tester.tap(find.text('Barbell Bench Press'));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.text('Barbell Bench Press'));
    await tester.pumpAndSettle();
    expect(toggled, isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('FocusModeView swipe and double-tap fire when gestureShortcutsEnabled is true', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    final repo = DriftDataRepository(db);
    addTearDown(db.close);

    int? changedFocus;
    LoggedSet? toggled;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          appPreferencesProvider.overrideWith(
            (_) => _SeededPrefsNotifier(
              repo,
              const AppPreferencesState(gestureShortcutsEnabled: true),
            ),
          ),
          equipmentProfilesProvider.overrideWith((_) => Stream.value(const [])),
          activeGymSetupNotesProvider.overrideWith((_) => Stream.value(const {})),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: FocusModeView(
              blocks: const [block],
              sets: const [set1, set2],
              exercises: const {'barbell-bench-press': bench},
              focusedIndex: 0,
              unit: 'lb',
              onChangeFocus: (i) => changedFocus = i,
              onStepWeight: (_, __) {},
              onSetWeight: (_, __) {},
              onStepReps: (_, __) {},
              onSetReps: (_, __) {},
              onSetDuration: (_, __) {},
              onToggleComplete: (s) => toggled = s,
              onOpenSetSettings: (_, __) {},
              onOpenPlateCalculator: (_) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Double-tap card'), findsOneWidget);
    await tester.fling(find.byType(Card), const Offset(-250, 0), 800);
    await tester.pumpAndSettle();
    expect(changedFocus, 1);

    await tester.tap(find.text('Barbell Bench Press'));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.text('Barbell Bench Press'));
    await tester.pumpAndSettle();
    expect(toggled?.id, 'st1');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('WallboardModeView swipe and double-tap honor gestureShortcutsEnabled', (tester) async {
    tester.view.physicalSize = const Size(2400, 1600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase(NativeDatabase.memory());
    final repo = DriftDataRepository(db);
    addTearDown(db.close);

    int? changedFocus;
    LoggedSet? toggled;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          appPreferencesProvider.overrideWith(
            (_) => _SeededPrefsNotifier(
              repo,
              const AppPreferencesState(gestureShortcutsEnabled: true),
            ),
          ),
          instructionsProvider.overrideWith((_) async => const {}),
          exercisesProvider.overrideWith((_) async => const {'barbell-bench-press': bench}),
          equipmentProfilesProvider.overrideWith((_) => Stream.value(const [])),
          activeGymSetupNotesProvider.overrideWith((_) => Stream.value(const {})),
          sessionSetsProvider('s1').overrideWith((_) => Stream.value(const [set1, set2])),
          completedSetsInWindowProvider(30).overrideWith((_) => Stream.value(const [])),
          liveFatigueBudgetProvider('s1').overrideWithValue(emptyFatigue),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: WallboardModeView(
              sessionId: 's1',
              onOpenFatigueSheet: () {},
              blocks: const [block],
              sets: const [set1, set2],
              exercises: const {'barbell-bench-press': bench},
              focusedIndex: 0,
              unit: 'lb',
              defaultRestSec: 90,
              prepSec: 5,
              onChangeFocus: (i) => changedFocus = i,
              onStepWeight: (_, __) {},
              onSetWeight: (_, __) {},
              onStepReps: (_, __) {},
              onSetReps: (_, __) {},
              onSetDuration: (_, __) {},
              onSetRir: (_, __) {},
              onToggleComplete: (s) => toggled = s,
              onOpenSetSettings: (_, __) {},
              onOpenPlateCalculator: (_) {},
              onSaveWodScore: (_, __, ___, ____) {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Double-tap card'), findsOneWidget);
    await tester.fling(find.text('Barbell Bench Press').first, const Offset(-250, 0), 800);
    await tester.pumpAndSettle();
    expect(changedFocus, 1);

    await tester.tap(find.text('Barbell Bench Press').first);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tap(find.text('Barbell Bench Press').first);
    await tester.pumpAndSettle();
    expect(toggled?.id, 'st1');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
