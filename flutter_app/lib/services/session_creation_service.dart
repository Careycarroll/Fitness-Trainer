import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:uuid/uuid.dart';

import '../data/assets/exercise_def.dart';
import '../data/db/app_database.dart';
import '../data/repositories/data_repository.dart';
import '../engine/engine_models.dart';
import '../engine/preset_expander.dart';
import '../providers/settings_provider.dart';

/// Unified session creation & duplication service (`#220`).
///
/// Centralizes all `WorkoutSessionsCompanion.insert` + block/set scaffolding
/// so every newly created workout records `equipmentProfileId`, sets clean
/// timestamps, and preserves rich `rawTemplateJson` structures.
class SessionCreationService {
  SessionCreationService(this._repo);

  final DataRepository _repo;
  static const _uuid = Uuid();

  String _newId(String prefix) => '${prefix}_${_uuid.v4().substring(0, 8)}';

  String _nowIso() => DateTime.now().toUtc().toIso8601String();

  /// Creates an empty `in_progress` session for [isoDate].
  Future<String> createEmptySession({
    required String isoDate,
    String title = 'Custom Workout',
    String source = 'custom',
    String? equipmentProfileId,
  }) async {
    final sessId = _newId('sess');
    await _repo.upsertSession(
      WorkoutSessionsCompanion.insert(
        id: sessId,
        date: isoDate,
        startedAt: Value(_nowIso()),
        title: title,
        source: Value(source),
        status: const Value('in_progress'),
        equipmentProfileId: Value(equipmentProfileId),
      ),
    );
    return sessId;
  }

  /// Creates an `in_progress` session from [template].
  ///
  /// When [template.rawTemplateJson] contains a valid `blocks` list matching
  /// the Save-as-Template format (`blockType`, `title`, `exercises` entries),
  /// exact blocks and per-set prescriptions are restored. Otherwise falls back
  /// to `exerciseIdsJson` with 3 working sets per exercise.
  Future<String> createFromTemplate(
    WorkoutTemplate template, {
    required String isoDate,
    required Map<String, ExerciseDef> catalog,
    required AppPreferencesState prefs,
    String? equipmentProfileId,
  }) async {
    final sessId = _newId('sess');
    await _repo.upsertSession(
      WorkoutSessionsCompanion.insert(
        id: sessId,
        date: isoDate,
        startedAt: Value(_nowIso()),
        title: template.name,
        source: const Value('template'),
        status: const Value('in_progress'),
        templateId: Value(template.id),
        equipmentProfileId: Value(equipmentProfileId),
      ),
    );

    final blocks = <WorkoutBlocksCompanion>[];
    final sets = <LoggedSetsCompanion>[];
    var setOrd = 0;
    var restoredFromRaw = false;

    final rawStr = template.rawTemplateJson;
    if (rawStr != null && rawStr.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(rawStr);
        final rawBlocks = decoded is Map<String, dynamic>
            ? decoded['blocks'] as List<dynamic>?
            : null;
        if (rawBlocks != null && rawBlocks.isNotEmpty) {
          for (var bIdx = 0; bIdx < rawBlocks.length; bIdx++) {
            final rb = rawBlocks[bIdx] as Map<String, dynamic>;
            final blkId = _newId('blk');
            final blockType = (rb['blockType'] as String?) ?? 'straight';
            final title = rb['title'] as String?;
            final rawExercises = rb['exercises'] as List<dynamic>? ?? const [];

            blocks.add(
              WorkoutBlocksCompanion.insert(
                id: blkId,
                sessionId: sessId,
                orderIndex: bIdx,
                blockType: Value(blockType),
                title: Value(title),
              ),
            );

            for (final re in rawExercises) {
              final entry = re as Map<String, dynamic>;
              final exId = entry['exerciseId'] as String?;
              if (exId == null || exId.isEmpty) continue;
              final ex = catalog[exId];
              sets.add(
                LoggedSetsCompanion.insert(
                  id: _newId('set'),
                  sessionId: sessId,
                  blockId: blkId,
                  exerciseId: exId,
                  orderIndex: setOrd++,
                  reps: Value((entry['reps'] as num?)?.toInt()),
                  durationSec: Value((entry['durationSec'] as num?)?.toInt()),
                  restSec: Value(
                    (entry['restSec'] as num?)?.toInt() ??
                        ex?.restSeconds ??
                        prefs.defaultRestSec,
                  ),
                  rir: Value(prefs.defaultRir),
                ),
              );
            }
          }
          restoredFromRaw = blocks.isNotEmpty;
        }
      } catch (_) {
        // Fall back to exerciseIdsJson below on malformed JSON.
        blocks.clear();
        sets.clear();
        setOrd = 0;
        restoredFromRaw = false;
      }
    }

