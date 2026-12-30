import 'dart:math' as math;

import '../data/assets/exercise_def.dart';
import 'plate_inventory.dart';

enum ProgressionDirection { similar, easier, harder }

class PlateCount {
  final double plate;
  final int count;

  const PlateCount(this.plate, this.count);
}

class PlateLoadResult {
  final bool achievable;
  final List<PlateCount> perSide;
  final String formatted;
  final String reason;

  const PlateLoadResult({
    required this.achievable,
    required this.perSide,
    required this.formatted,
    this.reason = '',
  });
}

class ConditioningState {
  final String mode;
  final bool completed;
  final String displayClock;
  final String totalClock;
  final int? currentRound;
  final int? totalRounds;
  final String currentMovement;
  final String nextMovement;
  final String phase;
  final int? phaseRemaining;
  final int completedWorkSteps;

  const ConditioningState({
    required this.mode,
    required this.completed,
    required this.displayClock,
    required this.totalClock,
    this.currentRound,
    this.totalRounds,
    required this.currentMovement,
    required this.nextMovement,
    this.phase = 'work',
    this.phaseRemaining,
    this.completedWorkSteps = 0,
  });
}

class WorkoutLogic {
  static const Set<String> condBlockTypes = {
    'emom',
    'amrap',
    'for_time',
    'circuit',
    'tabata',
  };

  static bool isGroupedBlockType(String type) =>
      type == 'superset' || condBlockTypes.contains(type);

  static String blockLabel(String type) => switch (type) {
        'straight' => 'Straight Set',
        'superset' => 'Superset',
        'circuit' => 'Circuit',
        'emom' => 'EMOM',
        'amrap' => 'AMRAP',
        'for_time' => 'For Time',
        'tabata' => 'Tabata',
        _ => type.isEmpty ? type : '${type[0].toUpperCase()}${type.substring(1)}',
      };

  static double kgToDisplay(double? kg, String unit) {
    if (kg == null || kg <= 0.0) return 0.0;
    final raw = unit == 'kg' ? kg : kg / 0.45359237;
    return (raw * 10.0).round() / 10.0;
  }

  static double? displayToKg(double? display, String unit) {
    if (display == null || display < 0.0) return null;
    return unit == 'kg' ? display : display * 0.45359237;
  }

  static String formatNum(double? value) {
    if (value == null) return '';
    final rounded = (value * 10.0).round() / 10.0;
    return rounded % 1.0 == 0.0 ? rounded.toInt().toString() : rounded.toString();
  }

  static bool isDumbbellExercise(ExerciseDef? ex) =>
      ex != null &&
      (ex.loadType == 'dumbbell' || ex.equipment.contains('dumbbell'));

  static bool isKettlebellExercise(ExerciseDef? ex) =>
      ex != null &&
      (ex.loadType == 'kettlebell' || ex.equipment.contains('kettlebell'));

  static bool isSingleImplementName(ExerciseDef? ex) {
    if (ex == null) return false;
    final name = ex.name.toLowerCase();
    if (name.contains('goblet') ||
        name.contains('single-arm') ||
        name.contains('single arm') ||
        name.contains('one-arm') ||
        name.contains('one arm') ||
        name.contains('suitcase')) {
      return true;
    }
    if (name.contains('unilateral') && ex.unilateral) return true;
    return false;
  }

  static bool defaultCountBoth(ExerciseDef? ex) =>
      (isDumbbellExercise(ex) || isKettlebellExercise(ex)) &&
      !isSingleImplementName(ex);

  static double volumeLoadMultiplier(
    ExerciseDef? ex, {
    bool? countBothOverride,
  }) =>
      (countBothOverride ?? defaultCountBoth(ex)) ? 2.0 : 1.0;

  static String weightHeaderLabel(
    ExerciseDef? ex,
    String unit, {
    bool? countBothOverride,
  }) {
    if (isDumbbellExercise(ex)) return '$unit per db';
    if (isKettlebellExercise(ex)) return '$unit per kb';
    return unit;
  }

