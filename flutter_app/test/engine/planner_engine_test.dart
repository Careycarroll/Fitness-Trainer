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

  group('Combinatorial workout quality & invariant matrix', () {
    Map<String, Set<String>> buildGymScenarios() => <String, Set<String>>{
          'Commercial Gym': defs.equipmentProfiles
              .firstWhere((p) => p.id == 'commercial-gym')
              .available
              .toSet(),
          'Home / Garage': defs.equipmentProfiles
              .firstWhere((p) => p.id == 'home-garage')
              .available
              .toSet(),
          'Hotel Gym': {
            'bodyweight',
            'dumbbell',
            'bench',
            'cable',
            'pullup_bar',
            'treadmill',
            'stationary_bike',
            'bands',
          },
          'Dumbbells Only': {'bodyweight', 'dumbbell', 'bench'},
          'Bodyweight Only': {'bodyweight'},
        };

    test('every style x daysPerWeek x gym profile produces valid, equipment-safe workouts', () {
      final gymScenarios = buildGymScenarios();
      final exMap = {for (final e in defs.exercises) e.id: e};
      var totalProgramsChecked = 0;

      for (final style in defs.styles) {
        final primaryAnchorIds =
            style.primaryLifts.values.expand((v) => v).toSet();
        for (final days in const [2, 3, 4, 5, 6]) {
          for (final entry in gymScenarios.entries) {
            final gymName = entry.key;
            final equip = entry.value;
            final effectiveEquip = {...equip, 'bodyweight'};

            final prog = PlannerEngine.generate(
              PlanRequest(
                styleId: style.id,
                availableEquipment: equip,
                daysPerWeek: days,
                blockWeeks: 4,
                skillLevel: 2,
                liftVariance: 50,
                seed: 100 + days,
              ),
              defs,
            );
            totalProgramsChecked++;

            expect(prog.weeks.length, 4,
                reason: '${style.id} / $days d / $gymName should have 4 weeks');
            expect(prog.weeks.last.isDeload, isTrue,
                reason: 'Week 4 of a 4-week block must be a deload');

            for (final week in prog.weeks) {
              expect(week.sessions, isNotEmpty,
                  reason: '${style.id} / $days d / $gymName W${week.week} has no sessions');

              for (final sess in week.sessions) {
                final items = sess.blocks.expand((b) => b.items).toList();
                // For full commercial/home gyms, every session must have exercises
                if (gymName == 'Commercial Gym' || gymName == 'Home / Garage') {
                  expect(items, isNotEmpty,
                      reason:
                          'Empty session "${sess.dayLabel}" for ${style.id} / $days d / $gymName');
                }

                // Every generated exercise must strictly obey equipment, skill, and valid set/rep bounds
                for (final item in items) {
                  final ex = exMap[item.exerciseId];
                  expect(ex, isNotNull, reason: 'Unknown exerciseId ${item.exerciseId}');
                  if (!primaryAnchorIds.contains(ex!.id)) {
                    expect(ex.skill, lessThanOrEqualTo(2),
                        reason: '${ex.id} exceeds requested skillLevel 2');
                  }
                  expect(
                    ex.equipment.every(effectiveEquip.contains),
                    isTrue,
                    reason:
                        '${ex.id} requires ${ex.equipment} which is missing from $gymName ($equip)',
                  );
                  expect(item.setCount, greaterThan(0),
                      reason: '${ex.id} has non-positive setCount');
                  if (item.trackingType == 'time') {
                    expect(item.durationSec ?? 0, greaterThan(0),
                        reason: 'Time exercise ${ex.id} missing durationSec');
                  } else {
                    expect(item.reps ?? 0, greaterThan(0),
                        reason: 'Load exercise ${ex.id} missing reps');
                  }
                }
              }
            }
          }
        }
      }

      expect(totalProgramsChecked, greaterThanOrEqualTo(50));
    });

    test('deload week reduces total sets and raises average RIR on load programs', () {
      final loadStyles = defs.styles.where((s) => s.domain == 'load').take(4);
      for (final style in loadStyles) {
        final prog = PlannerEngine.generate(
          PlanRequest(
            styleId: style.id,
            equipmentProfileId: 'commercial-gym',
            daysPerWeek: 4,
            blockWeeks: 4,
            skillLevel: 2,
            seed: 42,
          ),
          defs,
        );
        int weekSets(GeneratedWeek w) => w.sessions
            .expand((s) => s.blocks)
            .expand((b) => b.items)
            .fold<int>(0, (sum, i) => sum + i.setCount);

        double avgRir(GeneratedWeek w) {
          final items = w.sessions.expand((s) => s.blocks).expand((b) => b.items).toList();
          if (items.isEmpty) return 0;
          return items.fold<int>(0, (s, i) => s + i.rir) / items.length;
        }

        final normalSets = weekSets(prog.weeks[0]);
        final deloadSets = weekSets(prog.weeks[3]);
        expect(deloadSets, lessThan(normalSets),
            reason: '${style.id}: deload sets ($deloadSets) should be < week 1 sets ($normalSets)');
        expect(avgRir(prog.weeks[3]), greaterThan(avgRir(prog.weeks[0])),
            reason: '${style.id}: deload RIR should be higher (easier) than week 1');
      }
    });

    test('no duplicate exercises within the same load session on commercial gym', () {
      for (final style in defs.styles.where((s) => s.domain == 'load')) {
        final prog = PlannerEngine.generate(
          PlanRequest(
            styleId: style.id,
            equipmentProfileId: 'commercial-gym',
            daysPerWeek: 4,
            blockWeeks: 2,
            skillLevel: 2,
            seed: 777,
          ),
          defs,
        );
        for (final w in prog.weeks) {
          for (final s in w.sessions) {
            final ids = s.blocks.expand((b) => b.items).map((i) => i.exerciseId).toList();
            expect(ids.toSet().length, ids.length,
                reason: 'Duplicate exercise in ${style.id} / ${s.dayLabel}: $ids');
          }
        }
      }
    });

    test('Daily WOD (HIIT & CrossFit) respects equipment across gym profiles and durations', () {
      final gymScenarios = buildGymScenarios();
      final exMap = {for (final e in defs.exercises) e.id: e};
      for (final entry in gymScenarios.entries) {
        final gymName = entry.key;
        final equip = entry.value;
        final effectiveEquip = {...equip, 'bodyweight'};

        for (final mins in const [12, 15, 20, 30, 45, 60]) {
          final (wod, desc) = PlannerEngine.generateDailyWod(
            track: 'hiit',
            sessionMinutes: mins,
            benchmarkId: 'daily',
            equipmentProfileId: 'custom',
            availableEquipment: equip,
            skillLevel: 2,
            seed: mins + 7,
            defs: defs,
          );
          final items = wod.blocks.expand((b) => b.items).toList();
          expect(items, isNotEmpty, reason: 'Empty HIIT WOD for $gymName / ${mins}m');
          expect(desc, isNotEmpty);
          for (final item in items) {
            final ex = exMap[item.exerciseId];
            expect(ex, isNotNull);
            expect(ex!.equipment.every(effectiveEquip.contains), isTrue,
                reason: 'HIIT WOD picked ${ex.id} requiring ${ex.equipment} not in $gymName');
          }
        }

        // CrossFit daily benchmark should prefer an equipment-matching benchmark when one exists
        final (cfWod, cfDesc) = PlannerEngine.generateDailyWod(
          track: 'crossfit',
          sessionMinutes: 20,
          benchmarkId: 'daily',
          equipmentProfileId: 'custom',
          availableEquipment: equip,
          skillLevel: 2,
          seed: 19,
          defs: defs,
        );
        expect(cfWod.blocks.expand((b) => b.items), isNotEmpty,
            reason: 'Empty CrossFit WOD for $gymName');
        expect(cfDesc, isNotEmpty);
      }
    });
  });

  group('Powerlifting primary lift anchors (#297)', () {
    test('powerlifting-4 pins squat, bench, and deadlift across skill levels, variances, and seeds', () {
      for (final skill in const [1, 2, 3]) {
        for (final variance in const [15, 50, 90]) {
          for (final seed in const [1, 42, 1337]) {
            final prog = PlannerEngine.generate(
              PlanRequest(
                styleId: 'powerlifting',
                splitId: 'powerlifting-4',
                equipmentProfileId: 'commercial-gym',
                daysPerWeek: 4,
                blockWeeks: 2,
                skillLevel: skill,
                liftVariance: variance,
                seed: seed,
              ),
              defs,
            );
            for (final week in prog.weeks) {
              expect(week.sessions[0].blocks.first.items.first.exerciseId,
                  'back-squat',
                  reason: 'skill=$skill v=$variance seed=$seed w=${week.week} Day 1 Squat');
              expect(week.sessions[1].blocks.first.items.first.exerciseId,
                  'barbell-bench-press',
                  reason: 'skill=$skill v=$variance seed=$seed w=${week.week} Day 2 Bench');
              expect(week.sessions[2].blocks.first.items.first.exerciseId,
                  'conventional-deadlift',
                  reason: 'skill=$skill v=$variance seed=$seed w=${week.week} Day 3 Deadlift');

              // Day 1 accessories must not steal conventional-deadlift before Day 3
              final day1Accessories = week.sessions[0].blocks
                  .skip(1)
                  .expand((b) => b.items)
                  .map((i) => i.exerciseId);
              expect(day1Accessories, isNot(contains('conventional-deadlift')),
                  reason: 'skill=$skill v=$variance seed=$seed w=${week.week} Day 1 accessories');
            }
          }
        }
      }
    });

    test('powerlifting scales competition lift load and form margin by skill level', () {
      GeneratedSetSpec mainSquat(int skill) => PlannerEngine.generate(
            PlanRequest(
              styleId: 'powerlifting',
              splitId: 'powerlifting-4',
              equipmentProfileId: 'commercial-gym',
              daysPerWeek: 4,
              blockWeeks: 4,
              skillLevel: skill,
              seed: 42,
            ),
            defs,
          ).weeks.first.sessions.first.blocks.first.items.first;

      final beg = mainSquat(1);
      final intm = mainSquat(2);
      final adv = mainSquat(3);

      expect(beg.exerciseId, 'back-squat');
      expect(intm.exerciseId, 'back-squat');
      expect(adv.exerciseId, 'back-squat');

      expect(beg.intensityPct, isNotNull);
      expect(intm.intensityPct, isNotNull);
      expect(adv.intensityPct, isNotNull);
      expect(beg.intensityPct!, lessThan(intm.intensityPct!));
      expect(intm.intensityPct!, lessThan(adv.intensityPct!));
      expect(beg.reps!, greaterThanOrEqualTo(intm.reps!));
      expect(intm.reps!, greaterThanOrEqualTo(adv.reps!));
      expect(beg.rir, greaterThanOrEqualTo(adv.rir));
      expect(beg.rir, greaterThanOrEqualTo(2));
    });

    test('powerlifting on full-body-3 pins squat, bench, and deadlift at all skill levels', () {
      for (final skill in const [1, 2, 3]) {
        final prog = PlannerEngine.generate(
          PlanRequest(
            styleId: 'powerlifting',
            splitId: 'full-body-3',
            equipmentProfileId: 'commercial-gym',
            daysPerWeek: 3,
            blockWeeks: 2,
            skillLevel: skill,
            seed: 42,
          ),
          defs,
        );
        for (final week in prog.weeks) {
          final weekIds = week.sessions
              .expand((s) => s.blocks)
              .expand((b) => b.items)
              .map((i) => i.exerciseId)
              .toSet();
          expect(weekIds, containsAll(const ['back-squat', 'barbell-bench-press', 'conventional-deadlift']),
              reason: 'skill=$skill w=${week.week} missing big-3 lift on full-body-3');
        }
      }
    });

    test('dumbbells-only powerlifting falls back cleanly without empty blocks', () {
      final prog = PlannerEngine.generate(
        const PlanRequest(
          styleId: 'powerlifting',
          splitId: 'powerlifting-4',
          equipmentProfileId: 'custom',
          availableEquipment: {'bodyweight', 'dumbbell', 'bench'},
          daysPerWeek: 4,
          blockWeeks: 1,
          seed: 99,
        ),
        defs,
      );
      final week = prog.weeks.first;
      expect(week.sessions[1].blocks.first.items.first.exerciseId,
          'dumbbell-bench-press');
      for (final s in week.sessions) {
        expect(s.blocks.expand((b) => b.items), isNotEmpty);
      }
    });

    test('powerlifting anchor selection is deterministic for identical request and seed', () {
      const req = PlanRequest(
        styleId: 'powerlifting',
        splitId: 'powerlifting-4',
        equipmentProfileId: 'commercial-gym',
        daysPerWeek: 4,
        blockWeeks: 2,
        liftVariance: 75,
        seed: 2026,
      );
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
      expect(ids1, equals(ids2));
    });
  });
}