    if (!restoredFromRaw) {
      List<String> exIds = const [];
      try {
        exIds = (jsonDecode(template.exerciseIdsJson) as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList();
      } catch (_) {}

      for (var i = 0; i < exIds.length; i++) {
        final exId = exIds[i];
        final ex = catalog[exId];
        final blkId = _newId('blk');
        blocks.add(
          WorkoutBlocksCompanion.insert(
            id: blkId,
            sessionId: sessId,
            orderIndex: i,
            blockType: const Value('straight'),
            title: Value(ex?.name ?? exId),
          ),
        );
        for (var r = 0; r < 3; r++) {
          sets.add(
            LoggedSetsCompanion.insert(
              id: _newId('set'),
              sessionId: sessId,
              blockId: blkId,
              exerciseId: exId,
              orderIndex: setOrd++,
              reps: Value(ex?.repLow ?? 10),
              rir: Value(prefs.defaultRir),
              restSec: Value(ex?.restSeconds ?? prefs.defaultRestSec),
            ),
          );
        }
      }
    }

    if (blocks.isNotEmpty) await _repo.upsertBlocks(blocks);
    if (sets.isNotEmpty) await _repo.upsertSets(sets);
    return sessId;
  }

  /// Persists a generated session (Daily WOD, Builder plan, or Classic preset),
  /// expanding `setRamps` and interleaving superset rounds cleanly.
  Future<String> createFromGeneratedSession(
    GeneratedSession generated, {
    required String isoDate,
    required String source,
    String status = 'in_progress',
    String? planId,
    String? equipmentProfileId,
  }) async {
    final sessId = _newId('sess');
    final sessionRow = WorkoutSessionsCompanion.insert(
      id: sessId,
      date: isoDate,
      startedAt: status == 'in_progress' ? Value(_nowIso()) : const Value(null),
      title: generated.dayLabel,
      source: Value(source),
      status: Value(status),
      planId: Value(planId),
      equipmentProfileId: Value(equipmentProfileId),
    );

    final blocks = <WorkoutBlocksCompanion>[];
    final sets = <LoggedSetsCompanion>[];
    _buildGeneratedChildren(
      generated: generated,
      sessionId: sessId,
      blocksOut: blocks,
      setsOut: sets,
    );

    await _repo.upsertSession(sessionRow);
    if (blocks.isNotEmpty) await _repo.upsertBlocks(blocks);
    if (sets.isNotEmpty) await _repo.upsertSets(sets);
    return sessId;
  }

  /// Batch-persists multiple generated sessions in a minimal set of DB writes.
  Future<List<String>> createBatchFromGeneratedSessions(
    List<(GeneratedSession session, String isoDate)> items, {
    required String source,
    required String status,
    String? planId,
    String? equipmentProfileId,
  }) async {
    final sessIds = <String>[];
    final sessRows = <WorkoutSessionsCompanion>[];
    final blockRows = <WorkoutBlocksCompanion>[];
    final setRows = <LoggedSetsCompanion>[];
    final now = status == 'in_progress' ? _nowIso() : null;

    for (final (generated, isoDate) in items) {
      final sessId = _newId('sess');
      sessIds.add(sessId);
      sessRows.add(
        WorkoutSessionsCompanion.insert(
          id: sessId,
          date: isoDate,
          startedAt: Value(now),
          title: generated.dayLabel,
          source: Value(source),
          status: Value(status),
          planId: Value(planId),
          equipmentProfileId: Value(equipmentProfileId),
        ),
      );
      _buildGeneratedChildren(
        generated: generated,
        sessionId: sessId,
        blocksOut: blockRows,
        setsOut: setRows,
      );
    }

    if (sessRows.isNotEmpty) await _repo.upsertSessions(sessRows);
    if (blockRows.isNotEmpty) await _repo.upsertBlocks(blockRows);
    if (setRows.isNotEmpty) await _repo.upsertSets(setRows);
    return sessIds;
  }

