import 'dart:async' show unawaited;

import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../data/assets/exercise_def.dart';
import '../data/db/app_database.dart';
import '../data/repositories/data_repository.dart';
import '../engine/autoregulation_engine.dart';
import '../engine/busy_gym_rerouter.dart';
import '../engine/conditioning_pacer.dart';
import '../engine/load_translation_engine.dart';
import '../engine/plate_inventory.dart';
import '../engine/progression_engine.dart';
import '../engine/readiness_engine.dart';
import '../engine/workout_logic.dart';
import '../engine/workout_replay.dart';
import 'app_providers.dart';
import 'auto_backup_provider.dart';
import 'busy_gym_provider.dart';
import 'progression_provider.dart';
import 'session_providers.dart';
import 'settings_provider.dart';
import 'sync_provider.dart';
import 'wod_timer_provider.dart';

class FinishSummary {
  final int completedSets;
  final double effectiveSets;
  final int prCount;
  final WorkoutReplayData? replay;
  final int progressedExercisesCount;
  final ReactiveDeloadAssessment? deloadAssessment;

  const FinishSummary({
    required this.completedSets,
    required this.effectiveSets,
    required this.prCount,
    this.replay,
    this.progressedExercisesCount = 0,
    this.deloadAssessment,
  });
}

class LoggerController {
  LoggerController(this._ref, this.sessionId);

  final Ref _ref;
  final String sessionId;
  static const _uuid = Uuid();

  DataRepository get _repo => _ref.read(dataRepositoryProvider);
  AppPreferencesState get _prefs => _ref.read(appPreferencesProvider);

  String _newId(String prefix) => '${prefix}_${_uuid.v4().substring(0, 8)}';

  Future<void> renameSession(String newTitle) async {
    final trimmed = newTitle.trim();
    if (trimmed.isEmpty) return;
    final existing = await _repo.getSessionById(sessionId);
    if (existing == null) return;
    await _repo.upsertSession(existing.toCompanion(false).copyWith(title: Value(trimmed)));
  }

  Future<void> addExercise(
    ExerciseDef ex, {
    int defaultSets = 3,
    String? targetBlockId,
  }) async {
    final existingBlocks = await _repo.watchBlocks(sessionId).first;
    final existingSets = await _repo.watchSets(sessionId).first;
    var nextSetOrd = existingSets.isEmpty
        ? 0
        : existingSets.map((s) => s.orderIndex).reduce((a, b) => a > b ? a : b) + 1;

    final isTime = ex.trackingType == 'time';
    final restSec = ex.restSeconds > 0 ? ex.restSeconds : _prefs.defaultRestSec;
    final blkId = targetBlockId ?? _newId('blk');

    if (targetBlockId != null) {
      final target = existingBlocks.where((b) => b.id == targetBlockId).firstOrNull;
      if (target != null && target.blockType == 'straight') {
        await _repo.upsertBlocks([
          target.toCompanion(false).copyWith(blockType: const Value('superset')),
        ]);
      }
    } else {
      final nextBlockOrd = existingBlocks.isEmpty
          ? 0
          : existingBlocks.map((b) => b.orderIndex).reduce((a, b) => a > b ? a : b) + 1;
      await _repo.upsertBlocks([
        WorkoutBlocksCompanion.insert(
          id: blkId,
          sessionId: sessionId,
          orderIndex: nextBlockOrd,
          blockType: const Value('straight'),
          title: Value(ex.name),
        ),
      ]);
    }

    final sets = List.generate(defaultSets, (_) {
      return LoggedSetsCompanion.insert(
        id: _newId('set'),
        sessionId: sessionId,
        blockId: blkId,
        exerciseId: ex.id,
        orderIndex: nextSetOrd++,
        setType: const Value('working'),
        reps: Value(isTime ? null : (ex.repLow ?? 10)),
        durationSec: Value(isTime ? 45 : null),
        rir: Value(_prefs.defaultRir),
        restSec: Value(restSec),
      );
    });
    await _repo.upsertSets(sets);
  }

  Future<void> groupSelectedBlocks(List<String> blockIds, String blockType) async {
    if (blockIds.length < 2) return;
    final allBlocks = await _repo.watchBlocks(sessionId).first;
    final ordered = allBlocks.where((b) => blockIds.contains(b.id)).toList()
      ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
    if (ordered.length < 2) return;

    final target = ordered.first;
    final absorbedIds = ordered.skip(1).map((b) => b.id).toSet();
    final allSets = await _repo.watchSets(sessionId).first;
    final mergedSets = allSets
        .where((s) => s.blockId == target.id || absorbedIds.contains(s.blockId))
        .toList();

    final needsRounds = const {'circuit', 'tabata', 'emom'}.contains(blockType);
    await _repo.upsertBlocks([
      target.toCompanion(false).copyWith(
            blockType: Value(blockType),
            roundsTarget: Value(needsRounds ? (target.roundsTarget ?? 3) : target.roundsTarget),
          ),
    ]);

    final updatedSets = [
      for (var i = 0; i < mergedSets.length; i++)
        mergedSets[i].toCompanion(false).copyWith(
              blockId: Value(target.id),
              orderIndex: Value(i),
            ),
    ];
    if (updatedSets.isNotEmpty) await _repo.upsertSets(updatedSets);
    for (final id in absorbedIds) {
      await _repo.deleteBlock(id);
    }
  }

  Future<void> updateGroupSettings(
    String blockId, {
    String? title,
    required String blockType,
    int? roundsTarget,
    int? timeCapSec,
    int? restBetweenRoundsSec,
  }) async {
    final allBlocks = await _repo.watchBlocks(sessionId).first;
    final blk = allBlocks.where((b) => b.id == blockId).firstOrNull;
    if (blk == null) return;
    final isCond = WorkoutLogic.condBlockTypes.contains(blockType);
    await _repo.upsertBlocks([
      blk.toCompanion(false).copyWith(
            title: Value(title),
            blockType: Value(blockType),
            roundsTarget: Value(isCond ? roundsTarget : null),
            timeCapSec: Value(isCond ? timeCapSec : null),
            restBetweenRoundsSec: Value(isCond ? restBetweenRoundsSec : null),
          ),
    ]);
  }