  static double weightStepFor(
    ExerciseDef? ex,
    String unit, {
    double? customStep,
    double? defaultPlateIncrement,
  }) {
    if (customStep != null && customStep > 0) return customStep;
    final isDbOrIso = ex != null &&
        (isDumbbellExercise(ex) || isKettlebellExercise(ex) || !ex.isCompound);
    if (unit == 'kg') {
      return isDbOrIso ? 1.0 : (defaultPlateIncrement ?? 2.5);
    }
    return isDbOrIso ? 2.5 : (defaultPlateIncrement ?? 5.0);
  }

  /// Unified RIR-aware Epley 1RM, capped at 12 effective reps so high-rep or
  /// high-RIR sets never inflate PR estimates.
  /// When [rir] is null, treats RIR as 0.0 (preserves exact behavior for direct
  /// all-out rep-max inputs).
  static double estimate1RmKg(double weightKg, int reps, {double? rir}) {
    if (weightKg <= 0.0 || reps <= 0) return 0.0;
    final safeRir = (rir ?? 0.0).clamp(0.0, 5.0);
    final effectiveReps = math.min(12.0, reps + safeRir);
    if (effectiveReps <= 1.0) return weightKg;
    return weightKg * (1.0 + effectiveReps / 30.0);
  }

  /// Computes adjusted rest seconds when a working set is logged harder than
  /// [targetRir] (logged [actualRir] < [targetRir]).
  /// Adds +30s per RIR point below target on compounds (+15s on isolations),
  /// rounded to 15s increments and capped at +90s (max 600s total).
  static ({int restSec, int deltaSec}) adaptiveRestSeconds({
    required int baseRestSec,
    required double? actualRir,
    required double targetRir,
    required bool isCompound,
    required bool enabled,
    String setType = 'working',
  }) {
    if (!enabled || baseRestSec <= 0 || actualRir == null || setType == 'warmup') {
      return (restSec: baseRestSec, deltaSec: 0);
    }
    final overshoot = targetRir - actualRir;
    if (overshoot < 0.5) return (restSec: baseRestSec, deltaSec: 0);
    final perPoint = isCompound ? 30.0 : 15.0;
    final rawDelta = ((overshoot * perPoint) / 15.0).round() * 15;
    final delta = rawDelta.clamp(15, 90);
    final adjusted = math.min(600, baseRestSec + delta);
    return (restSec: adjusted, deltaSec: adjusted - baseRestSec);
  }

  static double? barWeightForEquipment(List<String> equipment, String unit) {
    final eq = equipment.map((e) => e.toLowerCase()).toSet();
    if (eq.contains('barbell') || eq.contains('trap_bar')) {
      return unit == 'kg' ? 20.0 : 45.0;
    }
    if (eq.contains('ez_bar')) {
      return unit == 'kg' ? 10.0 : 25.0;
    }
    if (eq.contains('leg_press') ||
        eq.contains('hack_squat') ||
        eq.contains('belt_squat') ||
        eq.contains('t_bar_row')) {
      return 0.0;
    }
    return null;
  }

  static PlateLoadResult computePlateLoad(
    double targetWeight,
    double barWeight,
    List<double> plates,
  ) {
    if (targetWeight < barWeight) {
      return PlateLoadResult(
        achievable: false,
        perSide: const [],
        formatted: '',
        reason: 'Below bar weight (${formatNum(barWeight)})',
      );
    }
    var perSideRem = (targetWeight - barWeight) / 2.0;
    if (perSideRem < 0.01) {
      return const PlateLoadResult(
        achievable: true,
        perSide: [],
        formatted: 'Bar only',
      );
    }
    final sorted = plates.where((p) => p > 0).toList()
      ..sort((a, b) => b.compareTo(a));
    final picked = <PlateCount>[];
    for (final p in sorted) {
      final cnt = ((perSideRem + 1e-6) / p).floor();
      if (cnt > 0) {
        picked.add(PlateCount(p, cnt));
        perSideRem -= cnt * p;
      }
    }
    if (perSideRem > 0.25) {
      return PlateLoadResult(
        achievable: false,
        perSide: picked,
        formatted: '',
        reason: 'Cannot make exact load with available plates',
      );
    }
    final fmt = picked.map((p) => '${formatNum(p.plate)}×${p.count}').join(' + ');
    return PlateLoadResult(achievable: true, perSide: picked, formatted: fmt);
  }

