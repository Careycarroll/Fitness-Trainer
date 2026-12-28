import 'dart:convert';
import 'dart:io';

import 'package:fitness_trainer/data/assets/exercise_def.dart';
import 'package:fitness_trainer/data/models/backup_payload.dart';
import 'package:fitness_trainer/engine/engine_defs.dart';
import 'package:fitness_trainer/engine/engine_models.dart';
import 'package:fitness_trainer/engine/planner_engine.dart';
import 'package:flutter_test/flutter_test.dart';

EngineDefs _loadRealDefs() {
  Map<String, dynamic> readJson(String name) =>
      jsonDecode(File('assets/data/$name').readAsStringSync()) as Map<String, dynamic>;

  final exercises = (readJson('exercises.seed.json')['exercises'] as List<dynamic>)
      .map((e) => ExerciseDef.fromJson(e as Map<String, dynamic>))
      .toList();
  final styles = (readJson('styles.json')['styles'] as List<dynamic>)
      .map((e) => StyleDef.fromJson(e as Map<String, dynamic>))
      .toList();
  final splits = (readJson('splits.json')['splits'] as List<dynamic>)
      .map((e) => SplitDef.fromJson(e as Map<String, dynamic>))
      .toList();
  final profiles = (readJson('equipment.json')['profiles'] as List<dynamic>)
      .map((e) => BackupProfile.fromJson(e as Map<String, dynamic>))
      .toList();
  final benchmarks = (readJson('benchmarks.json')['benchmarks'] as List<dynamic>)
      .map((e) => BenchmarkDef.fromJson(e as Map<String, dynamic>))
      .toList();
  final landmarks = (readJson('landmarks.json')['landmarks'] as Map<String, dynamic>)
      .map((k, v) => MapEntry(k, VolumeLandmarkDef.fromJson(v as Map<String, dynamic>)));
  final flows = (readJson('mobility-flows.json')['flows'] as List<dynamic>? ?? [])
      .map((e) => MobilityFlowDef.fromJson(e as Map<String, dynamic>))
      .toList();
  final staticProgs = (readJson('static_programs.json')['programs'] as List<dynamic>? ?? [])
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
  late EngineDefs defs;

  setUpAll(() {
    defs = _loadRealDefs();
  });

  test('generate is deterministic for identical request and seed', () {
    const req = PlanRequest(seed: 1234, blockWeeks: 2, daysPerWeek: 4);
    final p1 = PlannerEngine.generate(req, defs);
    final p2 = PlannerEngine.generate(req, defs);

    final ids1 = p1.weeks
        .expand((w) => w.sessions)
        .expand((s) => s.blocks)
        .expand((b) => b.items)
        .map((i) => i.exerciseId)
        .toList();
    final ids2 = p2.weeks
        .expand((w) => w.sessions)
        .expand((s) => s.blocks)
        .expand((b) => b.items)
        .map((i) => i.exerciseId)
        .toList();

    expect(ids1, isNotEmpty);
    expect(ids1, equals(ids2));
  });

  test('avoidJoints excludes matching exercises in generate and generateDailyWod', () {
    final exMap = {for (final e in defs.exercises) e.id: e};
    const avoided = {'knee', 'lower_back'};

    final prog = PlannerEngine.generate(
      const PlanRequest(avoidJoints: avoided, blockWeeks: 2, seed: 77),
      defs,
    );
    final progIds = prog.weeks
        .expand((w) => w.sessions)
        .expand((s) => s.blocks)
        .expand((b) => b.items)
        .map((i) => i.exerciseId);
    for (final id in progIds) {
      expect(exMap[id]?.jointLoad.any(avoided.contains) ?? false, isFalse,
          reason: '$id loads an avoided joint');
    }

    final (wod, _) = PlannerEngine.generateDailyWod(
      track: 'hiit',
      sessionMinutes: 30,
      benchmarkId: 'daily',
      equipmentProfileId: 'commercial-gym',
      skillLevel: 2,
      seed: 42,
      defs: defs,
      avoidJoints: avoided,
    );
    final wodIds = wod.blocks.expand((b) => b.items).map((i) => i.exerciseId);
    for (final id in wodIds) {
      expect(exMap[id]?.jointLoad.any(avoided.contains) ?? false, isFalse,
          reason: '$id loads an avoided joint in HIIT WOD');
    }
  });

  test('load, time, and mobility styles all generate non-empty sessions', () {
    final loadStyle = defs.styles.firstWhere((s) => s.domain == 'load');
    final timeStyle = defs.styles.firstWhere((s) => s.domain == 'time');
    final mobStyle = defs.styles.firstWhere((s) => s.domain == 'mobility');

    for (final style in [loadStyle, timeStyle, mobStyle]) {
      final prog = PlannerEngine.generate(
        PlanRequest(styleId: style.id, blockWeeks: 1, daysPerWeek: 2, seed: 99),
        defs,
      );
      expect(prog.weeks, isNotEmpty);
      expect(prog.weeks.first.sessions, isNotEmpty);
      expect(prog.weeks.first.sessions.first.blocks, isNotEmpty);
    }
  });

  test('computeWeeklyVolume classifies landmarks and counts secondary at 0.5x', () {
    const exA = ExerciseDef(
      id: 'ex-a',
      name: 'Ex A',
      primaryMuscles: ['quads'],
      secondaryMuscles: ['glutes'],
    );
    final exMap = {'ex-a': exA};
    final landmarks = {
      'quads': const VolumeLandmarkDef(mv: 4, mev: 8, mav: 14, mrv: 18),
      'glutes': const VolumeLandmarkDef(mv: 4, mev: 8, mav: 14, mrv: 18),
      'calves': const VolumeLandmarkDef(mv: 4, mev: 8, mav: 14, mrv: 18),
    };
    const sessions = [
      GeneratedSession(
        dayLabel: 'Mon',
        blocks: [
          GeneratedBlock(
            items: [
              GeneratedSetSpec(
                exerciseId: 'ex-a',
                exerciseName: 'Ex A',
                trackingType: 'weight_reps',
                setCount: 10,
              ),
            ],
          ),
        ],
      ),
    ];

    final vol = PlannerEngine.computeWeeklyVolume(sessions, exMap, landmarks);
    expect(vol['quads']?.total, 10.0);
    expect(vol['quads']?.verdict, 'productive');
    expect(vol['glutes']?.total, 5.0);
    expect(vol['glutes']?.verdict, 'maintenance');
    expect(vol['calves']?.total, 0.0);
    expect(vol['calves']?.verdict, 'untrained');
  });

  test('static_programs.json parses cleanly into StaticProgramDef list', () {
    expect(defs.staticPrograms, isNotEmpty);
    expect(defs.staticPrograms.first.weeks, isNotEmpty);
  });
}
