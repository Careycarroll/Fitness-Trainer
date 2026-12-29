import 'package:fitness_trainer/data/assets/exercise_def.dart';
import 'package:fitness_trainer/data/db/app_database.dart';
import 'package:fitness_trainer/engine/busy_gym_rerouter.dart';
import 'package:fitness_trainer/ui/widgets/logger/busy_gym_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const bbSquat = ExerciseDef(
    id: 'back_squat',
    name: 'Back Squat',
    pattern: 'squat',
    primaryMuscles: ['quads'],
    equipment: ['barbell', 'rack'],
    isCompound: true,
  );
  const gobSquat = ExerciseDef(
    id: 'goblet_squat',
    name: 'Goblet Squat',
    pattern: 'squat',
    primaryMuscles: ['quads'],
    equipment: ['dumbbell'],
    isCompound: true,
  );

  final blocks = [
    const WorkoutBlock(
      id: 'b1',
      sessionId: 's1',
      orderIndex: 0,
      blockType: 'straight',
    ),
  ];
  final sets = [
    const LoggedSet(
      id: 'set1',
      sessionId: 's1',
      blockId: 'b1',
      exerciseId: 'back_squat',
      orderIndex: 0,
      setType: 'working',
      isComplete: 0,
      isPr: 0,
      updatedAt: '',
    ),
  ];
  final catalog = {bbSquat.id: bbSquat, gobSquat.id: gobSquat};

  testWidgets('locks station, toggles Swap to Defer, and applies', (tester) async {
    List<BusyGymRerouteAction>? applied;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BusyGymSheetContent(
            blocks: blocks,
            sets: sets,
            catalog: catalog,
            availableEquipment: const {'barbell', 'rack', 'dumbbell'},
            initialLocked: const {},
            onLockedChanged: (_) {},
            onClose: () {},
            onApply: (actions) => applied = actions,
          ),
        ),
      ),
    );

    await tester.tap(find.text('Squat / Power Rack'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Back Squat (1 left)'), findsOneWidget);
    expect(find.text('Goblet Squat'), findsOneWidget);

    await tester.tap(find.text('Defer'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Apply Re-Route (1)'));
    await tester.pumpAndSettle();

    expect(applied, isNotNull);
    expect(applied!.single.type, RerouteActionType.defer);
  });
}