  Future<void> unlinkExercise(String blockId, String exerciseId) async {
    final allBlocks = await _repo.watchBlocks(sessionId).first;
    final allSets = await _repo.watchSets(sessionId).first;
    final blkIdx = allBlocks.indexWhere((b) => b.id == blockId);
    if (blkIdx < 0) return;

    final newBlkId = _newId('blk');
    final newBlockList = List<WorkoutBlock>.from(allBlocks);
    final movingSets = allSets
        .where((s) => s.blockId == blockId && s.exerciseId == exerciseId)
        .toList();
    if (movingSets.isEmpty) return;

    final remainingExCount = allSets
        .where((s) => s.blockId == blockId && s.exerciseId != exerciseId)
        .map((s) => s.exerciseId)
        .toSet()
        .length;

    await _repo.upsertBlocks([
      WorkoutBlocksCompanion.insert(
        id: newBlkId,
        sessionId: sessionId,
        orderIndex: blkIdx + 1,
        blockType: const Value('straight'),
      ),
      for (var i = blkIdx + 1; i < newBlockList.length; i++)
        newBlockList[i].toCompanion(false).copyWith(orderIndex: Value(i + 1)),
      if (remainingExCount <= 1)
        allBlocks[blkIdx].toCompanion(false).copyWith(blockType: const Value('straight')),
    ]);

    await _repo.upsertSets([
      for (var i = 0; i < movingSets.length; i++)
        movingSets[i].toCompanion(false).copyWith(
              blockId: Value(newBlkId),
              orderIndex: Value(i),
            ),
    ]);
  }

  Future<void> moveBlock(String blockId, int delta) async {
    final allBlocks = (await _repo.watchBlocks(sessionId).first)
      ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
    final idx = allBlocks.indexWhere((b) => b.id == blockId);
    if (idx < 0) return;
    final nextIdx = (idx + delta).clamp(0, allBlocks.length - 1);
    if (nextIdx == idx) return;
    final item = allBlocks.removeAt(idx);
    allBlocks.insert(nextIdx, item);
    await _repo.upsertBlocks([
      for (var i = 0; i < allBlocks.length; i++)
        allBlocks[i].toCompanion(false).copyWith(orderIndex: Value(i)),
    ]);
  }

  Future<void> moveExerciseInBlock(
    String blockId,
    String exerciseId,
    int delta,
  ) async {
    final allSets = (await _repo.watchSets(sessionId).first)
        .where((s) => s.blockId == blockId)
        .toList()
      ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
    final grouped = <MapEntry<String, List<LoggedSet>>>[];
    for (final st in allSets) {
      final existingIdx = grouped.indexWhere((e) => e.key == st.exerciseId);
      if (existingIdx >= 0) {
        grouped[existingIdx].value.add(st);
      } else {
        grouped.add(MapEntry(st.exerciseId, [st]));
      }
    }
    final idx = grouped.indexWhere((e) => e.key == exerciseId);
    if (idx < 0) return;
    final nextIdx = (idx + delta).clamp(0, grouped.length - 1);
    if (nextIdx == idx) return;
    final item = grouped.removeAt(idx);
    grouped.insert(nextIdx, item);

    final updated = <LoggedSetsCompanion>[];
    var ord = 0;
    for (final entry in grouped) {
      for (final st in entry.value) {
        updated.add(st.toCompanion(false).copyWith(orderIndex: Value(ord++)));
      }
    }
    if (updated.isNotEmpty) await _repo.upsertSets(updated);
  }

  Future<void> saveWodScore(
    String blockId, {
    required int durationSec,
    int? roundsCompleted,
    int? extraReps,
    List<int>? emomWorkSplitsSec,
  }) async {
    final allBlocks = await _repo.watchBlocks(sessionId).first;
    final blk = allBlocks.where((b) => b.id == blockId).firstOrNull;
    if (blk == null) return;
    final splits = emomWorkSplitsSec ??
        _ref.read(wodTimerProvider).emomWorkSplitsSec;
    final updatedNotes = blk.blockType.toLowerCase() == 'emom' && splits.isNotEmpty
        ? EmomSplitSummary.appendToNotes(blk.notes, splits)
        : (blk.notes ?? '');
    await _repo.upsertBlocks([
      blk.toCompanion(false).copyWith(
            durationSec: Value(durationSec),
            roundsCompleted: Value(roundsCompleted),
            extraReps: Value(extraReps),
            notes: updatedNotes.isNotEmpty ? Value(updatedNotes) : Value(blk.notes),
          ),
    ]);
  }

  Future<int> copyLastSession(String blockId, String exerciseId) async {
    final prior = await _repo.getPriorSetsForExercise(exerciseId, excludeSessionId: sessionId);
    if (prior.isEmpty) return 0;
    final latestDate = prior.first.sessionDate;
    final lastSets = prior.where((p) => p.sessionDate == latestDate).toList();
    final curSets = (await _repo.watchSets(sessionId).first)
        .where((s) => s.blockId == blockId && s.exerciseId == exerciseId && s.isComplete == 0 && s.setType != 'warmup')
        .toList();
    if (curSets.isEmpty) return 0;

    final updated = <LoggedSetsCompanion>[];
    for (var i = 0; i < curSets.length; i++) {
      final ref = i < lastSets.length ? lastSets[i].set : lastSets.last.set;
      updated.add(
        curSets[i].toCompanion(false).copyWith(
              weightKg: Value(ref.weightKg),
              reps: Value(ref.reps),
              durationSec: Value(ref.durationSec),
              rir: Value(ref.rir),
            ),
      );
    }
    await _repo.upsertSets(updated);
    return updated.length;
  }

