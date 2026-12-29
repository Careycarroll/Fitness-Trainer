import 'dart:convert';

import 'package:drift/drift.dart';

import '../db/app_database.dart';
import '../models/backup_payload.dart';
import '../../engine/sync_merge_engine.dart';
import '../../services/secure_secret_store.dart';
import 'data_repository.dart';

const String kSyncTombstonesKey = 'sync_tombstones_v1';

class DriftDataRepository implements DataRepository {
  DriftDataRepository(this.db);

  final AppDatabase db;

  @override
  Stream<List<WorkoutSession>> watchSessionsInRange(String startDate, String endDate) {
    return (db.select(db.workoutSessions)
          ..where((t) =>
              t.date.isBiggerOrEqualValue(startDate) &
              t.date.isSmallerOrEqualValue(endDate) &
              t.status.equals('deleted').not())
          ..orderBy([(t) => OrderingTerm.asc(t.date)]))
        .watch();
  }

  @override
  Stream<List<WorkoutSession>> watchRecentSessions({int? limit, String? sinceDate}) {
    final query = db.select(db.workoutSessions);
    query.where((t) {
      final notDeleted = t.status.equals('deleted').not();
      return sinceDate != null
          ? (notDeleted & t.date.isBiggerOrEqualValue(sinceDate))
          : notDeleted;
    });
    query.orderBy([
      (t) => OrderingTerm.desc(t.date),
      (t) => OrderingTerm.desc(t.startedAt),
    ]);
    if (limit != null) {
      query.limit(limit);
    }
    return query.watch();
  }