  void _buildGeneratedChildren({
    required GeneratedSession generated,
    required String sessionId,
    required List<WorkoutBlocksCompanion> blocksOut,
    required List<LoggedSetsCompanion> setsOut,
  }) {
    var setOrder = 0;
    for (var bIdx = 0; bIdx < generated.blocks.length; bIdx++) {
      final blk = generated.blocks[bIdx];
      final blkId = _newId('blk');
      blocksOut.add(
        WorkoutBlocksCompanion.insert(
          id: blkId,
          sessionId: sessionId,
          orderIndex: bIdx,
          blockType: Value(blk.blockType),
          title: Value(blk.title),
          timeCapSec: Value(blk.timeCapSec),
          roundsTarget: Value(blk.roundsTarget),
        ),
      );

      if (blk.blockType == 'superset' && blk.items.length >= 2) {
        final expandedByItem = [
          for (final item in blk.items)
            PresetExpander.expandItem(
              item,
              fallbackWeightKg: item.targetWeightKg,
            ),
        ];
        final maxRounds = expandedByItem
            .map((e) => e.length)
            .fold<int>(0, (m, v) => v > m ? v : m);
        for (var r = 0; r < maxRounds; r++) {
          for (final list in expandedByItem) {
            if (r >= list.length) continue;
            final exp = list[r];
            setsOut.add(
              LoggedSetsCompanion.insert(
                id: _newId('set'),
                sessionId: sessionId,
                blockId: blkId,
                exerciseId: exp.exerciseId,
                orderIndex: setOrder++,
                setType: Value(exp.setType),
                weightKg: Value(exp.weightKg),
                reps: Value(exp.reps),
                durationSec: Value(exp.durationSec),
                restSec: Value(exp.restSec),
                rir: Value(exp.rir),
              ),
            );
          }
        }
      } else {
        for (final item in blk.items) {
          final expanded = PresetExpander.expandItem(
            item,
            fallbackWeightKg: item.targetWeightKg,
          );
          for (final exp in expanded) {
            setsOut.add(
              LoggedSetsCompanion.insert(
                id: _newId('set'),
                sessionId: sessionId,
                blockId: blkId,
                exerciseId: exp.exerciseId,
                orderIndex: setOrder++,
                setType: Value(exp.setType),
                weightKg: Value(exp.weightKg),
                reps: Value(exp.reps),
                durationSec: Value(exp.durationSec),
                restSec: Value(exp.restSec),
                rir: Value(exp.rir),
              ),
            );
          }
        }
      }
    }
  }

  /// Duplicates [source] onto [targetIsoDate], cloning blocks & sets with fresh
  /// IDs and resetting `isComplete = 0`, `completedAt = null`, and `isPr = 0`.
  Future<String> duplicateSession(
    WorkoutSession source, {
    required String targetIsoDate,
    String status = 'planned',
    String? equipmentProfileId,
  }) async {
    final oldBlocks = await _repo.watchBlocks(source.id).first;
    final oldSets = await _repo.watchSets(source.id).first;
    final newSessId = _newId('sess');
    await _repo.upsertSession(
      WorkoutSessionsCompanion.insert(
        id: newSessId,
        date: targetIsoDate,
        startedAt: status == 'in_progress' ? Value(_nowIso()) : const Value(null),
        title: source.title,
        source: Value(source.source),
        status: Value(status),
        equipmentProfileId: Value(equipmentProfileId ?? source.equipmentProfileId),
      ),
    );

    final blockMap = <String, String>{};
    final newBlocks = <WorkoutBlocksCompanion>[];
    for (final b in oldBlocks) {
      final newBlkId = _newId('blk');
      blockMap[b.id] = newBlkId;
      newBlocks.add(
        b.toCompanion(false).copyWith(
              id: Value(newBlkId),
              sessionId: Value(newSessId),
            ),
      );
    }

    final newSets = oldSets
        .map(
          (s) => s.toCompanion(false).copyWith(
                id: Value(_newId('set')),
                sessionId: Value(newSessId),
                blockId: Value(blockMap[s.blockId] ?? s.blockId),
                isComplete: const Value(0),
                completedAt: const Value(null),
                isPr: const Value(0),
              ),
        )
        .toList();

    if (newBlocks.isNotEmpty) await _repo.upsertBlocks(newBlocks);
    if (newSets.isNotEmpty) await _repo.upsertSets(newSets);
    return newSessId;
  }
}