  Future<void> addWarmupSets(String blockId, String exerciseId) async {
    final allSets = await _repo.watchSets(sessionId).first;
    final unit = _prefs.weightUnit;
    final bar = unit == 'kg' ? _prefs.barWeightKg : _prefs.barWeightLb;
    final working = allSets
        .where((s) => s.blockId == blockId && s.exerciseId == exerciseId && s.setType != 'warmup')
        .toList();
    final topKg = working.map((s) => s.weightKg ?? 0.0).fold<double>(0.0, (a, b) => a > b ? a : b);
    final topDisp = topKg > 0
        ? WorkoutLogic.kgToDisplay(topKg, unit)
        : (unit == 'kg' ? 60.0 : 135.0);

    final catalog = _ref.read(mergedExerciseCatalogProvider);
    final ex = catalog[exerciseId];
    final inventory = _ref.read(activePlateInventoryProvider);
    final effectiveBar =
        ex != null ? inventory.barWeightFor(ex.equipment, unit) : bar;
    final steps = PlateInventoryEngine.buildMinimalWarmupRamp(
      workingWeight: topDisp,
      barWeight: effectiveBar,
      inventory: inventory,
      unit: unit,
    );

    final minOrd = allSets.isEmpty ? 0 : allSets.map((s) => s.orderIndex).reduce((a, b) => a < b ? a : b);
    var ord = minOrd - steps.length;
    await _repo.upsertSets([
      for (final step in steps)
        LoggedSetsCompanion.insert(
          id: _newId('set'),
          sessionId: sessionId,
          blockId: blockId,
          exerciseId: exerciseId,
          orderIndex: ord++,
          setType: const Value('warmup'),
          weightKg: Value(WorkoutLogic.displayToKg(step.weight, unit)),
          reps: Value(step.reps),
          restSec: Value(step.restSec),
          notes: Value(step.deltaLabel),
        ),
    ]);
  }

  Future<void> addChildSet(LoggedSet parent, String modifierType) async {
    final allSets = await _repo.watchSets(sessionId).first;
    final existingChildren = allSets
        .where((s) => s.parentSetId == parent.id)
        .toList()
      ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
    final nextDropIdx = existingChildren.length + 1;
    final insertOrder = existingChildren.isNotEmpty
        ? existingChildren.last.orderIndex + 1
        : parent.orderIndex + 1;
    final unit = _prefs.weightUnit;
    final inc = unit == 'kg' ? _prefs.plateIncrementKg : _prefs.plateIncrementLb;

    double? weightKg = parent.weightKg;
    if (modifierType == 'drop' && parent.weightKg != null) {
      final disp = WorkoutLogic.kgToDisplay(parent.weightKg, unit);
      final dropped = ((disp * (1.0 - _prefs.dropSetPct / 100.0)) / inc).round() * inc;
      weightKg = WorkoutLogic.displayToKg(dropped < 0 ? 0 : dropped, unit);
    }

    final shifted = allSets
        .where((s) => s.orderIndex >= insertOrder)
        .map((s) => s.toCompanion(false).copyWith(orderIndex: Value(s.orderIndex + 1)))
        .toList();

    await _repo.upsertSets([
      ...shifted,
      LoggedSetsCompanion.insert(
        id: _newId('set'),
        sessionId: sessionId,
        blockId: parent.blockId,
        exerciseId: parent.exerciseId,
        orderIndex: insertOrder,
        setType: Value(modifierType),
        weightKg: Value(weightKg),
        reps: Value(parent.reps ?? 8),
        rir: Value(parent.rir),
        restSec: Value(parent.restSec ?? _prefs.defaultRestSec),
        parentSetId: Value(parent.id),
        dropIndex: Value(nextDropIdx),
      ),
    ]);
  }

  Future<void> updateSessionMeta({String? location, String? notes}) async {
    final existing = await _repo.getSessionById(sessionId);
    if (existing == null) return;
    await _repo.upsertSession(
      existing.toCompanion(false).copyWith(
            location: location != null ? Value(location) : Value(existing.location),
            notes: notes != null ? Value(notes) : Value(existing.notes),
          ),
    );
  }

  Future<void> updateSetNotes(LoggedSet set, String? notes) async {
    await _repo.upsertSets([
      set.toCompanion(false).copyWith(notes: Value(notes)),
    ]);
  }

  Future<void> addSet(
    String blockId,
    String exerciseId, {
    String setType = 'working',
  }) async {
    final existingSets = await _repo.watchSets(sessionId).first;
    final forEx = existingSets
        .where((s) => s.blockId == blockId && s.exerciseId == exerciseId)
        .toList();
    final prev = forEx.isNotEmpty ? forEx.last : null;
    final nextOrd = existingSets.isEmpty
        ? 0
        : existingSets.map((s) => s.orderIndex).reduce((a, b) => a > b ? a : b) + 1;

    await _repo.upsertSets([
      LoggedSetsCompanion.insert(
        id: _newId('set'),
        sessionId: sessionId,
        blockId: blockId,
        exerciseId: exerciseId,
        orderIndex: nextOrd,
        setType: Value(setType),
        weightKg: Value(prev?.weightKg),
        reps: Value(prev?.reps ?? 10),
        durationSec: Value(prev?.durationSec),
        rir: Value(prev?.rir ?? _prefs.defaultRir),
        restSec: Value(prev?.restSec ?? _prefs.defaultRestSec),
      ),
    ]);
  }

  Future<void> stepWeight(LoggedSet set, double deltaDisplay, String unit) async {
    if (_prefs.hapticsEnabled) {
      try {
        HapticFeedback.selectionClick();
      } catch (_) {}
    }
    final cur = WorkoutLogic.kgToDisplay(set.weightKg, unit);
    final next = (cur + deltaDisplay).clamp(0.0, 2000.0);
    await setWeightDirect(set, next, unit);
  }

  Future<void> setWeightDirect(LoggedSet set, double displayWeight, String unit) async {
    final clamped = displayWeight.clamp(0.0, 2000.0);
    final kg = WorkoutLogic.displayToKg(clamped, unit);
    await _repo.upsertSets([
      set.toCompanion(false).copyWith(weightKg: Value(kg)),
    ]);
  }

  Future<void> stepReps(LoggedSet set, int delta) async {
    if (_prefs.hapticsEnabled) {
      try {
        HapticFeedback.selectionClick();
      } catch (_) {}
    }
    final next = ((set.reps ?? 0) + delta).clamp(0, 999);
    await setRepsDirect(set, next);
  }

  Future<void> setRepsDirect(LoggedSet set, int reps) async {
    await _repo.upsertSets([
      set.toCompanion(false).copyWith(reps: Value(reps.clamp(0, 999))),
    ]);
  }

  Future<void> setRir(LoggedSet set, double? rir) async {
    await _repo.upsertSets([
      set.toCompanion(false).copyWith(rir: Value(rir)),
    ]);
  }