  static String? formatInlinePlates(
    double targetWeight,
    String unit, {
    List<String>? equipment,
    GymPlateInventory? inventory,
  }) {
    final double bar;
    if (inventory != null && equipment != null) {
      final matched = barWeightForEquipment(equipment, unit);
      if (matched == null) return null;
      bar = inventory.barWeightFor(equipment, unit);
    } else if (equipment != null) {
      final matched = barWeightForEquipment(equipment, unit);
      if (matched == null) return null;
      bar = matched;
    } else if (inventory != null) {
      bar = unit == 'kg' ? inventory.barWeightKg : inventory.barWeightLb;
    } else {
      bar = unit == 'kg' ? 20.0 : 45.0;
    }
    if (inventory != null && !inventory.isUnlimited) {
      final solved = PlateInventoryEngine.solveLoad(
        targetWeight: targetWeight,
        barWeight: bar,
        inventory: inventory,
        unit: unit,
      );
      return solved.formatted;
    }
    if (targetWeight < bar) return null;
    final plates = unit == 'kg'
        ? const [25.0, 20.0, 15.0, 10.0, 5.0, 2.5, 1.25]
        : const [45.0, 35.0, 25.0, 10.0, 5.0, 2.5];
    final res = computePlateLoad(targetWeight, bar, plates);
    if (!res.achievable) return null;
    if (bar == 0.0) {
      if (res.perSide.isEmpty) return null;
      final sideText = res.perSide
          .map((p) => p.count == 1
              ? formatNum(p.plate)
              : List.filled(p.count, formatNum(p.plate)).join(' + '))
          .join(' + ');
      return '$sideText per side';
    }
    if (res.perSide.isEmpty) return 'Bar only (${formatNum(bar)} $unit)';
    final sideText = res.perSide
        .map((p) => p.count == 1
            ? formatNum(p.plate)
            : List.filled(p.count, formatNum(p.plate)).join(' + '))
        .join(' + ');
    return '$sideText per side on a ${formatNum(bar)} $unit bar';
  }

  static List<ExerciseDef> rankSubstitutes({
    required ExerciseDef target,
    required Iterable<ExerciseDef> catalog,
    Set<String> availableEquipment = const {},
    Set<String> excludedEquipment = const {},
    Set<String> avoidJoints = const {},
    Set<String> discourageExerciseIds = const {},
    int limit = 8,
  }) {
    final targetMuscles = target.primaryMuscles.toSet();
    final safe = catalog
        .where((c) =>
            c.id != target.id &&
            c.selectable &&
            c.jointLoad.every((j) => !avoidJoints.contains(j)) &&
            c.equipment.every((e) => !excludedEquipment.contains(e)))
        .toList();

    final equipFiltered = availableEquipment.isNotEmpty
        ? (() {
            final match = safe
                .where((c) =>
                    c.equipment.every((e) => e == 'bodyweight' || availableEquipment.contains(e)))
                .toList();
            return match.isNotEmpty ? match : safe;
          })()
        : safe;

    final scored = <MapEntry<ExerciseDef, int>>[];
    for (final cand in equipFiltered) {
      final sameFamilyAndPattern = target.exerciseFamily != null &&
          cand.exerciseFamily == target.exerciseFamily &&
          cand.pattern == target.pattern;
      final samePattern = cand.pattern == target.pattern;
      final overlap = cand.primaryMuscles.where(targetMuscles.contains).length;
      final int baseScore;
      if (sameFamilyAndPattern) {
        baseScore = 100 + overlap;
      } else if (samePattern && overlap > 0) {
        baseScore = 50 + overlap;
      } else if (overlap > 0) {
        baseScore = 10 + overlap;
      } else {
        continue;
      }
      final penalty = discourageExerciseIds.contains(cand.id) ? 20 : 0;
      scored.add(MapEntry(cand, baseScore - penalty));
    }
    scored.sort((a, b) {
      final cmp = b.value.compareTo(a.value);
      return cmp != 0 ? cmp : a.key.name.compareTo(b.key.name);
    });
    return scored.take(limit).map((e) => e.key).toList();
  }

