import 'package:drift/drift.dart' show Value;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../data/assets/exercise_def.dart';
import '../data/db/app_database.dart';
import '../data/repositories/data_repository.dart';
import '../engine/workout_logic.dart';
import 'app_providers.dart';
import 'session_providers.dart';
import 'settings_provider.dart';

class FinishSummary {
  final int completedSets;
  final double effectiveSets;
  final int prCount;

  const FinishSummary({
    required this.completedSets,
    required this.effectiveSets,
    required this.prCount,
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
    final sessions = await _repo.watchRecentSessions().first;
    final existing = sessions.where((s) => s.id == sessionId).firstOrNull;
    if (existing == null) return;
    await _repo.upsertSession(existing.toCompanion(false).copyWith(title: Value(trimmed)));
  }

  Future<void> addExercise(ExerciseDef ex, {int defaultSets = 3}) async {
    final existingBlocks = await _repo.watchBlocks(sessionId).first;
    final existingSets = await _repo.watchSets(sessionId).first;
    final blkId = _newId('blk');
    final nextBlockOrd = existingBlocks.isEmpty
        ? 0
        : existingBlocks.map((b) => b.orderIndex).reduce((a, b) => a > b ? a : b) + 1;
    var nextSetOrd = existingSets.isEmpty
        ? 0
        : existingSets.map((s) => s.orderIndex).reduce((a, b) => a > b ? a : b) + 1;

    final isTime = ex.trackingType == 'time';
    final restSec = ex.restSeconds > 0 ? ex.restSeconds : _prefs.defaultRestSec;

    await _repo.upsertBlocks([
      WorkoutBlocksCompanion.insert(
        id: blkId,
        sessionId: sessionId,
        orderIndex: nextBlockOrd,
        blockType: const Value('straight'),
        title: Value(ex.name),
      ),
    ]);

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

    if (nowComplete == 1 && (set.weightKg ?? 0) > 0 && (set.reps ?? 0) > 0) {
      final this1Rm = WorkoutLogic.estimate1RmKg(set.weightKg!, set.reps!);
      final allSets = await _repo.watchSets(sessionId).first;
      final bestPrior = allSets
          .where((s) =>
              s.id != set.id &&
              s.exerciseId == set.exerciseId &&
              s.isComplete == 1 &&
              (s.weightKg ?? 0) > 0 &&
              (s.reps ?? 0) > 0)
          .map((s) => WorkoutLogic.estimate1RmKg(s.weightKg!, s.reps!))
          .fold<double>(0.0, (a, b) => a > b ? a : b);
      if (this1Rm > bestPrior && bestPrior > 0.0) {
        isPr = 1;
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
      try {
        HapticFeedback.mediumImpact();
      } catch (_) {}
      final rest = set.restSec ?? _prefs.defaultRestSec;
      if (rest > 0) {
        _ref.read(restTimerProvider.notifier).start(rest);
      }
    }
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
    ExerciseDef newExercise,
  ) async {
    final existingSets = await _repo.watchSets(sessionId).first;
    final toUpdate = existingSets
        .where((s) =>
            s.blockId == blockId &&
            s.exerciseId == oldExerciseId &&
            s.isComplete == 0)
        .map((s) => s.toCompanion(false).copyWith(
              exerciseId: Value(newExercise.id),
              restSec: Value(
                newExercise.restSeconds > 0 ? newExercise.restSeconds : s.restSec,
              ),
            ))
        .toList();
    if (toUpdate.isNotEmpty) {
      await _repo.upsertSets(toUpdate);
    }
  }

  Future<FinishSummary> finishSession({String? notes}) async {
    final sessions = await _repo.watchRecentSessions().first;
    final existing = sessions.where((s) => s.id == sessionId).firstOrNull;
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

    if (existing != null) {
      await _repo.upsertSession(
        existing.toCompanion(false).copyWith(
              status: const Value('completed'),
              completedAt: Value(DateTime.now().toUtc().toIso8601String()),
              notes: notes != null ? Value(notes) : Value(existing.notes),
            ),
      );
    }
    _ref.read(restTimerProvider.notifier).skip();

    return FinishSummary(
      completedSets: completed.length,
      effectiveSets: effective,
      prCount: prCount,
    );
  }
}

final loggerControllerProvider =
    Provider.family<LoggerController, String>((ref, sessionId) {
  return LoggerController(ref, sessionId);
});