  Future<void> setDurationSec(LoggedSet set, int? seconds) async {
    await _repo.upsertSets([
      set.toCompanion(false).copyWith(durationSec: Value(seconds?.clamp(0, 7200))),
    ]);
  }

  Future<void> setSetType(LoggedSet set, String setType) async {
    await _repo.upsertSets([
      set.toCompanion(false).copyWith(setType: Value(setType)),
    ]);
  }

  Future<void> updateExerciseRestSec(
    String blockId,
    String exerciseId,
    int restSec,
  ) async {
    final existingSets = await _repo.watchSets(sessionId).first;
    final clamped = restSec.clamp(0, 600);
    final updated = existingSets
        .where((s) => s.blockId == blockId && s.exerciseId == exerciseId)
        .map((s) => s.toCompanion(false).copyWith(restSec: Value(clamped)))
        .toList();
    if (updated.isNotEmpty) {
      await _repo.upsertSets(updated);
    }
  }

  Future<void> toggleComplete(LoggedSet set) async {
    final nowComplete = set.isComplete == 0 ? 1 : 0;
    var isPr = 0;
    List<LoggedSet> allSets = const [];

    if (nowComplete == 1) {
      allSets = await _repo.watchSets(sessionId).first;
      if ((set.weightKg ?? 0) > 0 && (set.reps ?? 0) > 0) {
        final this1Rm =
            WorkoutLogic.estimate1RmKg(set.weightKg!, set.reps!, rir: set.rir);
        final bestPrior = allSets
            .where((s) =>
                s.id != set.id &&
                s.exerciseId == set.exerciseId &&
                s.isComplete == 1 &&
                (s.weightKg ?? 0) > 0 &&
                (s.reps ?? 0) > 0)
            .map((s) =>
                WorkoutLogic.estimate1RmKg(s.weightKg!, s.reps!, rir: s.rir))
            .fold<double>(0.0, (a, b) => a > b ? a : b);
        if (this1Rm > bestPrior && bestPrior > 0.0) {
          isPr = 1;
        }
      }
    }

    await _repo.upsertSets([
      set.toCompanion(false).copyWith(
            isComplete: Value(nowComplete),
            completedAt: Value(nowComplete == 1 ? DateTime.now().toUtc().toIso8601String() : null),
            isPr: Value(isPr),
          ),
    ]);

    if (nowComplete == 1) {
      if (_prefs.hapticsEnabled) {
        try {
          if (isPr == 1) {
            HapticFeedback.heavyImpact();
          } else {
            HapticFeedback.mediumImpact();
          }
        } catch (_) {}
      }
      final rest = set.restSec ?? _prefs.defaultRestSec;
      if (rest > 0) {
        final nextIncomplete = allSets
            .where((s) => s.id != set.id && s.isComplete == 0 && s.orderIndex > set.orderIndex)
            .firstOrNull;
        final catalog = _ref.read(mergedExerciseCatalogProvider);
        final ex = catalog[set.exerciseId];
        final nextLabel = nextIncomplete != null
            ? resolveExerciseDisplay(nextIncomplete.exerciseId, catalog).name
            : null;
        final adapted = WorkoutLogic.adaptiveRestSeconds(
          baseRestSec: rest,
          actualRir: set.rir,
          targetRir: _prefs.defaultRir,
          isCompound: ex?.isCompound ?? true,
          enabled: _prefs.rirAdaptiveRestEnabled,
          setType: set.setType,
        );
        _ref.read(restTimerProvider.notifier).start(
              adapted.restSec,
              nextLabel: nextLabel,
              adaptiveDeltaSec: adapted.deltaSec,
              sessionId: sessionId,
            );
      }
      if (_prefs.intraSessionAutoregulationEnabled) {
        final catalog = _ref.read(mergedExerciseCatalogProvider);
        final ex = catalog[set.exerciseId];
        if (ex != null) {
          final remainingCount = allSets
              .where((s) =>
                  s.id != set.id &&
                  s.blockId == set.blockId &&
                  s.exerciseId == set.exerciseId &&
                  s.isComplete == 0 &&
                  s.setType == 'working' &&
                  s.parentSetId == null)
              .length;
          final suggestion = AutoregulationEngine.evaluateNextSet(
            blockId: set.blockId,
            exercise: ex,
            setType: set.setType,
            parentSetId: set.parentSetId,
            weightKg: set.weightKg,
            actualRir: set.rir,
            targetRir: _prefs.defaultRir,
            remainingWorkingSetCount: remainingCount,
            unit: _prefs.weightUnit,
            step: WorkoutLogic.weightStepFor(
              ex,
              _prefs.weightUnit,
              customStep: _ref
                  .read(exercisePrefsProvider)[ex.id]
                  ?.stepForUnit(_prefs.weightUnit),
              defaultPlateIncrement: _prefs.weightUnit == 'kg'
                  ? _prefs.plateIncrementKg
                  : _prefs.plateIncrementLb,
            ),
          );
          _ref.read(pendingAutoregulationProvider(sessionId).notifier).state =
              suggestion;
        }
      }
    }
  }

  /// Auto-completes the first [completedSteps] primary working sets of a
  /// conditioning block (`circuit`, `tabata`, `emom`) in round-robin execution
  /// order without starting a separate rest timer (the WOD clock owns rest).
  Future<int> autoCompleteConditioningSteps(
    String blockId, {
    required int completedSteps,
  }) async {
    if (completedSteps <= 0) return 0;
    final allBlocks = await _repo.watchBlocks(sessionId).first;
    final blk = allBlocks.where((b) => b.id == blockId).firstOrNull;
    if (blk == null) return 0;
    final allSets = await _repo.watchSets(sessionId).first;
    final blkSets = allSets.where((s) => s.blockId == blockId).toList();
    final ordered = WorkoutLogic.orderBlockSetsForExecution<LoggedSet>(
      blockType: blk.blockType,
      blockSets: blkSets,
      idOf: (s) => s.id,
      exerciseIdOf: (s) => s.exerciseId,
      setTypeOf: (s) => s.setType,
      parentSetIdOf: (s) => s.parentSetId,
    );
    final primary = ordered
        .where((s) => s.setType != 'warmup' && s.parentSetId == null)
        .toList();
    final limit = completedSteps < primary.length ? completedSteps : primary.length;
    final nowIso = DateTime.now().toUtc().toIso8601String();
    final toComplete = <LoggedSetsCompanion>[];
    for (var i = 0; i < limit; i++) {
      final st = primary[i];
      if (st.isComplete == 0) {
        toComplete.add(
          st.toCompanion(false).copyWith(
                isComplete: const Value(1),
                completedAt: Value(nowIso),
              ),
        );
      }
    }
    if (toComplete.isEmpty) return 0;
    await _repo.upsertSets(toComplete);
    return toComplete.length;
  }

