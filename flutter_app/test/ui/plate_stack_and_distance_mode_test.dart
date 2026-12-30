import 'package:drift/native.dart';
import 'package:fitness_trainer/data/assets/exercise_def.dart';
import 'package:fitness_trainer/data/db/app_database.dart';
import 'package:fitness_trainer/engine/plate_inventory.dart';
import 'package:fitness_trainer/providers/app_providers.dart';
import 'package:fitness_trainer/providers/session_providers.dart';
import 'package:fitness_trainer/ui/widgets/logger/animated_complete_button.dart';
import 'package:fitness_trainer/ui/widgets/logger/distance_mode_view.dart';
import 'package:fitness_trainer/ui/widgets/logger/plate_calculator_dialog.dart';
import 'package:fitness_trainer/ui/widgets/logger/plate_stack_graphic.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('PlateStackGraphic renders bumper colors for 225 lb and 100 kg and hides when empty', (tester) async {
    expect(plateColorFor(45.0, 'lb'), const Color(0xFF2563EB));
    expect(plateColorFor(25.0, 'kg'), const Color(0xFFD9383A));
    expect(plateColorFor(15.0, 'kg'), const Color(0xFFEAB308));

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              PlateStackGraphic.fromLoad(
                totalWeightDisplay: 225,
                unit: 'lb',
                equipment: const ['barbell'],
                mirrored: false,
              ),
              PlateStackGraphic.fromLoad(
                totalWeightDisplay: 100,
                unit: 'kg',
                equipment: const ['barbell'],
                mirrored: false,
              ),
              PlateStackGraphic.fromLoad(
                totalWeightDisplay: 45,
                unit: 'lb',
                equipment: const ['barbell'],
              ),
              PlateStackGraphic.fromLoad(
                totalWeightDisplay: 100,
                unit: 'lb',
                equipment: const ['dumbbell'],
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('plate_lb_45_0')), findsOneWidget);
    expect(find.byKey(const ValueKey('plate_lb_45_1')), findsOneWidget);
    expect(find.byKey(const ValueKey('plate_kg_25_0')), findsOneWidget);
    expect(find.byKey(const ValueKey('plate_kg_15_1')), findsOneWidget);
  });

  testWidgets('AnimatedCompleteButton respects disableAnimations and displays PR badge', (tester) async {
    var tapped = false;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Scaffold(
            body: AnimatedCompleteButton(
              isComplete: true,
              isPr: true,
              onPressed: () => tapped = true,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Completed'), findsOneWidget);
    expect(find.text('★ PR'), findsOneWidget);
    await tester.tap(find.text('Completed'));
    expect(tapped, isTrue);
  });

  testWidgets('DistanceModeView renders load hero when idle and countdown when rest timer active', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    const squat = ExerciseDef(
      id: 'back-squat',
      name: 'Back Squat',
      pattern: 'squat',
      equipment: ['barbell'],
      primaryMuscles: ['quads'],
      isCompound: true,
    );
    const blk = WorkoutBlock(
      id: 'b1',
      sessionId: 's1',
      orderIndex: 0,
      blockType: 'straight',
      title: 'Back Squat',
    );
    const set1 = LoggedSet(
      id: 'st1',
      sessionId: 's1',
      blockId: 'b1',
      exerciseId: 'back-squat',
      orderIndex: 0,
      setType: 'working',
      weightKg: 102.058, // ~225 lb
      reps: 5,
      isComplete: 0,
      isPr: 0,
      updatedAt: '',
    );
    const set2 = LoggedSet(
      id: 'st2',
      sessionId: 's1',
      blockId: 'b1',
      exerciseId: 'back-squat',
      orderIndex: 1,
      setType: 'working',
      weightKg: 102.058,
      reps: 5,
      isComplete: 0,
      isPr: 0,
      updatedAt: '',
    );

    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        equipmentProfilesProvider.overrideWith((_) => Stream.value(const [])),
        activeGymSetupNotesProvider.overrideWith((_) => Stream.value(const {})),
      ],
    );
    addTearDown(container.dispose);

    int? focused;
    LoggedSet? completed;

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: DistanceModeView(
              sessionId: 's1',
              blocks: const [blk],
              sets: const [set1, set2],
              exercises: const {'back-squat': squat},
              focusedIndex: 0,
              unit: 'lb',
              defaultRestSec: 90,
              prepSec: 5,
              onChangeFocus: (i) => focused = i,
              onToggleComplete: (s) => completed = s,
              onExit: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('225 lb × 5'), findsOneWidget);
    expect(find.text('COMPLETE SET'), findsOneWidget);
    await tester.tap(find.text('COMPLETE SET'));
    expect(completed?.id, 'st1');

    await tester.tap(find.text('Next'));
    expect(focused, 1);

    // Start rest timer and verify hero switches to countdown clock with Pause/Resume + Skip
    container.read(restTimerProvider.notifier).start(45, nextLabel: 'Back Squat');
    await tester.pump();
    expect(find.text('REST'), findsOneWidget);
    expect(find.text('00:45'), findsOneWidget);
    expect(find.text('PAUSE'), findsOneWidget);
    expect(find.text('SKIP REST'), findsOneWidget);

    await tester.tap(find.text('PAUSE'));
    await tester.pump();
    expect(find.text('RESUME'), findsOneWidget);
    expect(find.text('REST PAUSED'), findsOneWidget);

    container.read(restTimerProvider.notifier).skip();
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('DistanceModeView renders large working exercise title and Start/Pause for conditioning circuits', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    const goblet = ExerciseDef(
      id: 'goblet-squat',
      name: 'Goblet Squat',
      pattern: 'squat',
      equipment: ['dumbbell'],
      primaryMuscles: ['quads'],
      trackingType: 'time',
      isCompound: true,
    );
    const blk = WorkoutBlock(
      id: 'b_hiit',
      sessionId: 's_hiit',
      orderIndex: 0,
      blockType: 'circuit',
      title: 'Circuit (4 rounds)',
      roundsTarget: 4,
      timeCapSec: 1440,
    );
    const set1 = LoggedSet(
      id: 'hs1',
      sessionId: 's_hiit',
      blockId: 'b_hiit',
      exerciseId: 'goblet-squat',
      orderIndex: 0,
      setType: 'working',
      durationSec: 30,
      restSec: 30,
      rir: 2,
      isComplete: 0,
      isPr: 0,
      updatedAt: '',
    );

    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        equipmentProfilesProvider.overrideWith((_) => Stream.value(const [])),
        activeGymSetupNotesProvider.overrideWith((_) => Stream.value(const {})),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: DistanceModeView(
              sessionId: 's_hiit',
              blocks: const [blk],
              sets: const [set1],
              exercises: const {'goblet-squat': goblet},
              focusedIndex: 0,
              unit: 'lb',
              defaultRestSec: 30,
              prepSec: 0,
              onChangeFocus: (_) {},
              onToggleComplete: (_) {},
              onExit: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('30s Goblet Squat'), findsOneWidget);
    expect(find.text('START'), findsOneWidget);

    await tester.tap(find.text('START'));
    await tester.pump();
    expect(find.text('PAUSE'), findsOneWidget);

    await tester.tap(find.text('PAUSE'));
    await tester.pump();
    expect(find.text('START'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('PlateCalculatorDialog caps unlimited lb at 45, combines plates down, and removes any increment', (tester) async {
    double? applied;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (ctx) => ElevatedButton(
              onPressed: () async {
                applied = await showPlateCalculatorDialog(ctx, unit: 'lb');
              },
              child: const Text('Open Calc'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Calc'));
    await tester.pumpAndSettle();

    // Unlimited commercial gym lb mode caps at 45 lb (no 55 lb plate)
    expect(find.text('+55'), findsNothing);
    expect(find.text('+15'), findsOneWidget);

    // 2.5 + 2.5 combines down to 5; + 10 combines down to 15 (75 lb total)
    await tester.tap(find.text('+2.5'));
    await tester.tap(find.text('+2.5'));
    await tester.pumpAndSettle();
    expect(find.text('55 lb'), findsOneWidget);
    expect(find.textContaining('Per side: 5'), findsOneWidget);

    await tester.tap(find.text('+10'));
    await tester.pumpAndSettle();
    expect(find.text('75 lb'), findsOneWidget);
    expect(find.textContaining('Per side: 15'), findsOneWidget);

    // Add 45 + 2.5 -> 45 + 15 + 2.5 (170 lb total), then remove the middle 15 lb directly
    await tester.tap(find.text('+45'));
    await tester.tap(find.text('+2.5'));
    await tester.pumpAndSettle();
    expect(find.text('170 lb'), findsOneWidget);
    expect(find.textContaining('Per side: 45 + 15 + 2.5'), findsOneWidget);

    await tester.tap(find.text('−15'));
    await tester.pumpAndSettle();
    expect(find.text('140 lb'), findsOneWidget);
    expect(find.textContaining('Per side: 45 + 2.5'), findsOneWidget);

    await tester.tap(find.text('Apply to Set'));
    await tester.pumpAndSettle();
    expect(applied, 140.0);
  });

  testWidgets('PlateCalculatorDialog exposes 55 lb plates when owned by a gym inventory', (tester) async {
    final homeGym = GymPlateInventory(
      isUnlimited: false,
      pairsLb: {55.0: 2, 45.0: 2, 15.0: 1, 10.0: 2, 5.0: 2, 2.5: 1},
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (ctx) => ElevatedButton(
              onPressed: () => showPlateCalculatorDialog(
                ctx,
                unit: 'lb',
                inventory: homeGym,
              ),
              child: const Text('Open Home Calc'),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Open Home Calc'));
    await tester.pumpAndSettle();

    expect(find.text('+55 (2)'), findsOneWidget);
    await tester.tap(find.text('+55 (2)'));
    await tester.pumpAndSettle();
    expect(find.text('155 lb'), findsOneWidget);
    expect(find.textContaining('Per side: 55'), findsOneWidget);
  });

  testWidgets('DistanceModeView standalone timed set starts WORK timer and skip does not auto-complete', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    const plank = ExerciseDef(
      id: 'plank',
      name: 'Plank',
      pattern: 'core',
      equipment: ['bodyweight'],
      primaryMuscles: ['abs'],
      trackingType: 'time',
      isCompound: false,
    );
    const blk = WorkoutBlock(
      id: 'b_plank',
      sessionId: 's_plank',
      orderIndex: 0,
      blockType: 'straight',
      title: 'Plank',
    );
    const set1 = LoggedSet(
      id: 'ps1',
      sessionId: 's_plank',
      blockId: 'b_plank',
      exerciseId: 'plank',
      orderIndex: 0,
      setType: 'working',
      durationSec: 45,
      restSec: 60,
      isComplete: 0,
      isPr: 0,
      updatedAt: '',
    );

    final container = ProviderContainer(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        equipmentProfilesProvider.overrideWith((_) => Stream.value(const [])),
        activeGymSetupNotesProvider.overrideWith((_) => Stream.value(const {})),
      ],
    );
    addTearDown(container.dispose);

    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          home: Scaffold(
            body: DistanceModeView(
              sessionId: 's_plank',
              blocks: const [blk],
              sets: const [set1],
              exercises: const {'plank': plank},
              focusedIndex: 0,
              unit: 'lb',
              defaultRestSec: 60,
              prepSec: 0,
              onChangeFocus: (_) {},
              onToggleComplete: (_) {},
              onExit: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('START'), findsOneWidget);
    await tester.tap(find.text('START'));
    await tester.pump();

    expect(find.text('WORK'), findsOneWidget);
    expect(find.text('SKIP'), findsOneWidget);
    expect(container.read(restTimerProvider).isWorkTimer, isTrue);
    expect(container.read(restTimerProvider).workSetId, 'ps1');

    // Skipping a work timer must NOT emit a work-completion event
    await tester.tap(find.text('SKIP'));
    await tester.pump();
    expect(container.read(restTimerProvider).workCompletionSeq, 0);

    // Natural expiry emits workCompletionSeq + lastCompletedWorkSetId
    container.read(restTimerProvider.notifier).start(
          1,
          nextLabel: 'Plank',
          sessionId: 's_plank',
          isWorkTimer: true,
          workSetId: 'ps1',
        );
    container.read(restTimerProvider.notifier).tickOnceForTest();
    await tester.pump();
    expect(container.read(restTimerProvider).workCompletionSeq, 1);
    expect(container.read(restTimerProvider).lastCompletedWorkSetId, 'ps1');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
