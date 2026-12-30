import 'dart:convert';
import 'dart:io';

import 'package:fitness_trainer/data/assets/exercise_def.dart';
import 'package:fitness_trainer/ui/widgets/anatomy/exercise_3d_preview.dart';
import 'package:fitness_trainer/ui/widgets/anatomy/exercise_3d_resolver.dart';
import 'package:fitness_trainer/ui/widgets/anatomy/exercise_3d_templates.dart';
import 'package:fitness_trainer/ui/widgets/anatomy/iso_math.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late List<ExerciseDef> catalog;

  setUpAll(() {
    final file = File('assets/data/exercises.seed.json');
    expect(file.existsSync(), isTrue, reason: 'exercises.seed.json must exist');
    final decoded = jsonDecode(file.readAsStringSync());
    final rawList = decoded is List
        ? decoded
        : (decoded as Map<String, dynamic>)['exercises'] as List<dynamic>;
    catalog = rawList
        .map((e) => ExerciseDef.fromJson(e as Map<String, dynamic>))
        .toList();
  });

  test('all 561 catalog exercises deterministically resolve to valid 3D specs', () {
    expect(catalog.length, greaterThanOrEqualTo(561));

    final usedTemplates = <String>{};
    for (final ex in catalog) {
      final spec = resolveExercise3dSpec(ex);
      expect(spec.id, ex.id);
      expect(spec.name, ex.name);
      expect(
        Exercise3dTemplates.byId.containsKey(spec.templateId),
        isTrue,
        reason: 'Unknown template ${spec.templateId} for ${ex.name}',
      );
      usedTemplates.add(spec.templateId);

      // Verify start, midpoint, and peak poses solve to finite 3D skeletons
      expect(spec.startPose.isFinite, isTrue, reason: '${ex.name} startPose');
      expect(spec.peakPose.isFinite, isTrue, reason: '${ex.name} peakPose');

      for (final t in const [0.0, 0.5, 1.0]) {
        final pose = IsoPose3d.lerp(spec.startPose, spec.peakPose, t);
        final skel = solveIsoSkeleton(pose);
        expect(skel.isFinite, isTrue, reason: '${ex.name} skeleton at t=$t');
      }

      // Verify deterministic output
      final spec2 = resolveExercise3dSpec(ex);
      expect(spec2.templateId, spec.templateId);
      expect(spec2.prop, spec.prop);
    }

    // Ensure a rich variety of templates are actually exercised across the catalog
    expect(usedTemplates.length, greaterThanOrEqualTo(30));
  });

  test('contrasting catalog exercises map to distinct templates and props', () {
    ExerciseDef findByName(String exact) => catalog.firstWhere(
          (e) => e.name == exact,
          orElse: () => throw StateError('Missing exercise: $exact'),
        );

    final convDl = resolveExercise3dSpec(findByName('Conventional Deadlift'));
    final sumoDl = resolveExercise3dSpec(findByName('Sumo Deadlift'));
    final rdl = resolveExercise3dSpec(findByName('Romanian Deadlift'));
    expect(convDl.templateId, 'hinge_conventional_deadlift');
    expect(sumoDl.templateId, 'hinge_sumo_deadlift');
    expect(rdl.templateId, 'hinge_rdl');
    expect(convDl.prop, IsoPropType.barbellHands);

    final flatBb = resolveExercise3dSpec(findByName('Barbell Bench Press'));
    final inclineDb = resolveExercise3dSpec(findByName('Incline Dumbbell Press'));
    final declineBb = resolveExercise3dSpec(findByName('Decline Barbell Press'));
    expect(flatBb.templateId, 'push_h_flat_bench');
    expect(flatBb.prop, IsoPropType.flatBenchBarbell);
    expect(inclineDb.templateId, 'push_h_incline_bench');
    expect(inclineDb.prop, IsoPropType.inclineBenchDumbbells);
    expect(declineBb.templateId, 'push_h_decline_bench');
    expect(declineBb.prop, IsoPropType.declineBenchBarbell);

    final pullUp = resolveExercise3dSpec(findByName('Pull-Up'));
    final latPd = resolveExercise3dSpec(findByName('Lat Pulldown'));
    expect(pullUp.templateId, 'pull_v_pullup');
    expect(pullUp.prop, IsoPropType.pullupBar);
    expect(latPd.templateId, 'pull_v_lat_pulldown');
    expect(latPd.prop, IsoPropType.cableHigh);

    final oneArmRow = resolveExercise3dSpec(findByName('Single-Arm Dumbbell Row'));
    final bbRow = resolveExercise3dSpec(findByName('Barbell Row'));
    expect(oneArmRow.templateId, 'pull_h_single_arm_row');
    expect(oneArmRow.prop, IsoPropType.dumbbellRightOnly);
    expect(bbRow.templateId, 'pull_h_bent_row');
    expect(bbRow.prop, IsoPropType.barbellHands);
  });

  test('all 22 canonical muscle tokens activate at least one anatomical region', () {
    const all22Muscles = [
      'glutes',
      'quads',
      'chest',
      'front_delts',
      'lats',
      'triceps',
      'abs',
      'hamstrings',
      'biceps',
      'traps',
      'mid_back',
      'forearms',
      'obliques',
      'calves',
      'rear_delts',
      'erectors',
      'hip_flexors',
      'side_delts',
      'adductors',
      'upper_back',
      'abductors',
      'neck',
    ];
    const regions = [
      'glutes',
      'torso_lower',
      'torso_mid',
      'torso_upper',
      'torso_traps',
      'neck',
      'shoulder_left',
      'upper_arm_left',
      'forearm_left',
      'thigh_left',
      'shin_left',
    ];
    const dirs = [
      (fwd: 0.9, side: 0.0),
      (fwd: -0.9, side: 0.0),
      (fwd: 0.0, side: 0.9),
      (fwd: 0.0, side: -0.9),
    ];

    final base = Exercise3dTemplates.byId['squat_back']!;
    for (final muscle in all22Muscles) {
      final spec = base.copyWith(primaryMuscles: {muscle});
      var matched = false;
      for (final region in regions) {
        for (final d in dirs) {
          if (resolveAnatomicalActivation(
                spec: spec,
                region: region,
                fwdDot: d.fwd,
                sideDot: d.side,
              ) >=
              0.99) {
            matched = true;
            break;
          }
        }
        if (matched) break;
      }
      expect(matched, isTrue, reason: 'Muscle token "$muscle" did not activate any 3D region');
    }
  });

  testWidgets('Exercise3dPreview renders ~1,200-tri Smooth mesh with controls',
      (tester) async {
    final sample = catalog.firstWhere((e) => e.name == 'Conventional Deadlift');
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Exercise3dPreview(exercise: sample, height: 220),
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.text('1×'), findsOneWidget);
    expect(find.text('3/4 Iso'), findsOneWidget);
    expect(find.text('Front'), findsOneWidget);
    expect(find.text('Side'), findsOneWidget);

    // Pause animation cleanly
    await tester.tap(find.byTooltip('Pause animation'));
    await tester.pump();
    expect(find.byTooltip('Play animation'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
