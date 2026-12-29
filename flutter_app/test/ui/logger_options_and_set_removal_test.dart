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
import 'package:fitness_trainer/ui/widgets/logger/joint_twinge_sheet.dart';
import 'package:fitness_trainer/ui/widgets/logger/list_mode_view.dart';
import 'package:fitness_trainer/ui/widgets/logger/logger_options_sheet.dart';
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
    jointLoad: ['shoulder', 'elbow'],
    isCompound: true,
  );
  const floorPress = ExerciseDef(
    id: 'db-floor-press',
    name: 'Dumbbell Floor Press',
    pattern: 'push_h',
    equipment: ['dumbbell'],
    primaryMuscles: ['chest'],
    jointLoad: [],
    isCompound: true,
  );
  const block = WorkoutBlock(
    id: 'b1',
    sessionId: 's1',
    orderIndex: 0,
    blockType: 'straight',
    title: 'Bench',
  );
  const uncompletedSet = LoggedSet(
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
  const completedSet = LoggedSet(
    id: 'st2',
    sessionId: 's1',
    blockId: 'b1',
    exerciseId: 'barbell-bench-press',
    orderIndex: 1,
    setType: 'working',
    weightKg: 80.0,
    reps: 8,
    isComplete: 1,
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

  testWidgets('LoggerOptionsSheet renders 3 tabs and exposes Flag Joint Twinge & Remove Current Set', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    final repo = DriftDataRepository(db);
    addTearDown(db.close);

    var twingeTapped = false;
    var removeTapped = false;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          appPreferencesProvider.overrideWith(
            (_) => _SeededPrefsNotifier(repo, const AppPreferencesState()),
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => showLoggerOptionsSheet(
                  ctx,
                  title: 'Barbell Bench Press',
                  isWideScreen: true,
                  useWallboard: false,
                  currentMode: LoggerViewMode.focus,
                  isCompleted: false,
                  hasSets: true,
                  editOrder: false,
                  focusedSet: uncompletedSet,
                  focusedEx: bench,
                  unit: 'lb',
                  best1RmKg: 100.0,
                  readinessLabel: 'Readiness Check-In',
                  fatigueLabel: 'Fatigue: 0 / 18 · MRV OK',
                  onSelectWallboard: () {},
                  onSelectMode: (_) {},
                  onApply1RmPercentWeight: (_) {},
                  onOpenPlateCalculator: () {},
                  onOpenHistoryInfo: () {},
                  onSwapExercise: () {},
                  onFlagJointTwinge: () => twingeTapped = true,
                  onCopyLastSession: () {},
                  onAddWarmupSets: () {},
                  onDeleteFocusedSet: () => removeTapped = true,
                  onAddExercise: () {},
                  onToggleEditBlocks: () {},
                  onRenameWorkout: () {},
                  onEditSessionMeta: () {},
                  onOpenReadiness: () {},
                  onOpenFatigue: () {},
                  onSaveAsTemplate: () {},
                  onViewReplay: () {},
                  onReopenWorkout: () {},
                ),
                child: const Text('Open Options'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open Options'));
    await tester.pumpAndSettle();

    expect(find.text('View & HUD'), findsOneWidget);
    expect(find.text('Exercise'), findsOneWidget);
    expect(find.text('Workout'), findsOneWidget);

    await tester.tap(find.text('Exercise'));
    await tester.pumpAndSettle();
    expect(find.text('Flag Joint Twinge'), findsOneWidget);
    expect(find.text('Remove Current Set'), findsOneWidget);

    await tester.tap(find.text('Flag Joint Twinge'));
    await tester.pumpAndSettle();
    expect(twingeTapped, isTrue);

    await tester.tap(find.text('Open Options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Exercise'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Remove Current Set'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Remove Current Set'));
    await tester.pumpAndSettle();
    expect(removeTapped, isTrue);

    await tester.tap(find.text('Open Options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Workout'));
    await tester.pumpAndSettle();
    expect(find.text('Add Exercise'), findsOneWidget);
    expect(find.text('Fatigue: 0 / 18 · MRV OK'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('ListModeView shows Remove set only for uncompleted sets and invokes callback', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    LoggedSet? deleted;

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          equipmentProfilesProvider.overrideWith((_) => Stream.value(const [])),
          activeGymSetupNotesProvider.overrideWith((_) => Stream.value(const {})),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: ListModeView(
              blocks: const [block],
              sets: const [uncompletedSet, completedSet],
              exercises: const {'barbell-bench-press': bench},
              unit: 'lb',
              onSelectSet: (_) {},
              onStepWeight: (_, __) {},
              onSetWeight: (_, __) {},
              onStepReps: (_, __) {},
              onSetReps: (_, __) {},
              onSetDuration: (_, __) {},
              onToggleComplete: (_) {},
              onAddSet: (_, __) {},
              onOpenSetSettings: (_, __) {},
              onOpenPlateCalculator: (_) {},
              onSaveWodScore: (_, __, ___, ____) async {},
              onDeleteSet: (s) => deleted = s,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byTooltip('Remove set'), findsOneWidget);
    await tester.tap(find.byTooltip('Remove set'));
    await tester.pumpAndSettle();
    expect(deleted?.id, 'st1');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('FocusModeView shows Remove set on uncompleted set and hides it on completed set', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    LoggedSet? deleted;

    Widget buildView(LoggedSet set) => ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            equipmentProfilesProvider.overrideWith((_) => Stream.value(const [])),
            activeGymSetupNotesProvider.overrideWith((_) => Stream.value(const {})),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: FocusModeView(
                blocks: const [block],
                sets: [set],
                exercises: const {'barbell-bench-press': bench},
                focusedIndex: 0,
                unit: 'lb',
                onChangeFocus: (_) {},
                onStepWeight: (_, __) {},
                onSetWeight: (_, __) {},
                onStepReps: (_, __) {},
                onSetReps: (_, __) {},
                onSetDuration: (_, __) {},
                onToggleComplete: (_) {},
                onOpenSetSettings: (_, __) {},
                onOpenPlateCalculator: (_) {},
                onDeleteSet: (s) => deleted = s,
              ),
            ),
          ),
        );

    await tester.pumpWidget(buildView(uncompletedSet));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Remove set'), findsOneWidget);
    await tester.tap(find.byTooltip('Remove set'));
    expect(deleted?.id, 'st1');

    await tester.pumpWidget(buildView(completedSet));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Remove set'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('WallboardModeView shows Remove set on uncompleted set and hides on completed set', (tester) async {
    tester.view.physicalSize = const Size(2400, 1600);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase(NativeDatabase.memory());
    final repo = DriftDataRepository(db);
    addTearDown(db.close);
    LoggedSet? deleted;

    Widget buildView(LoggedSet set) => ProviderScope(
          overrides: [
            appDatabaseProvider.overrideWithValue(db),
            appPreferencesProvider.overrideWith(
              (_) => _SeededPrefsNotifier(repo, const AppPreferencesState()),
            ),
            instructionsProvider.overrideWith((_) async => const {}),
            exercisesProvider.overrideWith((_) async => const {'barbell-bench-press': bench}),
            equipmentProfilesProvider.overrideWith((_) => Stream.value(const [])),
            activeGymSetupNotesProvider.overrideWith((_) => Stream.value(const {})),
            sessionSetsProvider('s1').overrideWith((_) => Stream.value([set])),
            completedSetsInWindowProvider(30).overrideWith((_) => Stream.value(const [])),
            liveFatigueBudgetProvider('s1').overrideWithValue(emptyFatigue),
          ],
          child: MaterialApp(
            home: Scaffold(
              body: WallboardModeView(
                sessionId: 's1',
                onOpenFatigueSheet: () {},
                blocks: const [block],
                sets: [set],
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
                onSetRir: (_, __) {},
                onToggleComplete: (_) {},
                onOpenSetSettings: (_, __) {},
                onOpenPlateCalculator: (_) {},
                onSaveWodScore: (_, __, ___, ____) {},
                onDeleteSet: (s) => deleted = s,
              ),
            ),
          ),
        );

    await tester.pumpWidget(buildView(uncompletedSet));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Remove set'), findsOneWidget);
    await tester.tap(find.byTooltip('Remove set'));
    expect(deleted?.id, 'st1');

    await tester.pumpWidget(buildView(completedSet));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Remove set'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('JointTwingeSheet pre-selects exercise joints and offers joint-safe swap', (tester) async {
    JointTwingeResult? result;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (ctx) => ElevatedButton(
              onPressed: () async {
                result = await showJointTwingeSheet(
                  ctx,
                  focusedExercise: bench,
                  catalog: const [bench, floorPress],
                  availableEquipment: const {'barbell', 'bench', 'dumbbell'},
                  existingAvoidJoints: const {},
                );
              },
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Loaded by Barbell Bench Press'), findsOneWidget);
    expect(find.text('Flag & Swap to Dumbbell Floor Press'), findsOneWidget);

    await tester.tap(find.text('Flag & Swap to Dumbbell Floor Press'));
    await tester.pumpAndSettle();

    expect(result?.joints, containsAll(['shoulder', 'elbow']));
    expect(result?.days, 7);
    expect(result?.swapTo?.id, 'db-floor-press');
  });
}
