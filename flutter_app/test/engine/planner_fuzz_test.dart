import 'dart:io';

import 'package:fitness_trainer/engine/engine_defs.dart';
import 'package:fitness_trainer/engine/engine_models.dart';
import 'package:fitness_trainer/engine/planner_engine.dart';
import 'package:fitness_trainer/engine/seeded_rng.dart';
import 'package:flutter_test/flutter_test.dart';

Directory _resolveDataDir() {
  final direct = Directory('assets/data');
  if (direct.existsSync()) return direct;
  final nested = Directory('flutter_app/assets/data');
  if (nested.existsSync()) return nested;
  throw StateError('Unable to locate assets/data from ${Directory.current.path}');
}

int _randInt(SeededRng rng, int min, int maxInclusive) {
  final span = maxInclusive - min + 1;
  return min + (rng.next() * span).floor().clamp(0, span - 1);
}

void main() {
  late EngineDefs defs;

  setUpAll(() async {
    defs = await EngineDefs.loadFromDirectory(_resolveDataDir());
  });

  test('160 seeded PlannerEngine.generate runs satisfy safety, bounds, deload & determinism invariants', () {
    final rng = SeededRng(20261229);
    final exById = {for (final ex in defs.exercises) ex.id: ex};
    const joints = ['shoulder', 'elbow', 'wrist', 'lower_back', 'hip', 'knee', 'ankle'];
    const minuteOptions = <int?>[null, 20, 30, 45, 60];
    final commercial = defs.equipmentProfiles
        .firstWhere(
          (p) => p.id == 'commercial-gym',
          orElse: () => defs.equipmentProfiles.first,
        )
        .available
        .toSet();
    final equipPresets = <Set<String>>[
      commercial,
      {'barbell', 'rack', 'bench', 'dumbbell', 'bodyweight'},
      {'dumbbell', 'bench', 'bodyweight'},
      {'kettlebell', 'bodyweight'},
      const <String>{}, // Bodyweight-only
    ];

    for (var i = 0; i < 160; i++) {
      final seed = 1000 + i * 37;
      final style = rng.pick(defs.styles)!;
      final daysPerWeek = _randInt(rng, 1, 7);
      final blockWeeks = _randInt(rng, 1, 12);
      final skillLevel = _randInt(rng, 1, 4);
      final liftVariance = _randInt(rng, 0, 100);
      final startWithDeload = rng.next() < 0.3;
      final enableMesocycleRamp = rng.next() < 0.7;
      final lockWeekExercises = rng.next() < 0.7;
      final targetSessionMinutes = rng.pick(minuteOptions);
      final availableEquip = Set<String>.from(rng.pick(equipPresets)!);
      final avoidCount = _randInt(rng, 0, 3);
      final avoidJoints = <String>{};
      for (var j = 0; j < avoidCount; j++) {
        avoidJoints.add(rng.pick(joints)!);
      }
      final known1RmKg = rng.next() < 0.5
          ? const <String, double>{}
          : const <String, double>{
              'barbell-back-squat': 140.0,
              'barbell-bench-press': 100.0,
              'barbell-deadlift': 170.0,
              'barbell-overhead-press': 65.0,
            };

      final req = PlanRequest(
        styleId: style.id,
        availableEquipment: availableEquip,
        daysPerWeek: daysPerWeek,
        blockWeeks: blockWeeks,
        skillLevel: skillLevel,
        avoidJoints: avoidJoints,
        liftVariance: liftVariance,
        seed: seed,
        enableMesocycleRamp: enableMesocycleRamp,
        lockWeekExercises: lockWeekExercises,
        startWithDeload: startWithDeload,
        known1RmKg: known1RmKg,
        targetSessionMinutes: targetSessionMinutes,
      );

      final ctx =
          'iter=$i seed=$seed style=${style.id} domain=${style.domain} '
          'days=$daysPerWeek weeks=$blockWeeks skill=$skillLevel '
          'equip=${availableEquip.length} avoid=$avoidJoints';

      final prog = PlannerEngine.generate(req, defs);
      final prog2 = PlannerEngine.generate(req, defs);

      // 1. Structure & valid numeric bounds.
      expect(prog.weeks.length, req.blockWeeks.clamp(1, 12), reason: ctx);
      expect(prog2.weeks.length, prog.weeks.length, reason: 'determinism weeks: $ctx');

      // 2. Deload placement invariants.
      if (blockWeeks >= 4 && !startWithDeload) {
        expect(prog.weeks.last.isDeload, isTrue, reason: 'end deload: $ctx');
      }
      if (startWithDeload && blockWeeks >= 2) {
        expect(prog.weeks.first.isDeload, isTrue, reason: 'start deload: $ctx');
      }

      for (var wIdx = 0; wIdx < prog.weeks.length; wIdx++) {
        final w1 = prog.weeks[wIdx];
        final w2 = prog2.weeks[wIdx];
        expect(w1.isDeload, w2.isDeload, reason: 'determinism deload w$wIdx: $ctx');
        expect(w1.sessions.length, w2.sessions.length, reason: 'determinism sessions w$wIdx: $ctx');

        for (var sIdx = 0; sIdx < w1.sessions.length; sIdx++) {
          final s1 = w1.sessions[sIdx];
          final s2 = w2.sessions[sIdx];
          expect(s1.dayLabel.trim(), isNotEmpty, reason: 'empty dayLabel: $ctx');
          expect(s1.blocks.length, s2.blocks.length, reason: 'determinism blocks: $ctx');

          for (var bIdx = 0; bIdx < s1.blocks.length; bIdx++) {
            final b1 = s1.blocks[bIdx];
            final b2 = s2.blocks[bIdx];
            expect(b1.items.length, b2.items.length, reason: 'determinism items: $ctx');

            for (var eIdx = 0; eIdx < b1.items.length; eIdx++) {
              final it1 = b1.items[eIdx];
              final it2 = b2.items[eIdx];

              // Determinism check.
              expect(it1.exerciseId, it2.exerciseId, reason: 'determinism exId: $ctx');
              expect(it1.setCount, it2.setCount, reason: 'determinism setCount: $ctx');
              expect(it1.reps, it2.reps, reason: 'determinism reps: $ctx');
              expect(
                it1.targetWeightKg,
                it2.targetWeightKg,
                reason: 'determinism targetWeightKg: $ctx',
              );

              // Numeric validity check.
              expect(it1.setCount, greaterThanOrEqualTo(0), reason: ctx);
              if (it1.reps != null) {
                expect(it1.reps!, greaterThanOrEqualTo(0), reason: ctx);
              }
              if (it1.durationSec != null) {
                expect(it1.durationSec!, greaterThanOrEqualTo(0), reason: ctx);
              }
              expect(it1.restSec, greaterThanOrEqualTo(0), reason: ctx);
              expect(it1.rir, greaterThanOrEqualTo(0), reason: ctx);
              if (it1.targetWeightKg != null) {
                expect(it1.targetWeightKg!.isFinite, isTrue, reason: ctx);
                expect(it1.targetWeightKg!, greaterThanOrEqualTo(0), reason: ctx);
              }

              // Catalog & safety check.
              final ex = exById[it1.exerciseId];
              expect(ex, isNotNull, reason: 'missing exerciseId ${it1.exerciseId}: $ctx');
              if (ex != null) {
                expect(
                  ex.jointLoad.every((j) => !avoidJoints.contains(j)),
                  isTrue,
                  reason: 'violated avoidJoints on ${ex.id} (${ex.jointLoad}): $ctx',
                );
                if (style.domain == 'load') {
                  final primaryAnchorPool =
                      style.primaryLifts.values.expand((v) => v).toSet();
                  expect(ex.selectable, isTrue, reason: 'unselectable ${ex.id}: $ctx');
                  expect(
                    ex.skill <= skillLevel || primaryAnchorPool.contains(ex.id),
                    isTrue,
                    reason: 'skill ${ex.skill} > $skillLevel on ${ex.id}: $ctx',
                  );
                }
              }
            }
          }
        }
      }
    }
  });

  test('60 seeded PlannerEngine.generateDailyWod runs return non-empty valid sessions', () {
    final rng = SeededRng(99887766);
    const tracks = ['hiit', 'crossfit'];
    const minutesList = [12, 15, 20, 30, 45, 60];
    const joints = ['shoulder', 'knee', 'lower_back', 'wrist'];
    final commercial = defs.equipmentProfiles.first.available.toSet();

    for (var i = 0; i < 60; i++) {
      final seed = 5000 + i * 19;
      final track = rng.pick(tracks)!;
      final mins = rng.pick(minutesList)!;
      final skill = _randInt(rng, 1, 3);
      final equip = rng.next() < 0.25
          ? const <String>{'bodyweight'}
          : (rng.next() < 0.5 ? {'dumbbell', 'kettlebell', 'bodyweight'} : commercial);
      final avoid = rng.next() < 0.5 ? const <String>{} : {rng.pick(joints)!};

      final (session, desc) = PlannerEngine.generateDailyWod(
        track: track,
        sessionMinutes: mins,
        benchmarkId: 'daily',
        equipmentProfileId: 'commercial-gym',
        availableEquipment: equip,
        skillLevel: skill,
        seed: seed,
        defs: defs,
        avoidJoints: avoid,
      );

      final ctx = 'wod iter=$i seed=$seed track=$track mins=$mins avoid=$avoid';
      expect(session.blocks, isNotEmpty, reason: ctx);
      expect(desc.trim(), isNotEmpty, reason: ctx);
      for (final b in session.blocks) {
        for (final it in b.items) {
          expect(it.setCount, greaterThanOrEqualTo(0), reason: ctx);
          expect(it.restSec, greaterThanOrEqualTo(0), reason: ctx);
          if (it.durationSec != null) {
            expect(it.durationSec!, greaterThanOrEqualTo(0), reason: ctx);
          }
        }
      }
    }
  });
}