  /// Auto-completes a standalone timed set when its work countdown finishes
  /// and automatically starts its configured rest timer.
  Future<void> completeTimedSet(LoggedSet set) async {
    if (set.isComplete == 1) return;
    await toggleComplete(set);
  }

  Future<Future<void> Function()> applyAutoregulationSuggestion(
    AutoregulationSuggestion suggestion,
  ) async {
    final allSets = await _repo.watchSets(sessionId).first;
    final targets = allSets
        .where((s) =>
            s.blockId == suggestion.blockId &&
            s.exerciseId == suggestion.exerciseId &&
            s.isComplete == 0 &&
            s.setType == 'working' &&
            s.parentSetId == null)
        .toList();
    final snapshot = targets.map((s) => s.toCompanion(false)).toList();
    if (targets.isNotEmpty) {
      await _repo.upsertSets(
        targets
            .map(
              (s) => s.toCompanion(false).copyWith(
                    weightKg: Value(suggestion.suggestedWeightKg),
                  ),
            )
            .toList(),
      );
    }
    _ref.read(pendingAutoregulationProvider(sessionId).notifier).state = null;
    return () async {
      if (snapshot.isNotEmpty) {
        await _repo.upsertSets(snapshot);
      }
    };
  }

  Future<Future<void> Function()> deleteSetWithUndo(LoggedSet set) async {
    await _repo.deleteSet(set.id);
    return () async {
      await _repo.upsertSets([set.toCompanion(false)]);
    };
  }

  Future<Future<void> Function()> deleteBlockWithUndo(
    WorkoutBlock block,
    List<LoggedSet> sets,
  ) async {
    await _repo.deleteBlock(block.id);
    return () async {
      await _repo.upsertBlocks([block.toCompanion(false)]);
      if (sets.isNotEmpty) {
        await _repo.upsertSets(sets.map((s) => s.toCompanion(false)).toList());
      }
    };
  }

  Future<void> swapExercise(
    String blockId,
    String oldExerciseId,
    ExerciseDef newExercise, {
    bool translateLoad = true,
  }) async {
    final existingSets = await _repo.watchSets(sessionId).first;
    final catalog = _ref.read(mergedExerciseCatalogProvider);
    final oldExercise = catalog[oldExerciseId] ??
        ExerciseDef(id: oldExerciseId, name: oldExerciseId);
    final exPrefs = _ref.read(exercisePrefsProvider);
    final plateInv = _ref.read(activePlateInventoryProvider);

    double? priorWeightKg;
    if (translateLoad) {
      final prior = await _repo.getPriorSetsForExercise(
        newExercise.id,
        excludeSessionId: sessionId,
        limit: 15,
      );
      final cutoffIso = DateTime.now()
          .subtract(const Duration(days: 90))
          .toIso8601String()
          .substring(0, 10);
      for (final ps in prior) {
        if (ps.sessionDate.compareTo(cutoffIso) >= 0 &&
            ps.set.setType != 'warmup' &&
            (ps.set.weightKg ?? 0.0) > 0.0) {
          priorWeightKg = ps.set.weightKg;
          break;
        }
      }
    }

    final toUpdate = existingSets
        .where((s) =>
            s.blockId == blockId &&
            s.exerciseId == oldExerciseId &&
            s.isComplete == 0)
        .map((s) {
      Value<double?> weightVal = Value(s.weightKg);
      if (translateLoad) {
        final translated = LoadTranslationEngine.translate(
          fromExercise: oldExercise,
          toExercise: newExercise,
          currentWeightKg: s.weightKg,
          targetReps: s.reps,
          priorTargetWeightKg: s.setType == 'warmup' ? null : priorWeightKg,
          unit: _prefs.weightUnit,
          fromCountBoth: exPrefs[oldExercise.id]?.countBoth,
          toCountBoth: exPrefs[newExercise.id]?.countBoth,
          plateInventory: plateInv,
        );
        if (s.setType != 'warmup' || translated.weightKg == null) {
          weightVal = Value(translated.weightKg);
        } else if (oldExercise.id != newExercise.id && s.weightKg != null) {
          final warmupScaled = LoadTranslationEngine.translate(
            fromExercise: oldExercise,
            toExercise: newExercise,
            currentWeightKg: s.weightKg,
            unit: _prefs.weightUnit,
            fromCountBoth: exPrefs[oldExercise.id]?.countBoth,
            toCountBoth: exPrefs[newExercise.id]?.countBoth,
            plateInventory: plateInv,
          );
          weightVal = Value(warmupScaled.weightKg);
        }
      }
      return s.toCompanion(false).copyWith(
            exerciseId: Value(newExercise.id),
            restSec: Value(
              newExercise.restSeconds > 0 ? newExercise.restSeconds : s.restSec,
            ),
            weightKg: weightVal,
          );
    }).toList();
    if (toUpdate.isNotEmpty) {
      await _repo.upsertSets(toUpdate);
    }
  }

