import 'dart:math' as math;

import '../data/assets/exercise_def.dart';
import 'engine_defs.dart';
import 'engine_models.dart';
import 'seeded_rng.dart';

class TimeCrunchResult {
  final GeneratedSession session;
  final int estimatedMinutes;
  final int originalMinutes;
  final int supersetCount;
  final int setsTrimmed;
  final List<String> notes;

  const TimeCrunchResult({
    required this.session,
    required this.estimatedMinutes,
    required this.originalMinutes,
    required this.supersetCount,
    required this.setsTrimmed,
    this.notes = const [],
  });
}

class TimeCrunchEngine {
  static const Set<String> _heavySetupEquip = {
    'barbell',
    'rack',
    'trap_bar',
    'smith_machine',
    'leg_press',
    'hack_squat',
  };

  static int _setupSecondsFor(Iterable<GeneratedSetSpec> items, Map<String, ExerciseDef> catalog) {
    for (final it in items) {
      final ex = catalog[it.exerciseId];
      if (ex != null && ex.equipment.any(_heavySetupEquip.contains)) {
        return 60;
      }
    }
    return 30;
  }

  static int _workSecondsFor(GeneratedSetSpec item) =>
      item.durationSec ?? math.max(25, (item.reps ?? 10) * 4);

  static int estimateSessionMinutes(
    GeneratedSession session,
    Map<String, ExerciseDef> catalog,
  ) {
    var totalSeconds = 0;
    for (final blk in session.blocks) {
      if (blk.items.isEmpty) continue;
      final setupSec = _setupSecondsFor(blk.items, catalog);
      if (blk.blockType == 'superset' && blk.items.length >= 2) {
        final a = blk.items[0];
        final b = blk.items[1];
        final rounds = math.max(a.setCount, b.setCount);
        final roundWork = _workSecondsFor(a) + 15 + _workSecondsFor(b);
        final roundRest = b.restSec;
        totalSeconds += rounds * roundWork + math.max(0, rounds - 1) * roundRest + setupSec;
      } else {
        for (final it in blk.items) {
          final sets = math.max(1, it.setCount);
          totalSeconds +=
              sets * _workSecondsFor(it) + math.max(0, sets - 1) * it.restSec;
        }
        totalSeconds += setupSec;
      }
    }
    return (totalSeconds / 60.0).ceil();
  }

  static int pairScore(ExerciseDef a, ExerciseDef b) {
    // Hard disqualifiers
    if (a.fatigueCost >= 4 && b.fatigueCost >= 4) return -1000;
    if (a.primaryMuscles.toSet().intersection(b.primaryMuscles.toSet()).isNotEmpty) {
      return -1000;
    }

    var score = 0;
    final pa = a.pattern;
    final pb = b.pattern;
    final ma = a.primaryMuscles.toSet();
    final mb = b.primaryMuscles.toSet();

    if ((pa == 'push_h' && pb == 'pull_h') || (pa == 'pull_h' && pb == 'push_h')) {
      score = 100;
    } else if ((pa == 'push_v' && pb == 'pull_v') || (pa == 'pull_v' && pb == 'push_v')) {
      score = 100;
    } else if ((ma.contains('biceps') && mb.contains('triceps')) ||
        (ma.contains('triceps') && mb.contains('biceps'))) {
      score = 90;
    } else if (((ma.contains('quads') && mb.contains('hamstrings')) ||
            (ma.contains('hamstrings') && mb.contains('quads'))) &&
        math.min(a.fatigueCost, b.fatigueCost) <= 3) {
      score = 85;
    } else if ((_isUpper(pa) && _isCoreOrCarry(pb)) ||
        (_isCoreOrCarry(pa) && _isUpper(pb))) {
      score = 70;
    } else if ((_isLower(pa) && (_isUpper(pb) || _isCoreOrCarry(pb))) ||
        (_isLower(pb) && (_isUpper(pa) || _isCoreOrCarry(pa)))) {
      score = 60;
    }

    if (score > 0) {
      final compactA = a.equipment.every((e) => e == 'dumbbell' || e == 'bodyweight' || e == 'cable');
      final compactB = b.equipment.every((e) => e == 'dumbbell' || e == 'bodyweight' || e == 'cable');
      if (compactA && compactB) score += 15;
      final heavyA = a.equipment.any((e) => e == 'barbell' || e == 'rack');
      final heavyB = b.equipment.any((e) => e == 'barbell' || e == 'rack');
      if (heavyA && heavyB && pa != pb) score -= 25;
    }

    return score;
  }