  static double _difficultyScore(ExerciseDef ex) {
    var score = ex.skill * 2.0 + ex.fatigueCost * 0.8;
    if (ex.unilateral) score += 1.0;
    final nl = ex.name.toLowerCase();
    final eq = ex.equipment.map((e) => e.toLowerCase()).toSet();
    if (eq.any((e) => e.contains('machine') || e == 'cable' || e == 'bands') ||
        nl.contains('assisted') ||
        nl.contains('machine') ||
        nl.contains('cable') ||
        nl.contains('kneeling') ||
        nl.contains('incline push')) {
      score -= 1.2;
    }
    if (eq.contains('barbell') ||
        eq.contains('rings') ||
        nl.contains('weighted') ||
        nl.contains('deficit') ||
        nl.contains('pistol') ||
        nl.contains('dragon') ||
        ex.pattern == 'explosive') {
      score += 1.2;
    }
    return score;
  }

  /// Ranks same-family / same-pattern exercises along a progression chain
  /// (`similar`, `easier`, `harder`) while respecting `avoidJoints` and
  /// `availableEquipment` (`#237`).
  static List<ExerciseDef> rankProgressionChain({
    required ExerciseDef target,
    required Iterable<ExerciseDef> catalog,
    required ProgressionDirection direction,
    Set<String> availableEquipment = const {},
    Set<String> excludedEquipment = const {},
    Set<String> avoidJoints = const {},
    int limit = 6,
  }) {
    if (direction == ProgressionDirection.similar) {
      return rankSubstitutes(
        target: target,
        catalog: catalog,
        availableEquipment: availableEquipment,
        excludedEquipment: excludedEquipment,
        avoidJoints: avoidJoints,
        limit: limit,
      );
    }

    final targetMuscles = target.primaryMuscles.toSet();
    final targetScore = _difficultyScore(target);

    final safe = catalog.where((c) {
      if (c.id == target.id) return false;
      if (c.jointLoad.any(avoidJoints.contains)) return false;
      if (c.equipment.any(excludedEquipment.contains)) return false;
      if (!c.primaryMuscles.any(targetMuscles.contains)) return false;
      return true;
    }).toList();

    final equipFiltered = availableEquipment.isNotEmpty
        ? (() {
            final match = safe
                .where((c) => c.equipment.every(
                    (e) => e == 'bodyweight' || availableEquipment.contains(e)))
                .toList();
            return match.isNotEmpty ? match : safe;
          })()
        : safe;

    final ranked = <({ExerciseDef ex, int tier, double dist})>[];
    for (final cand in equipFiltered) {
      final candScore = _difficultyScore(cand);
      final delta = candScore - targetScore;
      final qualifies = direction == ProgressionDirection.easier
          ? delta < -0.3
          : delta > 0.3;
      if (!qualifies) continue;
      final sameFamily = target.exerciseFamily != null &&
          cand.exerciseFamily == target.exerciseFamily;
      final samePattern = cand.pattern == target.pattern;
      final tier = sameFamily ? 3 : (samePattern ? 2 : 1);
      ranked.add((ex: cand, tier: tier, dist: delta.abs()));
    }

    ranked.sort((a, b) {
      final tCmp = b.tier.compareTo(a.tier);
      if (tCmp != 0) return tCmp;
      final dCmp = a.dist.compareTo(b.dist);
      if (dCmp != 0) return dCmp;
      return a.ex.name.compareTo(b.ex.name);
    });
    return ranked.take(limit).map((e) => e.ex).toList();
  }