  Future<FinishSummary> finishSession({String? notes}) async {
    final existing = await _repo.getSessionById(sessionId);
    final allSets = await _repo.watchSets(sessionId).first;
    final completed = allSets.where((s) => s.isComplete == 1).toList();
    final effective = completed.fold<double>(
      0.0,
      (sum, s) =>
          sum +
          WorkoutLogic.effectiveSetWeight(
            s.setType,
            s.rir,
            hasParent: s.parentSetId != null,
          ),
    );
    final prCount = completed.where((s) => s.isPr == 1).length;

    final nowIso = DateTime.now().toUtc().toIso8601String();
    if (existing != null) {
      await _repo.upsertSession(
        existing.toCompanion(false).copyWith(
              status: const Value('completed'),
              completedAt: Value(nowIso),
              notes: notes != null ? Value(notes) : Value(existing.notes),
            ),
      );
    }
    _ref.read(restTimerProvider.notifier).skip();
    _ref.read(busyGymLockoutProvider(sessionId).notifier).clear();
    unawaited(_ref.read(autoBackupProvider.notifier).runBackup());
    unawaited(_ref.read(syncProvider.notifier).syncIfDue(throttle: Duration.zero));

    final replay = existing != null
        ? await buildReplayForSession(
            sessionId,
            sessionOverride: existing.copyWith(
              status: 'completed',
              completedAt: Value(nowIso),
              notes: notes != null ? Value(notes) : Value(existing.notes),
            ),
          )
        : null;

    // Propagate closed-loop progression targets to upcoming planned sessions
    var progressedCount = 0;
    ReactiveDeloadAssessment? deloadAssessment;
    if (existing != null && completed.isNotEmpty) {
      try {
        final catalog = _ref.read(mergedExerciseCatalogProvider);
        final exercisePrefs = _ref.read(exercisePrefsProvider);
        final unit = _prefs.weightUnit;
        final plateInc =
            unit == 'kg' ? _prefs.plateIncrementKg : _prefs.plateIncrementLb;
        final doneExIds = completed
            .where((s) => s.setType != 'warmup' && s.parentSetId == null)
            .map((s) => s.exerciseId)
            .toSet();
        final allCompletedHistory =
            await _repo.getCompletedSetsForExercises(doneExIds);
        final historySnaps = buildExerciseHistorySnapshots(allCompletedHistory);

        final upcoming = (await _repo
                .watchRecentSessions(sinceDate: existing.date)
                .first)
            .where((s) =>
                s.status == 'planned' &&
                s.id != existing.id &&
                s.date.compareTo(existing.date) > 0)
            .toList()
          ..sort((a, b) {
            final aSame = a.planId != null && a.planId == existing.planId ? 0 : 1;
            final bSame = b.planId != null && b.planId == existing.planId ? 0 : 1;
            if (aSame != bSame) return aSame.compareTo(bSame);
            return a.date.compareTo(b.date);
          });

        if (upcoming.isNotEmpty) {
          final targetSession = upcoming.first;
          final targetSets = await _repo.watchSets(targetSession.id).first;
          final toUpdate = <LoggedSetsCompanion>[];
          for (final exId in doneExIds) {
            final ex = catalog[exId];
            if (ex == null) continue;
            final matching = targetSets
                .where((s) =>
                    s.exerciseId == exId &&
                    s.isComplete == 0 &&
                    s.setType != 'warmup' &&
                    s.parentSetId == null)
                .toList();
            if (matching.isEmpty) continue;
            final repTarget = matching.first.reps ?? 8;
            final rx = ProgressionEngine.prescribeNext(
              exercise: ex,
              history: historySnaps[exId] ?? const [],
              repMin: repTarget,
              repMax: repTarget + 4,
              targetRir: _prefs.defaultRir,
              unit: unit,
              customStep: exercisePrefs[exId]?.stepForUnit(unit),
              defaultPlateIncrement: plateInc,
            );
            if (rx.targetWeightKg == null &&
                rx.action == ProgressionAction.unseeded) {
              continue;
            }
            for (final s in matching) {
              toUpdate.add(s.toCompanion(false).copyWith(
                    weightKg: Value(rx.targetWeightKg),
                    reps: Value(rx.targetReps),
                  ));
            }
            progressedCount++;
          }
          if (toUpdate.isNotEmpty) {
            await _repo.upsertSets(toUpdate);
          }
        }
        deloadAssessment = _ref.read(reactiveDeloadProvider);
      } catch (_) {
        // Non-fatal: finishing the workout must always succeed.
      }
    }

    return FinishSummary(
      completedSets: completed.length,
      effectiveSets: effective,
      prCount: prCount,
      replay: replay,
      progressedExercisesCount: progressedCount,
      deloadAssessment: deloadAssessment,
    );
  }

  Future<WorkoutReplayData> buildReplayForSession(
    String targetSessionId, {
    WorkoutSession? sessionOverride,
  }) async {
    final session = sessionOverride ?? await _repo.getSessionById(targetSessionId);
    final sessions = await _repo.watchRecentSessions(limit: 200).first;
    final sessionSets = await _repo.watchSets(targetSessionId).first;
    final anchorDate = DateTime.tryParse(session?.date ?? '') ?? DateTime.now();
    final windowStart = DateTime(anchorDate.year, anchorDate.month, anchorDate.day)
        .subtract(const Duration(days: 120));
    final allCompleted = await _repo
        .watchCompletedSetsWithDate(
          sinceDate: formatIsoDate(windowStart),
          untilDate: session?.date,
        )
        .first;
    final exercises = _ref.read(mergedExerciseCatalogProvider);
    final landmarks = _ref.read(volumeLandmarksProvider);
    final exercisePrefs = _ref.read(exercisePrefsProvider);
    final unit = _prefs.weightUnit;

    final sessionBlocks = await _repo.watchBlocks(targetSessionId).first;
    final priorBlocks = <WorkoutBlock>[];
    for (final s in sessions) {
      if (s.id == targetSessionId || s.status != 'completed') continue;
      if (s.date.compareTo(formatIsoDate(windowStart)) < 0) continue;
      final blks = await _repo.watchBlocks(s.id).first;
      priorBlocks.addAll(blks);
    }

    return buildWorkoutReplay(
      session: session ??
          WorkoutSession(
            id: targetSessionId,
            title: 'Workout',
            date: DateTime.now().toIso8601String().substring(0, 10),
            status: 'completed',
            source: 'manual',
            updatedAt: '',
          ),
      sessionSets: sessionSets,
      allCompletedSetsWithDate: allCompleted,
      allSessions: sessions,
      exercises: exercises,
      landmarks: landmarks,
      unit: unit,
      exercisePrefs: exercisePrefs,
      sessionBlocks: sessionBlocks,
      priorBlocks: priorBlocks,
    );
  }