  static bool _isUpper(String p) =>
      p == 'push_h' || p == 'pull_h' || p == 'push_v' || p == 'pull_v' || p == 'isolation';
  static bool _isLower(String p) => p == 'squat' || p == 'hinge' || p == 'lunge';
  static bool _isCoreOrCarry(String p) => p == 'core' || p == 'carry';

  static int _supersetRestSec(ExerciseDef a, ExerciseDef b) {
    final combined = a.fatigueCost + b.fatigueCost;
    if (combined >= 6) return 90;
    if (combined >= 4) return 60;
    return 45;
  }

  static GeneratedSetSpec _copySpec(
    GeneratedSetSpec s, {
    int? setCount,
    int? restSec,
  }) =>
      GeneratedSetSpec(
        exerciseId: s.exerciseId,
        exerciseName: s.exerciseName,
        trackingType: s.trackingType,
        setCount: setCount ?? s.setCount,
        reps: s.reps,
        durationSec: s.durationSec,
        restSec: restSec ?? s.restSec,
        rir: s.rir,
        intensityPct: s.intensityPct,
        isAmrap: s.isAmrap,
        setRamps: s.setRamps,
        targetWeightKg: s.targetWeightKg,
        progressionNote: s.progressionNote,
      );

  static TimeCrunchResult compressSession(
    GeneratedSession session,
    Map<String, ExerciseDef> catalog, {
    required int targetMinutes,
  }) {
    final originalMinutes = estimateSessionMinutes(session, catalog);
    final items = <GeneratedSetSpec>[];
    for (final b in session.blocks) {
      items.addAll(b.items);
    }

    final used = List<bool>.filled(items.length, false);
    final blocks = <GeneratedBlock>[];
    var supersetCount = 0;

    // Greedy antagonist pairing
    for (var i = 0; i < items.length; i++) {
      if (used[i]) continue;
      final exA = catalog[items[i].exerciseId];
      if (exA == null) continue;
      var bestJ = -1;
      var bestScore = 49;
      for (var j = i + 1; j < items.length; j++) {
        if (used[j]) continue;
        final exB = catalog[items[j].exerciseId];
        if (exB == null) continue;
        final s = pairScore(exA, exB);
        if (s > bestScore) {
          bestScore = s;
          bestJ = j;
        }
      }
      if (bestJ >= 0) {
        used[i] = true;
        used[bestJ] = true;
        final exB = catalog[items[bestJ].exerciseId]!;
        final eqSets = math.max(2, math.min(items[i].setCount, items[bestJ].setCount));
        final roundRest = _supersetRestSec(exA, exB);
        final letter = String.fromCharCode(65 + supersetCount);
        blocks.add(
          GeneratedBlock(
            blockType: 'superset',
            title: 'Superset $letter · ${exA.name} / ${exB.name}',
            items: [
              _copySpec(items[i], setCount: eqSets, restSec: 15),
              _copySpec(items[bestJ], setCount: eqSets, restSec: roundRest),
            ],
          ),
        );
        supersetCount++;
      }
    }

    for (var i = 0; i < items.length; i++) {
      if (!used[i]) {
        blocks.add(GeneratedBlock(blockType: 'straight', items: [items[i]]));
      }
    }

    var setsTrimmed = 0;
    var cur = GeneratedSession(dayLabel: session.dayLabel, blocks: blocks);

    // Step 1: trim rest down to 45s floor
    var guard = 0;
    while (estimateSessionMinutes(cur, catalog) > targetMinutes && guard < 20) {
      guard++;
      var changed = false;
      final nextBlocks = <GeneratedBlock>[];
      for (final b in cur.blocks) {
        final nextItems = b.items.map((it) {
          if (it.restSec > 45) {
            changed = true;
            return _copySpec(it, restSec: math.max(45, it.restSec - 15));
          }
          return it;
        }).toList();
        nextBlocks.add(GeneratedBlock(
          blockType: b.blockType,
          title: b.title,
          timeCapSec: b.timeCapSec,
          roundsTarget: b.roundsTarget,
          items: nextItems,
        ));
      }
      cur = GeneratedSession(dayLabel: session.dayLabel, blocks: nextBlocks);
      if (!changed) break;
    }

    // Step 2: trim sets from trailing blocks down to floor 2
    guard = 0;
    while (estimateSessionMinutes(cur, catalog) > targetMinutes && guard < 20) {
      guard++;
      var changed = false;
      final nextBlocks = List<GeneratedBlock>.from(cur.blocks);
      for (var i = nextBlocks.length - 1; i >= 0; i--) {
        final b = nextBlocks[i];
        if (b.items.every((it) => it.setCount > 2)) {
          nextBlocks[i] = GeneratedBlock(
            blockType: b.blockType,
            title: b.title,
            items: b.items
                .map((it) => _copySpec(it, setCount: it.setCount - 1))
                .toList(),
          );
          setsTrimmed += b.items.length;
          changed = true;
          break;
        }
      }
      cur = GeneratedSession(dayLabel: session.dayLabel, blocks: nextBlocks);
      if (!changed) break;
    }

    // Step 3: drop trailing blocks while keeping at least 2 blocks
    while (estimateSessionMinutes(cur, catalog) > targetMinutes &&
        cur.blocks.length > 2) {
      final nextBlocks = List<GeneratedBlock>.from(cur.blocks)..removeLast();
      cur = GeneratedSession(dayLabel: session.dayLabel, blocks: nextBlocks);
    }

    final est = estimateSessionMinutes(cur, catalog);
    final saved = math.max(0, originalMinutes - est);
    final notes = <String>[
      if (supersetCount > 0)
        'Paired $supersetCount antagonist superset${supersetCount == 1 ? '' : 's'} (saved ~${saved}m)',
      if (setsTrimmed > 0) 'Trimmed $setsTrimmed set${setsTrimmed == 1 ? '' : 's'} to fit ${targetMinutes}m',
    ];

    return TimeCrunchResult(
      session: GeneratedSession(
        dayLabel: cur.dayLabel,
        blocks: cur.blocks,
        estimatedMinutes: est,
      ),
      estimatedMinutes: est,
      originalMinutes: originalMinutes,
      supersetCount: supersetCount,
      setsTrimmed: setsTrimmed,
      notes: notes,
    );
  }