  static Map<String, int> balanceGroupSetCounts(Map<String, int> countsByExercise) {
    if (countsByExercise.length < 2) return const {};
    final maxCount = countsByExercise.values.reduce(math.max);
    final result = <String, int>{};
    countsByExercise.forEach((k, v) {
      final missing = maxCount - v;
      if (missing > 0) result[k] = missing;
    });
    return result;
  }

  static String formatClock(int totalSeconds) {
    final sec = math.max(0, totalSeconds);
    final m = (sec ~/ 60).toString().padLeft(2, '0');
    final s = (sec % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  static ConditioningState computeConditioningState({
    required String mode,
    required int elapsedSec,
    int? roundsTarget,
    int? timeCapSec,
    required List<String> movements,
    required List<String> roundLabels,
    int? intervalWorkSec,
    int intervalRestSec = 0,
  }) {
    final mvs = movements.isNotEmpty ? movements : const ['Work'];
    final elapsed = math.max(0, elapsedSec);

    if (mode == 'emom') {
      const intervalSec = 60;
      final totalRounds = math.max(
        1,
        roundsTarget ?? (roundLabels.isNotEmpty ? roundLabels.length : 10),
      );
      final totalSec = totalRounds * intervalSec;
      final clamped = math.min(elapsed, totalSec);
      final completed = elapsed >= totalSec;
      final roundIdx = math.min(totalRounds - 1, clamped ~/ intervalSec);
      final roundRem = completed ? 0 : intervalSec - (clamped % intervalSec);
      final totalRem = math.max(0, totalSec - clamped);
      final curMv = roundLabels.isNotEmpty
          ? roundLabels[roundIdx % roundLabels.length]
          : mvs[roundIdx % mvs.length];
      final nextMv = completed
          ? 'Finished'
          : roundLabels.isNotEmpty
              ? (roundIdx + 1 < totalRounds
                  ? roundLabels[(roundIdx + 1) % roundLabels.length]
                  : 'Final Round')
              : (roundIdx + 1 < totalRounds
                  ? mvs[(roundIdx + 1) % mvs.length]
                  : 'Final Round');
      return ConditioningState(
        mode: mode,
        completed: completed,
        displayClock: formatClock(roundRem),
        totalClock: formatClock(totalRem),
        currentRound: roundIdx + 1,
        totalRounds: totalRounds,
        currentMovement: curMv,
        nextMovement: nextMv,
        phase: completed ? 'done' : 'work',
        phaseRemaining: roundRem,
        completedWorkSteps: completed ? totalRounds : roundIdx,
      );
    }

    if (mode == 'amrap') {
      final cap = math.max(60, timeCapSec ?? 600);
      final remaining = math.max(0, cap - elapsed);
      final completed = elapsed >= cap;
      return ConditioningState(
        mode: mode,
        completed: completed,
        displayClock: formatClock(remaining),
        totalClock: formatClock(cap),
        currentMovement: mvs.join(' → '),
        nextMovement: completed ? 'Time Cap Reached' : 'Repeat until cap',
        phase: completed ? 'done' : 'work',
        phaseRemaining: remaining,
      );
    }

    if (mode == 'tabata') {
      const cycleSec = 30;
      final totalRounds = math.max(1, roundsTarget ?? 8);
      final totalSec = totalRounds * cycleSec;
      final clamped = math.min(elapsed, totalSec);
      final completed = elapsed >= totalSec;
      final roundIdx = math.min(totalRounds - 1, clamped ~/ cycleSec);
      final inCycle = clamped % cycleSec;
      final isWork = !completed && inCycle < 20;
      final rem = completed ? 0 : (isWork ? 20 - inCycle : 30 - inCycle);
      return ConditioningState(
        mode: mode,
        completed: completed,
        displayClock: formatClock(rem),
        totalClock: formatClock(math.max(0, totalSec - clamped)),
        currentRound: roundIdx + 1,
        totalRounds: totalRounds,
        currentMovement: isWork ? mvs[roundIdx % mvs.length] : 'Rest',
        nextMovement: completed
            ? 'Finished'
            : (isWork ? 'Rest (10s)' : mvs[(roundIdx + 1) % mvs.length]),
        phase: completed ? 'done' : (isWork ? 'work' : 'rest'),
        phaseRemaining: rem,
        completedWorkSteps: completed ? totalRounds : (isWork ? roundIdx : roundIdx + 1),
      );
    }

    if (mode == 'circuit' && intervalWorkSec != null && intervalWorkSec > 0) {
      final workSec = intervalWorkSec;
      final restSec = math.max(0, intervalRestSec);
      final stepSec = workSec + restSec;
      final stations = mvs.length;
      final totalRounds = math.max(1, roundsTarget ?? 3);
      final totalSteps = stations * totalRounds;
      final totalSec = totalSteps * stepSec;
      final clamped = math.min(elapsed, totalSec);
      final completed = elapsed >= totalSec;
      final stepIdx = math.min(totalSteps - 1, clamped ~/ stepSec);
      final inStep = clamped % stepSec;
      final isWork = !completed && inStep < workSec;
      final rem = completed ? 0 : (isWork ? workSec - inStep : stepSec - inStep);
      final curRound = (stepIdx ~/ stations) + 1;
      final curStation = stepIdx % stations;
      final nextStation = (stepIdx + 1) % stations;
      return ConditioningState(
        mode: mode,
        completed: completed,
        displayClock: formatClock(rem),
        totalClock: formatClock(math.max(0, totalSec - clamped)),
        currentRound: curRound,
        totalRounds: totalRounds,
        currentMovement: isWork ? mvs[curStation] : 'Rest',
        nextMovement: completed
            ? 'Finished'
            : (isWork && restSec > 0
                ? 'Rest (${restSec}s) → ${mvs[nextStation]}'
                : (stepIdx + 1 < totalSteps ? mvs[nextStation] : 'Final Station')),
        phase: completed ? 'done' : (isWork ? 'work' : 'rest'),
        phaseRemaining: rem,
        completedWorkSteps: completed ? totalSteps : (isWork ? stepIdx : stepIdx + 1),
      );
    }

    final cap = timeCapSec ?? 0;
    final done = cap > 0 && elapsed >= cap;
    return ConditioningState(
      mode: mode,
      completed: done,
      displayClock: formatClock(elapsed),
      totalClock: cap > 0 ? formatClock(cap) : 'Stopwatch',
      currentMovement: mvs.join(' · '),
      nextMovement: cap > 0 ? 'Cap ${formatClock(cap)}' : 'Log time when done',
      phase: done ? 'done' : 'work',
      phaseRemaining: cap > 0 ? math.max(0, cap - elapsed) : null,
    );
  }

  /// Block types whose exercises rotate round-by-round rather than finishing
  /// all sets of exercise 1 before starting exercise 2.
  static const Set<String> rotatingBlockTypes = {
    'superset',
    'circuit',
    'tabata',
    'emom',
  };

  /// Orders a block's sets into execution order: for rotating blocks
  /// (`superset`, `circuit`, `tabata`, `emom`), interleaves primary sets
  /// round-by-round while keeping warmups first and child sets right after
  /// their parent.
  static List<T> orderBlockSetsForExecution<T>({
    required String blockType,
    required List<T> blockSets,
    required String Function(T) idOf,
    required String Function(T) exerciseIdOf,
    required String Function(T) setTypeOf,
    required String? Function(T) parentSetIdOf,
  }) {
    if (blockSets.length <= 1 || !rotatingBlockTypes.contains(blockType)) {
      return blockSets;
    }

    final warmups = <T>[];
    final childrenByParent = <String, List<T>>{};
    final byExercise = <String, List<T>>{};
    final exerciseOrder = <String>[];

    for (final st in blockSets) {
      final parentId = parentSetIdOf(st);
      if (parentId != null) {
        childrenByParent.putIfAbsent(parentId, () => []).add(st);
      } else if (setTypeOf(st) == 'warmup') {
        warmups.add(st);
      } else {
        final exId = exerciseIdOf(st);
        if (!byExercise.containsKey(exId)) {
          exerciseOrder.add(exId);
          byExercise[exId] = [];
        }
        byExercise[exId]!.add(st);
      }
    }

    if (exerciseOrder.length <= 1) return blockSets;

    final maxRounds = byExercise.values
        .fold<int>(0, (acc, list) => list.length > acc ? list.length : acc);
    final ordered = <T>[...warmups];
    final emittedIds = <String>{for (final w in warmups) idOf(w)};

    for (var r = 0; r < maxRounds; r++) {
      for (final exId in exerciseOrder) {
        final list = byExercise[exId]!;
        if (r >= list.length) continue;
        final st = list[r];
        final stId = idOf(st);
        ordered.add(st);
        emittedIds.add(stId);
        final children = childrenByParent[stId];
        if (children != null) {
          for (final ch in children) {
            ordered.add(ch);
            emittedIds.add(idOf(ch));
          }
        }
      }
    }

    for (final st in blockSets) {
      if (!emittedIds.contains(idOf(st))) {
        ordered.add(st);
      }
    }
    return ordered;
  }

  /// Orders all sets across a session's blocks into execution order.
  static List<T> orderSessionSetsForExecution<B, T>({
    required List<B> blocks,
    required List<T> sets,
    required String Function(B) blockIdOf,
    required String Function(B) blockTypeOf,
    required String Function(T) setBlockIdOf,
    required String Function(T) setIdOf,
    required String Function(T) exerciseIdOf,
    required String Function(T) setTypeOf,
    required String? Function(T) parentSetIdOf,
  }) {
    if (sets.length <= 1 || blocks.isEmpty) return sets;
    final setsByBlock = <String, List<T>>{};
    for (final st in sets) {
      setsByBlock.putIfAbsent(setBlockIdOf(st), () => []).add(st);
    }
    final result = <T>[];
    final seenBlockIds = <String>{};
    for (final blk in blocks) {
      final bId = blockIdOf(blk);
      seenBlockIds.add(bId);
      final blkSets = setsByBlock[bId];
      if (blkSets == null || blkSets.isEmpty) continue;
      result.addAll(
        orderBlockSetsForExecution<T>(
          blockType: blockTypeOf(blk),
          blockSets: blkSets,
          idOf: setIdOf,
          exerciseIdOf: exerciseIdOf,
          setTypeOf: setTypeOf,
          parentSetIdOf: parentSetIdOf,
        ),
      );
    }
    for (final st in sets) {
      if (!seenBlockIds.contains(setBlockIdOf(st))) {
        result.add(st);
      }
    }
    return result;
  }

  static String youtubeFormSearchUrl(String exerciseName) {
    final encoded = Uri.encodeQueryComponent('$exerciseName exercise form'.trim());
    return 'https://www.youtube.com/results?search_query=$encoded';
  }

  static String setTypeBadge(String setType, int? dropIndex, int workingIndex) =>
      switch (setType) {
        'myorep' => 'M${dropIndex ?? ''}',
        'drop' => 'D${dropIndex ?? ''}',
        'rest_pause' => 'RP${dropIndex ?? ''}',
        'cluster' => 'C${dropIndex ?? ''}',
        'warmup' => 'W',
        'backoff' => 'B',
        'failure' => 'F',
        'amrap' => '$workingIndex+',
        _ => 'S$workingIndex',
      };

  static double effectiveSetWeight(
    String setType,
    double? rir, {
    bool hasParent = false,
  }) {
    if (setType == 'warmup') return 0.0;
    if (hasParent &&
        const {'drop', 'myorep', 'rest_pause', 'cluster'}.contains(setType)) {
      return 0.5;
    }
    if (setType == 'backoff') return 0.5;
    if (rir != null && rir >= 4.0) return 0.5;
    return 1.0;
  }
}