  Future<({int updatedSets, int trimmedSets, Future<void> Function() undo})>
      applyReadinessScaling(ReadinessScalingPlan plan) async {
    final allSets = await _repo.watchSets(sessionId).first;
    final snapshot = allSets.map((s) => s.toCompanion(false)).toList();

    final qualifying = allSets
        .where((s) =>
            s.isComplete == 0 &&
            s.setType != 'warmup' &&
            s.parentSetId == null)
        .toList();

    final catalog = _ref.read(mergedExerciseCatalogProvider);
    final exercisePrefs = _ref.read(exercisePrefsProvider);
    final unit = _prefs.weightUnit;
    final defaultPlateInc =
        unit == 'kg' ? _prefs.plateIncrementKg : _prefs.plateIncrementLb;

    final toTrimIds = <String>{};
    if (plan.setTrimPerExercise > 0) {
      final byGroup = <String, List<LoggedSet>>{};
      for (final s in qualifying) {
        final key = '${s.blockId}::${s.exerciseId}';
        byGroup.putIfAbsent(key, () => []).add(s);
      }
      for (final group in byGroup.values) {
        group.sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
        var remaining = group.length;
        var toRemove = plan.setTrimPerExercise;
        for (var i = group.length - 1; i >= 0 && toRemove > 0; i--) {
          if (remaining <= 2) break;
          toTrimIds.add(group[i].id);
          remaining--;
          toRemove--;
        }
      }
    }

    final toUpdate = <LoggedSetsCompanion>[];
    for (final s in qualifying) {
      if (toTrimIds.contains(s.id)) continue;
      final ex = catalog[s.exerciseId];
      final pref = exercisePrefs[s.exerciseId];
      final step = WorkoutLogic.weightStepFor(
        ex,
        unit,
        customStep: pref?.stepForUnit(unit),
        defaultPlateIncrement: defaultPlateInc,
      );
      double? nextWeightKg = s.weightKg;
      if ((s.weightKg ?? 0.0) > 0.0 && plan.loadMultiplier != 1.0) {
        final disp = WorkoutLogic.kgToDisplay(s.weightKg, unit);
        final scaled = ReadinessEngine.scaleDisplayWeight(
          displayWeight: disp,
          loadMultiplier: plan.loadMultiplier,
          step: step,
        );
        nextWeightKg = WorkoutLogic.displayToKg(scaled, unit);
      }
      final nextRir = ((s.rir ?? _prefs.defaultRir) + plan.rirDelta).clamp(0.0, 5.0);
      toUpdate.add(
        s.toCompanion(false).copyWith(
              weightKg: Value(nextWeightKg),
              rir: Value(nextRir),
            ),
      );
    }

    if (toUpdate.isNotEmpty) {
      await _repo.upsertSets(toUpdate);
    }
    for (final id in toTrimIds) {
      await _repo.deleteSet(id);
    }

    return (
      updatedSets: toUpdate.length,
      trimmedSets: toTrimIds.length,
      undo: () async {
        await _repo.upsertSets(snapshot);
      },
    );
  }

  /// Auto 'Welcome Back' re-entry ramp (`#269`): lowers uncompleted working
  /// loads by [loadFactor] (rounded to `2.5 lb` / `1.25 kg`) and trims up to
  /// [trimSets] trailing working sets on exercises with `>= 3` working sets.
  Future<({int updatedSets, int trimmedSets, Future<void> Function() undo})>
      applyReEntryRamp({double loadFactor = 0.90, int trimSets = 1}) async {
    final allSets = await _repo.watchSets(sessionId).first;
    final snapshot = allSets.map((s) => s.toCompanion(false)).toList();

    final qualifying = allSets
        .where((s) =>
            s.isComplete == 0 &&
            s.setType != 'warmup' &&
            s.parentSetId == null)
        .toList();

    final unit = _prefs.weightUnit;
    final step = unit == 'kg' ? 1.25 : 2.5;

    final toTrimIds = <String>{};
    if (trimSets > 0) {
      final byGroup = <String, List<LoggedSet>>{};
      for (final s in qualifying) {
        byGroup.putIfAbsent('${s.blockId}::${s.exerciseId}', () => []).add(s);
      }
      for (final group in byGroup.values) {
        group.sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
        var remaining = group.length;
        var toRemove = trimSets;
        for (var i = group.length - 1; i >= 0 && toRemove > 0; i--) {
          if (remaining < 3) break;
          toTrimIds.add(group[i].id);
          remaining--;
          toRemove--;
        }
      }
    }

    final toUpdate = <LoggedSetsCompanion>[];
    for (final s in qualifying) {
      if (toTrimIds.contains(s.id)) continue;
      final curKg = s.weightKg ?? 0.0;
      if (curKg <= 0.0) continue;
      final disp = WorkoutLogic.kgToDisplay(curKg, unit);
      final scaled = ReadinessEngine.scaleDisplayWeight(
        displayWeight: disp,
        loadMultiplier: loadFactor,
        step: step,
      );
      final nextKg = WorkoutLogic.displayToKg(scaled, unit);
      toUpdate.add(s.toCompanion(false).copyWith(weightKg: Value(nextKg)));
    }

    if (toUpdate.isNotEmpty) {
      await _repo.upsertSets(toUpdate);
    }
    for (final id in toTrimIds) {
      await _repo.deleteSet(id);
    }

    return (
      updatedSets: toUpdate.length,
      trimmedSets: toTrimIds.length,
      undo: () async {
        await _repo.upsertSets(snapshot);
      },
    );
  }

