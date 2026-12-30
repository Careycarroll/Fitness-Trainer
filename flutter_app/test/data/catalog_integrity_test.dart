import 'dart:convert';
import 'dart:io';

import 'package:fitness_trainer/data/assets/exercise_def.dart';
import 'package:fitness_trainer/data/models/backup_payload.dart';
import 'package:fitness_trainer/engine/engine_defs.dart';
import 'package:fitness_trainer/engine/engine_models.dart';
import 'package:fitness_trainer/engine/planner_engine.dart';
import 'package:flutter_test/flutter_test.dart';

const _canonicalJoints = <String>{
  'knee',
  'lower_back',
  'shoulder',
  'elbow',
  'wrist',
  'hip',
  'neck',
};

Map<String, dynamic> _readJson(String name) =>
    jsonDecode(File('assets/data/$name').readAsStringSync()) as Map<String, dynamic>;

EngineDefs _loadRealDefs(List<ExerciseDef> exercises) {
  final styles = (_readJson('styles.json')['styles'] as List<dynamic>)
      .map((e) => StyleDef.fromJson(e as Map<String, dynamic>))
      .toList();
  final splits = (_readJson('splits.json')['splits'] as List<dynamic>)
      .map((e) => SplitDef.fromJson(e as Map<String, dynamic>))
      .toList();
  final profiles = (_readJson('equipment.json')['profiles'] as List<dynamic>)
      .map((e) => BackupProfile.fromJson(e as Map<String, dynamic>))
      .toList();
  final benchmarks = (_readJson('benchmarks.json')['benchmarks'] as List<dynamic>)
      .map((e) => BenchmarkDef.fromJson(e as Map<String, dynamic>))
      .toList();
  final landmarks = (_readJson('landmarks.json')['landmarks'] as Map<String, dynamic>)
      .map((k, v) => MapEntry(k, VolumeLandmarkDef.fromJson(v as Map<String, dynamic>)));
  final flows = (_readJson('mobility-flows.json')['flows'] as List<dynamic>? ?? [])
      .map((e) => MobilityFlowDef.fromJson(e as Map<String, dynamic>))
      .toList();
  final staticProgs = (_readJson('static_programs.json')['programs'] as List<dynamic>? ?? [])
      .map((e) => StaticProgramDef.fromJson(e as Map<String, dynamic>))
      .toList();

  return EngineDefs(
    exercises: exercises,
    styles: styles,
    splits: splits,
    equipmentProfiles: profiles,
    benchmarks: benchmarks,
    landmarks: landmarks,
    mobilityFlows: flows,
    staticPrograms: staticProgs,
  );
}

void main() {
  late List<ExerciseDef> exercises;
  late Map<String, dynamic> instructions;
  late EngineDefs defs;

  setUpAll(() {
    exercises = (_readJson('exercises.seed.json')['exercises'] as List<dynamic>)
        .map((e) => ExerciseDef.fromJson(e as Map<String, dynamic>))
        .toList();
    instructions =
        _readJson('instructions.json')['instructions'] as Map<String, dynamic>;
    defs = _loadRealDefs(exercises);
  });

  test('all 561 exercises have non-empty instruction steps', () {
    expect(exercises.length, 561);
    final missing = <String>[];
    for (final ex in exercises) {
      final entry = instructions[ex.id] as Map<String, dynamic>?;
      final steps = entry?['steps'] as List<dynamic>?;
      if (steps == null || steps.isEmpty) {
        missing.add(ex.id);
      }
    }
    expect(missing, isEmpty, reason: 'Missing instructions for: $missing');
  });

  test('compound rows have secondaryMuscles and non-mobility rows have canonical jointLoad', () {
    final missingCompoundSec = <String>[];
    final missingJointLoad = <String>[];
    final invalidJoints = <String>[];

    for (final ex in exercises) {
      if (ex.isCompound && ex.secondaryMuscles.isEmpty) {
        missingCompoundSec.add(ex.id);
      }
      if (ex.pattern != 'mobility' && ex.jointLoad.isEmpty) {
        missingJointLoad.add(ex.id);
      }
      for (final j in ex.jointLoad) {
        if (!_canonicalJoints.contains(j)) {
          invalidJoints.add('${ex.id}:$j');
        }
      }
    }

    expect(missingCompoundSec, isEmpty);
    expect(missingJointLoad, isEmpty);
    expect(invalidJoints, isEmpty);
  });

  test('avoidJoints knee excludes previously untagged knee-loaded lifts', () {
    const blocked = {
      'leg-press',
      'goblet-squat',
      'bulgarian-split-squat',
      'safety-bar-squat',
    };
    for (final style in const ['hypertrophy', 'strength', 'powerlifting']) {
      for (final seed in const [1, 42, 77]) {
        final plan = PlannerEngine.generate(
          PlanRequest(
            styleId: style,
            avoidJoints: const {'knee'},
            blockWeeks: 2,
            daysPerWeek: 4,
            seed: seed,
          ),
          defs,
        );
        final usedIds = plan.weeks
            .expand((w) => w.sessions)
            .expand((s) => s.blocks)
            .expand((b) => b.items)
            .map((i) => i.exerciseId)
            .toSet();
        expect(usedIds.intersection(blocked), isEmpty,
            reason: 'style=$style seed=$seed leaked knee-loaded exercise');
      }
    }
  });
}