  static TimeCrunchResult generateStandalone({
    required String focus,
    required int targetMinutes,
    required EngineDefs defs,
    Set<String>? availableEquipment,
    Set<String> avoidJoints = const {},
    int skillLevel = 2,
    int seed = 1337,
  }) {
    final rng = SeededRng(seed);
    final equip = {...?availableEquipment, 'bodyweight'};
    final pool = defs.exercises.where((ex) {
      if (!ex.selectable) return false;
      if (ex.skill > skillLevel) return false;
      if (ex.jointLoad.any(avoidJoints.contains)) return false;
      if (availableEquipment != null &&
          !ex.equipment.every(equip.contains)) {
        return false;
      }
      return ex.scoring == 'load' || ex.scoring == 'both';
    }).toList();

    ExerciseDef? pickPattern(String pattern, Set<String> usedIds) {
      final cands = pool
          .where((e) => e.pattern == pattern && !usedIds.contains(e.id))
          .toList();
      if (cands.isEmpty) {
        final fallback = pool.where((e) => !usedIds.contains(e.id)).toList();
        return rng.pick(fallback);
      }
      return rng.pick(cands);
    }

    final pairs = switch (focus) {
      'upper' => const [
          ('push_h', 'pull_h'),
          ('push_v', 'pull_v'),
          ('isolation', 'core'),
        ],
      'lower' => const [
          ('squat', 'core'),
          ('hinge', 'isolation'),
          ('lunge', 'core'),
        ],
      _ => const [
          ('squat', 'pull_v'),
          ('push_h', 'pull_h'),
          ('hinge', 'core'),
        ],
    };

    final pairCount = targetMinutes <= 20 ? 2 : 3;
    final usedIds = <String>{};
    final blocks = <GeneratedBlock>[];

    for (var i = 0; i < pairCount && i < pairs.length; i++) {
      final (patA, patB) = pairs[i];
      final a = pickPattern(patA, usedIds);
      if (a != null) usedIds.add(a.id);
      final b = pickPattern(patB, usedIds);
      if (b != null) usedIds.add(b.id);
      if (a == null || b == null) continue;

      final letter = String.fromCharCode(65 + blocks.length);
      final rest = _supersetRestSec(a, b);
      blocks.add(
        GeneratedBlock(
          blockType: 'superset',
          title: 'Superset $letter · ${a.name} / ${b.name}',
          items: [
            GeneratedSetSpec(
              exerciseId: a.id,
              exerciseName: a.name,
              trackingType: a.trackingType,
              setCount: 3,
              reps: 10,
              restSec: 15,
              rir: 2,
            ),
            GeneratedSetSpec(
              exerciseId: b.id,
              exerciseName: b.name,
              trackingType: b.trackingType,
              setCount: 3,
              reps: 10,
              restSec: rest,
              rir: 2,
            ),
          ],
        ),
      );
    }

    final exMap = {for (final e in defs.exercises) e.id: e};
    final raw = GeneratedSession(
      dayLabel: 'Time Crunch (${targetMinutes}m · ${focus.replaceAll('_', ' ')})',
      blocks: blocks,
    );
    return compressSession(raw, exMap, targetMinutes: targetMinutes);
  }
}