  Future<({int trimmedSets, Future<void> Function() undo})>
      trimExcessFatigueSets({
    required Set<String> overMrvMuscles,
    required bool overFatigueBudget,
  }) async {
    final allSets = await _repo.watchSets(sessionId).first;
    final snapshot = allSets.map((s) => s.toCompanion(false)).toList();
    final catalog = _ref.read(mergedExerciseCatalogProvider);

    final byGroup = <String, List<LoggedSet>>{};
    final completedWorkingCount = <String, int>{};
    for (final s in allSets) {
      if (s.setType == 'warmup' || s.parentSetId != null) continue;
      final key = '${s.blockId}::${s.exerciseId}';
      if (s.isComplete == 1) {
        completedWorkingCount[key] = (completedWorkingCount[key] ?? 0) + 1;
      } else {
        byGroup.putIfAbsent(key, () => []).add(s);
      }
    }

    var candidateKeys = byGroup.keys.toList();
    if (overMrvMuscles.isNotEmpty) {
      candidateKeys = candidateKeys.where((key) {
        final exId = byGroup[key]!.first.exerciseId;
        final ex = catalog[exId];
        if (ex == null) return false;
        return ex.primaryMuscles.any(overMrvMuscles.contains);
      }).toList();
    } else if (overFatigueBudget) {
      candidateKeys.sort((a, b) {
        final exA = catalog[byGroup[a]!.first.exerciseId];
        final exB = catalog[byGroup[b]!.first.exerciseId];
        return (exB?.fatigueCost ?? 2).compareTo(exA?.fatigueCost ?? 2);
      });
    } else {
      candidateKeys = const [];
    }

    final toTrimIds = <String>[];
    for (final key in candidateKeys) {
      final group = byGroup[key]!
        ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
      final totalWorking = (completedWorkingCount[key] ?? 0) + group.length;
      if (totalWorking <= 1 || group.isEmpty) continue;
      toTrimIds.add(group.last.id);
    }

    for (final id in toTrimIds) {
      await _repo.deleteSet(id);
    }

    return (
      trimmedSets: toTrimIds.length,
      undo: () async {
        await _repo.upsertSets(snapshot);
      },
    );
  }

  Future<({int swappedExercises, int deferredBlocks, Future<void> Function() undo})>
      applyBusyGymReroute(List<BusyGymRerouteAction> actions) async {
    final allBlocks = await _repo.watchBlocks(sessionId).first;
    final allSets = await _repo.watchSets(sessionId).first;
    final blockSnapshot = allBlocks.map((b) => b.toCompanion(false)).toList();
    final setSnapshot = allSets.map((s) => s.toCompanion(false)).toList();

    final blockMap = {for (final b in allBlocks) b.id: b};
    final updatedBlocks = <WorkoutBlocksCompanion>[];
    final updatedSets = <LoggedSetsCompanion>[];
    final deferredIds = <String>{};
    var swapped = 0;

    for (final act in actions) {
      if (act.type == RerouteActionType.defer) {
        deferredIds.add(act.blockId);
        continue;
      }
      final rep = act.replacement;
      if (rep == null) continue;

      final prior = await _repo.getPriorSetsForExercise(
        rep.id,
        excludeSessionId: sessionId,
        limit: 15,
      );
      double? priorWeightKg;
      for (final ps in prior) {
        if (ps.set.setType != 'warmup' && (ps.set.weightKg ?? 0.0) > 0.0) {
          priorWeightKg = ps.set.weightKg;
          break;
        }
      }

      final matching = allSets
          .where((s) =>
              s.blockId == act.blockId &&
              s.exerciseId == act.oldExerciseId &&
              s.isComplete == 0)
          .toList();
      if (matching.isEmpty) continue;

      final catalog = _ref.read(mergedExerciseCatalogProvider);
      final oldEx = catalog[act.oldExerciseId] ??
          ExerciseDef(id: act.oldExerciseId, name: act.oldExerciseId);
      final exPrefs = _ref.read(exercisePrefsProvider);
      final plateInv = _ref.read(activePlateInventoryProvider);

      for (final s in matching) {
        final translated = LoadTranslationEngine.translate(
          fromExercise: oldEx,
          toExercise: rep,
          currentWeightKg: s.weightKg,
          targetReps: s.reps,
          priorTargetWeightKg: s.setType == 'warmup' ? null : priorWeightKg,
          unit: _prefs.weightUnit,
          fromCountBoth: exPrefs[oldEx.id]?.countBoth,
          toCountBoth: exPrefs[rep.id]?.countBoth,
          plateInventory: plateInv,
        );
        updatedSets.add(
          s.toCompanion(false).copyWith(
                exerciseId: Value(rep.id),
                restSec: Value(rep.restSeconds > 0 ? rep.restSeconds : s.restSec),
                weightKg: Value(translated.weightKg),
              ),
        );
      }

      final blk = blockMap[act.blockId];
      if (blk != null && blk.blockType == 'straight') {
        final blkExIds = allSets
            .where((s) => s.blockId == blk.id)
            .map((s) => s.exerciseId)
            .toSet();
        if (blkExIds.length == 1 && blkExIds.first == act.oldExerciseId) {
          updatedBlocks.add(blk.toCompanion(false).copyWith(title: Value(rep.name)));
        }
      }
      swapped++;
    }

    if (updatedSets.isNotEmpty) {
      await _repo.upsertSets(updatedSets);
    }

    if (deferredIds.isNotEmpty) {
      final keep = allBlocks.where((b) => !deferredIds.contains(b.id)).toList();
      final move = allBlocks.where((b) => deferredIds.contains(b.id)).toList();
      final reordered = [...keep, ...move];
      final titleOverrides = {for (final b in updatedBlocks) b.id.value: b.title};
      final reorderCompanions = <WorkoutBlocksCompanion>[];
      for (var i = 0; i < reordered.length; i++) {
        final b = reordered[i];
        reorderCompanions.add(
          b.toCompanion(false).copyWith(
                orderIndex: Value(i),
                title: titleOverrides[b.id] ?? Value(b.title),
              ),
        );
      }
      await _repo.upsertBlocks(reorderCompanions);
    } else if (updatedBlocks.isNotEmpty) {
      await _repo.upsertBlocks(updatedBlocks);
    }

    return (
      swappedExercises: swapped,
      deferredBlocks: deferredIds.length,
      undo: () async {
        await _repo.upsertBlocks(blockSnapshot);
        await _repo.upsertSets(setSnapshot);
      },
    );
  }

  Future<void> reopenSession() async {
    final existing = await _repo.getSessionById(sessionId);
    if (existing == null) return;
    await _repo.upsertSession(
      existing.toCompanion(false).copyWith(
            status: const Value('in_progress'),
            completedAt: const Value(null),
          ),
    );
  }
}

final pendingAutoregulationProvider =
    StateProvider.family<AutoregulationSuggestion?, String>(
  (ref, sessionId) => null,
);

final loggerControllerProvider =
    Provider.family<LoggerController, String>((ref, sessionId) {
  return LoggerController(ref, sessionId);
});