  @override
  Stream<List<WorkoutSession>> watchDeletedSessions() {
    return (db.select(db.workoutSessions)
          ..where((t) => t.status.equals('deleted'))
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
        .watch();
  }

  @override
  Stream<int> watchCompletedSessionCount() {
    final countExpr = db.workoutSessions.id.count();
    final query = db.selectOnly(db.workoutSessions)
      ..addColumns([countExpr])
      ..where(db.workoutSessions.status.equals('completed'));
    return query.watchSingle().map((row) => row.read(countExpr) ?? 0);
  }

  @override
  Future<WorkoutSession?> getSessionById(String sessionId) {
    return (db.select(db.workoutSessions)..where((t) => t.id.equals(sessionId)))
        .getSingleOrNull();
  }

  @override
  Stream<WorkoutSession?> watchInProgressSession() {
    return (db.select(db.workoutSessions)
          ..where((t) => t.status.equals('in_progress'))
          ..limit(1))
        .watchSingleOrNull();
  }

  @override
  Stream<List<WorkoutBlock>> watchBlocks(String sessionId) {
    return (db.select(db.workoutBlocks)
          ..where((t) => t.sessionId.equals(sessionId))
          ..orderBy([(t) => OrderingTerm.asc(t.orderIndex)]))
        .watch();
  }

  @override
  Stream<List<LoggedSet>> watchSets(String sessionId) {
    return (db.select(db.loggedSets)
          ..where((t) => t.sessionId.equals(sessionId))
          ..orderBy([(t) => OrderingTerm.asc(t.orderIndex)]))
        .watch();
  }

  @override
  Stream<List<EquipmentProfile>> watchProfiles() {
    return (db.select(db.equipmentProfiles)
          ..orderBy([(t) => OrderingTerm.desc(t.isActive), (t) => OrderingTerm.asc(t.name)]))
        .watch();
  }

  @override
  Stream<Map<String, String>> watchAllSettings() {
    return db.select(db.userSettings).watch().map((rows) {
      return {for (final r in rows) r.key: r.valueJson};
    });
  }

  @override
  Stream<String?> watchSetting(String key) {
    return (db.select(db.userSettings)..where((t) => t.key.equals(key)))
        .watchSingleOrNull()
        .map((r) => r?.valueJson);
  }

  @override
  Future<String?> getSetting(String key) async {
    final row = await (db.select(db.userSettings)..where((t) => t.key.equals(key))).getSingleOrNull();
    return row?.valueJson;
  }

  @override
  Future<void> setSetting(String key, String valueJson) async {
    await db.into(db.userSettings).insertOnConflictUpdate(
          UserSettingsCompanion.insert(key: key, valueJson: valueJson),
        );
  }

  String _nowIso() => DateTime.now().toUtc().toIso8601String();

  @override
  Future<void> upsertSession(WorkoutSessionsCompanion session) async {
    await db.into(db.workoutSessions).insertOnConflictUpdate(
          session.copyWith(updatedAt: Value(_nowIso())),
        );
  }

  @override
  Future<void> upsertSessions(List<WorkoutSessionsCompanion> sessions) async {
    final now = _nowIso();
    await db.batch((b) {
      b.insertAllOnConflictUpdate(
        db.workoutSessions,
        sessions.map((s) => s.copyWith(updatedAt: Value(now))).toList(),
      );
    });
  }

  @override
  Future<void> rescheduleSession(String sessionId, String newDate) async {
    await (db.update(db.workoutSessions)..where((t) => t.id.equals(sessionId)))
        .write(WorkoutSessionsCompanion(
      date: Value(newDate),
      updatedAt: Value(_nowIso()),
    ));
  }

  @override
  Future<Map<String, String>> getTombstones() async {
    final raw = await getSetting(kSyncTombstonesKey);
    if (raw == null || raw.trim().isEmpty) return <String, String>{};
    try {
      final decoded = jsonDecode(raw) as Map<String, dynamic>;
      return decoded.map((k, v) => MapEntry(k, v.toString()));
    } catch (_) {
      return <String, String>{};
    }
  }

  @override
  Future<void> saveTombstones(Map<String, String> tombstones) async {
    await setSetting(kSyncTombstonesKey, jsonEncode(tombstones));
  }

  Future<void> _recordTombstones(Iterable<String> keys, [String? isoTs]) async {
    final list = keys.toList();
    if (list.isEmpty) return;
    final now = isoTs ?? _nowIso();
    final map = await getTombstones();
    for (final k in list) {
      map[k] = now;
    }
    await saveTombstones(map);
  }

  @override
  Future<void> softDeleteSession(String sessionId) async {
    await (db.update(db.workoutSessions)..where((t) => t.id.equals(sessionId)))
        .write(WorkoutSessionsCompanion(
      status: const Value('deleted'),
      updatedAt: Value(_nowIso()),
    ));
  }

  @override
  Future<void> restoreSession(String sessionId) async {
    final existing = await getSessionById(sessionId);
    if (existing == null) return;
    final restoredStatus =
        (existing.completedAt != null && existing.completedAt!.isNotEmpty)
            ? 'completed'
            : 'planned';
    await (db.update(db.workoutSessions)..where((t) => t.id.equals(sessionId)))
        .write(WorkoutSessionsCompanion(
      status: Value(restoredStatus),
      updatedAt: Value(_nowIso()),
    ));
  }

  @override
  Future<void> permanentlyDeleteSession(String sessionId) async {
    await db.transaction(() async {
      await (db.delete(db.loggedSets)..where((t) => t.sessionId.equals(sessionId))).go();
      await (db.delete(db.workoutBlocks)..where((t) => t.sessionId.equals(sessionId))).go();
      await (db.delete(db.workoutSessions)..where((t) => t.id.equals(sessionId))).go();
      await _recordTombstones(['session:$sessionId']);
    });
  }

  @override
  Future<int> purgeExpiredTrash({
    Duration retention = const Duration(days: 30),
    DateTime? now,
  }) async {
    final refNow = (now ?? DateTime.now()).toUtc();
    final cutoff = refNow.subtract(retention);
    final tombstoneCutoff = refNow.subtract(const Duration(days: 90));

    return db.transaction(() async {
      final deletedRows = await (db.select(db.workoutSessions)
            ..where((t) => t.status.equals('deleted')))
          .get();
      final tombstones = await getTombstones();
      var purged = 0;

      for (final r in deletedRows) {
        final deletedAt = DateTime.tryParse(r.updatedAt)?.toUtc();
        if (deletedAt != null && deletedAt.isBefore(cutoff)) {
          await (db.delete(db.loggedSets)..where((t) => t.sessionId.equals(r.id))).go();
          await (db.delete(db.workoutBlocks)..where((t) => t.sessionId.equals(r.id))).go();
          await (db.delete(db.workoutSessions)..where((t) => t.id.equals(r.id))).go();
          tombstones['session:${r.id}'] = refNow.toIso8601String();
          purged++;
        }
      }

      tombstones.removeWhere((_, ts) {
        final parsed = DateTime.tryParse(ts)?.toUtc();
        return parsed != null && parsed.isBefore(tombstoneCutoff);
      });
      await saveTombstones(tombstones);
      return purged;
    });
  }

  @override
  Future<void> deleteSession(String sessionId) => softDeleteSession(sessionId);

  @override
  Future<void> deletePlannedSessionsFrom(String isoDate) async {
    await db.transaction(() async {
      final rows = await (db.select(db.workoutSessions)
            ..where((t) => t.status.equals('planned') & t.date.isBiggerOrEqualValue(isoDate)))
          .get();
      for (final r in rows) {
        await (db.delete(db.loggedSets)..where((t) => t.sessionId.equals(r.id))).go();
        await (db.delete(db.workoutBlocks)..where((t) => t.sessionId.equals(r.id))).go();
        await (db.delete(db.workoutSessions)..where((t) => t.id.equals(r.id))).go();
      }
      await _recordTombstones(rows.map((r) => 'session:${r.id}'));
    });
  }

  @override
  Future<void> deletePlannedSessionsByPlan(String planId) async {
    await db.transaction(() async {
      final rows = await (db.select(db.workoutSessions)
            ..where((t) => t.status.equals('planned') & t.planId.equals(planId)))
          .get();
      for (final r in rows) {
        await (db.delete(db.loggedSets)..where((t) => t.sessionId.equals(r.id))).go();
        await (db.delete(db.workoutBlocks)..where((t) => t.sessionId.equals(r.id))).go();
        await (db.delete(db.workoutSessions)..where((t) => t.id.equals(r.id))).go();
      }
      await _recordTombstones(rows.map((r) => 'session:${r.id}'));
    });
  }

  @override
  Future<void> deleteAllPlannedSessions() async {
    await db.transaction(() async {
      final rows = await (db.select(db.workoutSessions)..where((t) => t.status.equals('planned'))).get();
      for (final r in rows) {
        await (db.delete(db.loggedSets)..where((t) => t.sessionId.equals(r.id))).go();
        await (db.delete(db.workoutBlocks)..where((t) => t.sessionId.equals(r.id))).go();
        await (db.delete(db.workoutSessions)..where((t) => t.id.equals(r.id))).go();
      }
      await _recordTombstones(rows.map((r) => 'session:${r.id}'));
    });
  }

  @override
  Future<void> upsertBlocks(List<WorkoutBlocksCompanion> blocks) async {
    await db.batch((b) {
      b.insertAllOnConflictUpdate(db.workoutBlocks, blocks);
    });
  }

  @override
  Future<void> upsertSets(List<LoggedSetsCompanion> sets) async {
    final now = _nowIso();
    await db.batch((b) {
      b.insertAllOnConflictUpdate(
        db.loggedSets,
        sets.map((s) => s.copyWith(updatedAt: Value(now))).toList(),
      );
    });
  }

  @override
  Future<void> deleteSet(String setId) async {
    await (db.delete(db.loggedSets)..where((t) => t.id.equals(setId))).go();
  }

  @override
  Future<void> deleteBlock(String blockId) async {
    await db.transaction(() async {
      await (db.delete(db.loggedSets)..where((t) => t.blockId.equals(blockId))).go();
      await (db.delete(db.workoutBlocks)..where((t) => t.id.equals(blockId))).go();
    });
  }

  @override
  Future<void> upsertProfile(EquipmentProfilesCompanion profile) async {
    await db.into(db.equipmentProfiles).insertOnConflictUpdate(profile);
  }

  @override
  Future<void> setActiveProfile(String profileId) async {
    await db.transaction(() async {
      await db.update(db.equipmentProfiles).write(const EquipmentProfilesCompanion(isActive: Value(false)));
      await (db.update(db.equipmentProfiles)..where((t) => t.id.equals(profileId)))
          .write(const EquipmentProfilesCompanion(isActive: Value(true)));
    });
  }

  @override
  Future<void> deleteProfile(String profileId) async {
    await db.transaction(() async {
      await (db.delete(db.equipmentProfiles)..where((t) => t.id.equals(profileId))).go();
      final remaining = await (db.select(db.equipmentProfiles)
            ..orderBy([(t) => OrderingTerm.desc(t.isActive), (t) => OrderingTerm.asc(t.name)]))
          .get();
      if (remaining.isNotEmpty && !remaining.any((p) => p.isActive)) {
        await (db.update(db.equipmentProfiles)..where((t) => t.id.equals(remaining.first.id)))
            .write(const EquipmentProfilesCompanion(isActive: Value(true)));
      }
      await _recordTombstones(['profile:$profileId']);
    });
  }

  @override
  Future<void> seedDefaultProfilesIfEmpty(List<BackupProfile> defaults) async {
    final existing = await db.select(db.equipmentProfiles).get();
    if (existing.isNotEmpty || defaults.isEmpty) return;
    final hasCommercial = defaults.any((p) => p.id == 'commercial-gym');
    await db.batch((b) {
      for (var i = 0; i < defaults.length; i++) {
        final p = defaults[i];
        final isActive = hasCommercial ? p.id == 'commercial-gym' : i == 0;
        b.insert(
          db.equipmentProfiles,
          EquipmentProfilesCompanion.insert(
            id: p.id,
            name: p.name,
            availableJson: Value(jsonEncode(p.available)),
            isCustom: Value(false),
            isActive: Value(isActive),
            updatedAt: Value(DateTime.now().toUtc().toIso8601String()),
          ),
        );
      }
    });
  }

  @override
  Future<BackupPayload> exportSnapshot() async {
    return db.transaction(() async {
      final sessions = await db.select(db.workoutSessions).get();
      final blocks = await db.select(db.workoutBlocks).get();
      final sets = await db.select(db.loggedSets).get();
      final profiles = await db.select(db.equipmentProfiles).get();
      final settings = await db.select(db.userSettings).get();
      final templates = await db.select(db.workoutTemplates).get();
      final metrics = await db.select(db.bodyMetrics).get();
      final meals = await db.select(db.mealLogs).get();
      final customEx = await db.select(db.customExercises).get();
      final gymSetups = await db.select(db.exerciseGymSetups).get();
      final settingsMap = {
        for (final r in settings)
          if (!SecretRedactor.isSecretSettingKey(r.key)) r.key: r.valueJson,
      };
      Map<String, String> tombstones = const {};
      final rawTomb = settingsMap[kSyncTombstonesKey];
      if (rawTomb != null && rawTomb.trim().isNotEmpty) {
        try {
          tombstones = (jsonDecode(rawTomb) as Map<String, dynamic>)
              .map((k, v) => MapEntry(k, v.toString()));
        } catch (_) {}
      }

      return BackupPayload(
        version: 3,
        exportedAt: _nowIso(),
        deviceId: settingsMap['sync_device_id_v1'],
        tombstones: tombstones,
        sessions: sessions
            .map((s) => BackupSession(
                  id: s.id,
                  date: s.date,
                  startedAt: s.startedAt,
                  completedAt: s.completedAt,
                  title: s.title,
                  source: s.source,
                  status: s.status,
                  planId: s.planId,
                  planSessionId: s.planSessionId,
                  templateId: s.templateId,
                  equipmentProfileId: s.equipmentProfileId,
                  location: s.location,
                  sessionRpe: s.sessionRpe,
                  bodyweightKg: s.bodyweightKg,
                  notes: s.notes,
                  updatedAt: s.updatedAt,
                  deviceId: s.deviceId,
                ))
            .toList(),
        blocks: blocks
            .map((b) => BackupBlock(
                  id: b.id,
                  sessionId: b.sessionId,
                  orderIndex: b.orderIndex,
                  blockType: b.blockType,
                  title: b.title,
                  timeCapSec: b.timeCapSec,
                  roundsTarget: b.roundsTarget,
                  roundsCompleted: b.roundsCompleted,
                  extraReps: b.extraReps,
                  durationSec: b.durationSec,
                  restBetweenRoundsSec: b.restBetweenRoundsSec,
                  notes: b.notes,
                ))
            .toList(),
        sets: sets
            .map((st) => BackupSet(
                  id: st.id,
                  sessionId: st.sessionId,
                  blockId: st.blockId,
                  exerciseId: st.exerciseId,
                  orderIndex: st.orderIndex,
                  setType: st.setType,
                  weightKg: st.weightKg,
                  reps: st.reps,
                  durationSec: st.durationSec,
                  distanceM: st.distanceM,
                  rir: st.rir,
                  restSec: st.restSec,
                  isComplete: st.isComplete,
                  completedAt: st.completedAt,
                  isPr: st.isPr,
                  parentSetId: st.parentSetId,
                  dropIndex: st.dropIndex,
                  notes: st.notes,
                  updatedAt: st.updatedAt,
                  deviceId: st.deviceId,
                ))
            .toList(),
        profiles: profiles
            .map((p) => BackupProfile(
                  id: p.id,
                  name: p.name,
                  available: (jsonDecode(p.availableJson) as List<dynamic>)
                      .map((e) => e.toString())
                      .toList(),
                  isCustom: p.isCustom,
                  isActive: p.isActive,
                  updatedAt: p.updatedAt,
                ))
            .toList(),
        settings: settingsMap,
        templates: templates
            .map((t) => BackupTemplate(
                  id: t.id,
                  name: t.name,
                  summary: t.summary,
                  exerciseIds: (jsonDecode(t.exerciseIdsJson) as List<dynamic>)
                      .map((e) => e.toString())
                      .toList(),
                  rawTemplateJson: t.rawTemplateJson,
                ))
            .toList(),
        bodyMetrics: metrics
            .map((m) => BackupBodyMetric(
                  id: m.id,
                  date: m.date,
                  weightKg: m.weightKg,
                  updatedAt: m.updatedAt,
                  deviceId: m.deviceId,
                ))
            .toList(),
        meals: meals
            .map((m) => BackupMeal(
                  id: m.id,
                  date: m.date,
                  name: m.name,
                  mealSlot: m.mealSlot,
                  calories: m.calories,
                  proteinG: m.proteinG,
                  carbsG: m.carbsG,
                  fatG: m.fatG,
                  updatedAt: m.updatedAt,
                  deviceId: m.deviceId,
                ))
            .toList(),
        customExercises: customEx
            .map((e) => BackupCustomExercise(
                  id: e.id,
                  name: e.name,
                  primaryMuscle: e.primaryMuscle,
                  secondaryMuscles: (jsonDecode(e.secondaryMusclesJson) as List<dynamic>)
                      .map((x) => x.toString())
                      .toList(),
                  pattern: e.pattern,
                  equipment: (jsonDecode(e.equipmentJson) as List<dynamic>)
                      .map((x) => x.toString())
                      .toList(),
                  trackingType: e.trackingType,
                  repLow: e.repLow,
                  repHigh: e.repHigh,
                  restSeconds: e.restSeconds,
                  instructions: e.instructions,
                  createdAt: e.createdAt,
                  fatigueCost: e.fatigueCost,
                  loadType: e.loadType,
                  isCompound: e.isCompound,
                  jointLoad: (jsonDecode(e.jointLoadJson) as List<dynamic>)
                      .map((x) => x.toString())
                      .toList(),
                ))
            .toList(),
        exerciseGymSetups: gymSetups
            .map((g) => BackupExerciseGymSetup(
                  exerciseId: g.exerciseId,
                  equipmentProfileId: g.equipmentProfileId,
                  setupNote: g.setupNote,
                  updatedAt: g.updatedAt,
                ))
            .toList(),
      );
    });
  }

  @override
  Future<void> importSnapshot(BackupPayload payload) =>
      _replaceSnapshot(payload, preserveDeviceLocalSettings: false);

  @override
  Future<void> applyMergedPayload(BackupPayload merged) =>
      _replaceSnapshot(merged, preserveDeviceLocalSettings: true);

  Future<void> _replaceSnapshot(
    BackupPayload payload, {
    required bool preserveDeviceLocalSettings,
  }) async {
    await db.transaction(() async {
      final localSettings = preserveDeviceLocalSettings
          ? {
              for (final r in await db.select(db.userSettings).get())
                if (SyncMergeEngine.deviceLocalSettingKeys.contains(r.key) &&
                    r.key != kSyncTombstonesKey)
                  r.key: r.valueJson,
            }
          : const <String, String>{};

      await db.delete(db.loggedSets).go();
      await db.delete(db.workoutBlocks).go();
      await db.delete(db.workoutSessions).go();
      await db.delete(db.exerciseGymSetups).go();
      await db.delete(db.equipmentProfiles).go();
      await db.delete(db.userSettings).go();
      await db.delete(db.workoutTemplates).go();
      await db.delete(db.bodyMetrics).go();
      await db.delete(db.mealLogs).go();
      await db.delete(db.customExercises).go();

      final settingsToInsert = Map<String, String>.from(payload.settings);
      if (preserveDeviceLocalSettings) {
        for (final key in SyncMergeEngine.deviceLocalSettingKeys) {
          settingsToInsert.remove(key);
        }
        settingsToInsert.addAll(localSettings);
      }
      if (payload.tombstones.isNotEmpty) {
        settingsToInsert[kSyncTombstonesKey] = jsonEncode(payload.tombstones);
      }

      // Filter child rows against parent IDs so legacy/edited backup JSONs
      // with dangling references never violate SQLite FK constraints.
      final validSessionIds = payload.sessions.map((s) => s.id).toSet();
      final validBlocks = payload.blocks
          .where((bl) => validSessionIds.contains(bl.sessionId))
          .toList();
      final validBlockIds = validBlocks.map((bl) => bl.id).toSet();
      final validSets = payload.sets
          .where((st) =>
              validSessionIds.contains(st.sessionId) &&
              validBlockIds.contains(st.blockId))
          .toList();
      final validProfileIds = payload.profiles.map((p) => p.id).toSet();
      final validGymSetups = payload.exerciseGymSetups
          .where((g) => validProfileIds.contains(g.equipmentProfileId))
          .toList();

      await db.batch((b) {
        if (payload.sessions.isNotEmpty) {
          b.insertAll(
            db.workoutSessions,
            payload.sessions.map((s) => WorkoutSessionsCompanion.insert(
                  id: s.id,
                  date: s.date,
                  startedAt: Value(s.startedAt),
                  completedAt: Value(s.completedAt),
                  title: s.title,
                  source: Value(s.source),
                  status: Value(s.status),
                  planId: Value(s.planId),
                  planSessionId: Value(s.planSessionId),
                  templateId: Value(s.templateId),
                  equipmentProfileId: Value(s.equipmentProfileId),
                  location: Value(s.location),
                  sessionRpe: Value(s.sessionRpe),
                  bodyweightKg: Value(s.bodyweightKg),
                  notes: Value(s.notes),
                  updatedAt: Value(s.updatedAt),
                  deviceId: Value(s.deviceId),
                )),
          );
        }
        if (validBlocks.isNotEmpty) {
          b.insertAll(
            db.workoutBlocks,
            validBlocks.map((bl) => WorkoutBlocksCompanion.insert(
                  id: bl.id,
                  sessionId: bl.sessionId,
                  orderIndex: bl.orderIndex,
                  blockType: Value(bl.blockType),
                  title: Value(bl.title),
                  timeCapSec: Value(bl.timeCapSec),
                  roundsTarget: Value(bl.roundsTarget),
                  roundsCompleted: Value(bl.roundsCompleted),
                  extraReps: Value(bl.extraReps),
                  durationSec: Value(bl.durationSec),
                  restBetweenRoundsSec: Value(bl.restBetweenRoundsSec),
                  notes: Value(bl.notes),
                )),
          );
        }
        if (validSets.isNotEmpty) {
          b.insertAll(
            db.loggedSets,
            validSets.map((st) => LoggedSetsCompanion.insert(
                  id: st.id,
                  sessionId: st.sessionId,
                  blockId: st.blockId,
                  exerciseId: st.exerciseId,
                  orderIndex: st.orderIndex,
                  setType: Value(st.setType),
                  weightKg: Value(st.weightKg),
                  reps: Value(st.reps),
                  durationSec: Value(st.durationSec),
                  distanceM: Value(st.distanceM),
                  rir: Value(st.rir),
                  restSec: Value(st.restSec),
                  isComplete: Value(st.isComplete),
                  completedAt: Value(st.completedAt),
                  isPr: Value(st.isPr),
                  parentSetId: Value(st.parentSetId),
                  dropIndex: Value(st.dropIndex),
                  notes: Value(st.notes),
                  updatedAt: Value(st.updatedAt),
                  deviceId: Value(st.deviceId),
                )),
          );
        }
        if (payload.profiles.isNotEmpty) {
          b.insertAll(
            db.equipmentProfiles,
            payload.profiles.map((p) => EquipmentProfilesCompanion.insert(
                  id: p.id,
                  name: p.name,
                  availableJson: Value(jsonEncode(p.available)),
                  isCustom: Value(p.isCustom),
                  isActive: Value(p.isActive),
                  updatedAt: Value(p.updatedAt),
                )),
          );
        }
        if (settingsToInsert.isNotEmpty) {
          b.insertAll(
            db.userSettings,
            settingsToInsert.entries
                .map((e) => UserSettingsCompanion.insert(key: e.key, valueJson: e.value)),
          );
        }
        if (payload.templates.isNotEmpty) {
          b.insertAll(
            db.workoutTemplates,
            payload.templates.map((t) => WorkoutTemplatesCompanion.insert(
                  id: t.id,
                  name: t.name,
                  summary: Value(t.summary),
                  exerciseIdsJson: Value(jsonEncode(t.exerciseIds)),
                  rawTemplateJson: Value(t.rawTemplateJson),
                )),
          );
        }
        if (payload.bodyMetrics.isNotEmpty) {
          b.insertAll(
            db.bodyMetrics,
            payload.bodyMetrics.map((m) => BodyMetricsCompanion.insert(
                  id: m.id,
                  date: m.date,
                  weightKg: m.weightKg,
                  updatedAt: Value(m.updatedAt),
                  deviceId: Value(m.deviceId),
                )),
          );
        }
        if (payload.meals.isNotEmpty) {
          b.insertAll(
            db.mealLogs,
            payload.meals.map((m) => MealLogsCompanion.insert(
                  id: m.id,
                  date: m.date,
                  name: m.name,
                  mealSlot: Value(m.mealSlot),
                  calories: Value(m.calories),
                  proteinG: Value(m.proteinG),
                  carbsG: Value(m.carbsG),
                  fatG: Value(m.fatG),
                  updatedAt: Value(m.updatedAt),
                  deviceId: Value(m.deviceId),
                )),
          );
        }
        if (payload.customExercises.isNotEmpty) {
          b.insertAll(
            db.customExercises,
            payload.customExercises.map((e) => CustomExercisesCompanion.insert(
                  id: e.id,
                  name: e.name,
                  primaryMuscle: e.primaryMuscle,
                  secondaryMusclesJson: Value(jsonEncode(e.secondaryMuscles)),
                  pattern: Value(e.pattern),
                  equipmentJson: Value(jsonEncode(e.equipment)),
                  trackingType: Value(e.trackingType),
                  repLow: Value(e.repLow),
                  repHigh: Value(e.repHigh),
                  restSeconds: Value(e.restSeconds),
                  instructions: Value(e.instructions),
                  createdAt: Value(e.createdAt),
                  fatigueCost: Value(e.fatigueCost),
                  loadType: Value(e.loadType),
                  isCompound: Value(e.isCompound),
                  jointLoadJson: Value(jsonEncode(e.jointLoad)),
                )),
          );
        }
        if (validGymSetups.isNotEmpty) {
          b.insertAll(
            db.exerciseGymSetups,
            validGymSetups.map((g) => ExerciseGymSetupsCompanion.insert(
                  exerciseId: g.exerciseId,
                  equipmentProfileId: g.equipmentProfileId,
                  setupNote: g.setupNote,
                  updatedAt: Value(g.updatedAt),
                )),
          );
        }
      });
    });
  }

  @override
  Future<void> mergeSnapshot(BackupPayload payload) async {
    await db.transaction(() async {
      await db.batch((b) {
        if (payload.sessions.isNotEmpty) {
          b.insertAll(
            db.workoutSessions,
            payload.sessions.map((s) => WorkoutSessionsCompanion.insert(
                  id: s.id,
                  date: s.date,
                  startedAt: Value(s.startedAt),
                  completedAt: Value(s.completedAt),
                  title: s.title,
                  source: Value(s.source),
                  status: Value(s.status),
                  planId: Value(s.planId),
                  planSessionId: Value(s.planSessionId),
                  templateId: Value(s.templateId),
                  equipmentProfileId: Value(s.equipmentProfileId),
                  location: Value(s.location),
                  sessionRpe: Value(s.sessionRpe),
                  bodyweightKg: Value(s.bodyweightKg),
                  notes: Value(s.notes),
                )),
            mode: InsertMode.insertOrIgnore,
          );
        }
        if (payload.blocks.isNotEmpty) {
          b.insertAll(
            db.workoutBlocks,
            payload.blocks.map((bl) => WorkoutBlocksCompanion.insert(
                  id: bl.id,
                  sessionId: bl.sessionId,
                  orderIndex: bl.orderIndex,
                  blockType: Value(bl.blockType),
                  title: Value(bl.title),
                  timeCapSec: Value(bl.timeCapSec),
                  roundsTarget: Value(bl.roundsTarget),
                  roundsCompleted: Value(bl.roundsCompleted),
                  extraReps: Value(bl.extraReps),
                  durationSec: Value(bl.durationSec),
                  restBetweenRoundsSec: Value(bl.restBetweenRoundsSec),
                  notes: Value(bl.notes),
                )),
            mode: InsertMode.insertOrIgnore,
          );
        }
        if (payload.sets.isNotEmpty) {
          b.insertAll(
            db.loggedSets,
            payload.sets.map((st) => LoggedSetsCompanion.insert(
                  id: st.id,
                  sessionId: st.sessionId,
                  blockId: st.blockId,
                  exerciseId: st.exerciseId,
                  orderIndex: st.orderIndex,
                  setType: Value(st.setType),
                  weightKg: Value(st.weightKg),
                  reps: Value(st.reps),
                  durationSec: Value(st.durationSec),
                  distanceM: Value(st.distanceM),
                  rir: Value(st.rir),
                  restSec: Value(st.restSec),
                  isComplete: Value(st.isComplete),
                  completedAt: Value(st.completedAt),
                  isPr: Value(st.isPr),
                  parentSetId: Value(st.parentSetId),
                  dropIndex: Value(st.dropIndex),
                  notes: Value(st.notes),
                )),
            mode: InsertMode.insertOrIgnore,
          );
        }
        if (payload.profiles.isNotEmpty) {
          b.insertAll(
            db.equipmentProfiles,
            payload.profiles.map((p) => EquipmentProfilesCompanion.insert(
                  id: p.id,
                  name: p.name,
                  availableJson: Value(jsonEncode(p.available)),
                  isCustom: Value(p.isCustom),
                  isActive: Value(p.isActive),
                  updatedAt: Value(p.updatedAt),
                )),
            mode: InsertMode.insertOrIgnore,
          );
        }
        if (payload.settings.isNotEmpty) {
          b.insertAll(
            db.userSettings,
            payload.settings.entries
                .map((e) => UserSettingsCompanion.insert(key: e.key, valueJson: e.value)),
            mode: InsertMode.insertOrIgnore,
          );
        }
        if (payload.templates.isNotEmpty) {
          b.insertAll(
            db.workoutTemplates,
            payload.templates.map((t) => WorkoutTemplatesCompanion.insert(
                  id: t.id,
                  name: t.name,
                  summary: Value(t.summary),
                  exerciseIdsJson: Value(jsonEncode(t.exerciseIds)),
                  rawTemplateJson: Value(t.rawTemplateJson),
                )),
            mode: InsertMode.insertOrIgnore,
          );
        }
        if (payload.bodyMetrics.isNotEmpty) {
          b.insertAll(
            db.bodyMetrics,
            payload.bodyMetrics.map((m) => BodyMetricsCompanion.insert(
                  id: m.id,
                  date: m.date,
                  weightKg: m.weightKg,
                )),
            mode: InsertMode.insertOrIgnore,
          );
        }
        if (payload.meals.isNotEmpty) {
          b.insertAll(
            db.mealLogs,
            payload.meals.map((m) => MealLogsCompanion.insert(
                  id: m.id,
                  date: m.date,
                  name: m.name,
                  mealSlot: Value(m.mealSlot),
                  calories: Value(m.calories),
                  proteinG: Value(m.proteinG),
                  carbsG: Value(m.carbsG),
                  fatG: Value(m.fatG),
                )),
            mode: InsertMode.insertOrIgnore,
          );
        }
        if (payload.customExercises.isNotEmpty) {
          b.insertAll(
            db.customExercises,
            payload.customExercises.map((e) => CustomExercisesCompanion.insert(
                  id: e.id,
                  name: e.name,
                  primaryMuscle: e.primaryMuscle,
                  secondaryMusclesJson: Value(jsonEncode(e.secondaryMuscles)),
                  pattern: Value(e.pattern),
                  equipmentJson: Value(jsonEncode(e.equipment)),
                  trackingType: Value(e.trackingType),
                  repLow: Value(e.repLow),
                  repHigh: Value(e.repHigh),
                  restSeconds: Value(e.restSeconds),
                  instructions: Value(e.instructions),
                  createdAt: Value(e.createdAt),
                  fatigueCost: Value(e.fatigueCost),
                  loadType: Value(e.loadType),
                  isCompound: Value(e.isCompound),
                  jointLoadJson: Value(jsonEncode(e.jointLoad)),
                )),
            mode: InsertMode.insertOrIgnore,
          );
        }
        if (payload.exerciseGymSetups.isNotEmpty) {
          b.insertAll(
            db.exerciseGymSetups,
            payload.exerciseGymSetups.map((g) => ExerciseGymSetupsCompanion.insert(
                  exerciseId: g.exerciseId,
                  equipmentProfileId: g.equipmentProfileId,
                  setupNote: g.setupNote,
                  updatedAt: Value(g.updatedAt),
                )),
            mode: InsertMode.insertOrIgnore,
          );
        }
      });
    });
  }

  @override
  Stream<List<CustomExercise>> watchCustomExercises() {
    return (db.select(db.customExercises)
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .watch();
  }

  @override
  Future<void> upsertCustomExercise(CustomExercisesCompanion entry) async {
    await db.into(db.customExercises).insertOnConflictUpdate(entry);
  }

  @override
  Future<void> deleteCustomExercise(String id) async {
    await db.transaction(() async {
      await (db.delete(db.customExercises)..where((t) => t.id.equals(id))).go();
      await _recordTombstones(['custom_ex:$id']);
    });
  }

  @override
  Stream<List<ExerciseGymSetup>> watchExerciseGymSetups(String equipmentProfileId) {
    return (db.select(db.exerciseGymSetups)
          ..where((t) => t.equipmentProfileId.equals(equipmentProfileId)))
        .watch();
  }

  @override
  Future<void> upsertExerciseGymSetup(ExerciseGymSetupsCompanion setup) async {
    await db.into(db.exerciseGymSetups).insertOnConflictUpdate(
          setup.copyWith(updatedAt: Value(_nowIso())),
        );
  }

  @override
  Future<void> deleteExerciseGymSetup(String exerciseId, String equipmentProfileId) async {
    await (db.delete(db.exerciseGymSetups)
          ..where((t) =>
              t.exerciseId.equals(exerciseId) &
              t.equipmentProfileId.equals(equipmentProfileId)))
        .go();
  }

  @override
  Future<List<CompletedSetWithDate>> getPriorSetsForExercise(
    String exerciseId, {
    String? excludeSessionId,
    int limit = 60,
  }) async {
    final query = db.select(db.loggedSets).join([
      innerJoin(
        db.workoutSessions,
        db.workoutSessions.id.equalsExp(db.loggedSets.sessionId),
      ),
    ])
      ..where(
        db.loggedSets.exerciseId.equals(exerciseId) &
            db.loggedSets.isComplete.equals(1) &
            db.workoutSessions.status.equals('completed') &
            (excludeSessionId != null
                ? db.workoutSessions.id.equals(excludeSessionId).not()
                : const Constant(true)),
      )
      ..orderBy([
        OrderingTerm.desc(db.workoutSessions.date),
        OrderingTerm.asc(db.loggedSets.orderIndex),
      ])
      ..limit(limit);

    final rows = await query.get();
    return rows.map((row) {
      final s = row.readTable(db.loggedSets);
      final sess = row.readTable(db.workoutSessions);
      return CompletedSetWithDate(
        set: s,
        sessionDate: sess.date,
        sessionTitle: sess.title,
      );
    }).toList();
  }

  @override
  Stream<List<CompletedSetWithDate>> watchCompletedSetsWithDate({
    String? sinceDate,
    String? untilDate,
  }) {
    Expression<bool> predicate =
        db.loggedSets.isComplete.equals(1) &
            db.workoutSessions.status.equals('deleted').not();
    if (sinceDate != null) {
      predicate = predicate & db.workoutSessions.date.isBiggerOrEqualValue(sinceDate);
    }
    if (untilDate != null) {
      predicate = predicate & db.workoutSessions.date.isSmallerOrEqualValue(untilDate);
    }
    final query = db.select(db.loggedSets).join([
      innerJoin(
        db.workoutSessions,
        db.workoutSessions.id.equalsExp(db.loggedSets.sessionId),
      ),
    ])
      ..where(predicate)
      ..orderBy([
        OrderingTerm.asc(db.workoutSessions.date),
        OrderingTerm.asc(db.loggedSets.orderIndex),
      ]);

    return query.watch().map((rows) {
      return rows.map((row) {
        final s = row.readTable(db.loggedSets);
        final sess = row.readTable(db.workoutSessions);
        return CompletedSetWithDate(
          set: s,
          sessionDate: sess.date,
          sessionTitle: sess.title,
        );
      }).toList();
    });
  }

  @override
  Future<List<CompletedSetWithDate>> getCompletedSetsForExercises(
    Set<String> exerciseIds, {
    String? excludeSessionId,
  }) async {
    if (exerciseIds.isEmpty) return const [];
    Expression<bool> predicate =
        db.loggedSets.exerciseId.isIn(exerciseIds) &
            db.loggedSets.isComplete.equals(1) &
            db.workoutSessions.status.equals('deleted').not();
    if (excludeSessionId != null) {
      predicate = predicate & db.workoutSessions.id.equals(excludeSessionId).not();
    }
    final query = db.select(db.loggedSets).join([
      innerJoin(
        db.workoutSessions,
        db.workoutSessions.id.equalsExp(db.loggedSets.sessionId),
      ),
    ])
      ..where(predicate)
      ..orderBy([
        OrderingTerm.asc(db.workoutSessions.date),
        OrderingTerm.asc(db.loggedSets.orderIndex),
      ]);

    final rows = await query.get();
    return rows.map((row) {
      final s = row.readTable(db.loggedSets);
      final sess = row.readTable(db.workoutSessions);
      return CompletedSetWithDate(
        set: s,
        sessionDate: sess.date,
        sessionTitle: sess.title,
      );
    }).toList();
  }

  @override
  Stream<List<WorkoutTemplate>> watchTemplates() {
    return (db.select(db.workoutTemplates)
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .watch();
  }

  @override
  Future<void> upsertTemplate(WorkoutTemplatesCompanion template) async {
    await db.into(db.workoutTemplates).insertOnConflictUpdate(template);
  }

  @override
  Future<void> deleteTemplate(String id) async {
    await db.transaction(() async {
      await (db.delete(db.workoutTemplates)..where((t) => t.id.equals(id))).go();
      await _recordTombstones(['template:$id']);
    });
  }

  @override
  Stream<List<BodyMetric>> watchBodyMetrics() {
    return (db.select(db.bodyMetrics)
          ..orderBy([(t) => OrderingTerm.asc(t.date)]))
        .watch();
  }

  @override
  Future<void> upsertBodyMetric(BodyMetricsCompanion metric) async {
    await db.into(db.bodyMetrics).insertOnConflictUpdate(
          metric.copyWith(updatedAt: Value(_nowIso())),
        );
  }

  @override
  Future<void> deleteBodyMetric(String id) async {
    await db.transaction(() async {
      await (db.delete(db.bodyMetrics)..where((t) => t.id.equals(id))).go();
      await _recordTombstones(['metric:$id']);
    });
  }

  @override
  Stream<List<MealLog>> watchMealsByDate(String isoDate) {
    return (db.select(db.mealLogs)
          ..where((t) => t.date.equals(isoDate))
          ..orderBy([(t) => OrderingTerm.asc(t.name)]))
        .watch();
  }

  @override
  Stream<List<MealLog>> watchRecentMeals({int limit = 50}) {
    return (db.select(db.mealLogs)
          ..orderBy([(t) => OrderingTerm.desc(t.date)])
          ..limit(limit))
        .watch();
  }

  @override
  Future<void> upsertMeal(MealLogsCompanion meal) async {
    await db.into(db.mealLogs).insertOnConflictUpdate(
          meal.copyWith(updatedAt: Value(_nowIso())),
        );
  }

  @override
  Future<void> deleteMeal(String id) async {
    await db.transaction(() async {
      await (db.delete(db.mealLogs)..where((t) => t.id.equals(id))).go();
      await _recordTombstones(['meal:$id']);
    });
  }
}
