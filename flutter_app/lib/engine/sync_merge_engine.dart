import '../data/models/backup_payload.dart';

/// Deterministic pure-Dart Last-Write-Wins + tombstone merge engine for
/// folder-based cross-device sync (`#245`, `#247`).
class SyncMergeResult {
  final BackupPayload merged;
  final int sessionsAdded;
  final int sessionsUpdated;
  final int sessionsDeleted;
  final int mealsMerged;
  final int metricsMerged;
  final int profilesMerged;
  final int templatesMerged;
  final bool localChanged;

  const SyncMergeResult({
    required this.merged,
    required this.sessionsAdded,
    required this.sessionsUpdated,
    required this.sessionsDeleted,
    required this.mealsMerged,
    required this.metricsMerged,
    required this.profilesMerged,
    required this.templatesMerged,
    required this.localChanged,
  });
}

class SyncMergeEngine {
  /// Settings keys that belong strictly to the current device and must never
  /// be overwritten by remote peer files.
  static const Set<String> deviceLocalSettingKeys = {
    'sync_device_id_v1',
    'sync_folder_uri_v1',
    'sync_folder_label_v1',
    'sync_enabled_v1',
    'sync_last_status_v1',
    'auto_backup_enabled',
    'auto_backup_folder_uri',
    'auto_backup_folder_label',
    'auto_backup_last_date',
    'auto_backup_last_run_at',
    'auto_backup_last_error',
    'active_rest_timer_v1',
    'active_wod_timer_v1',
    'sync_tombstones_v1',
  };

  /// Returns true when `(candidateTs, candidateDev)` strictly beats
  /// `(currentTs, currentDev)` under UTC ISO-8601 LWW with deterministic
  /// `deviceId` tie-breaking.
  static bool _isNewer(
    String candidateTs,
    String? candidateDev,
    String currentTs,
    String? currentDev,
  ) {
    final cmp = candidateTs.compareTo(currentTs);
    if (cmp != 0) return cmp > 0;
    if (candidateTs.isNotEmpty) {
      return (candidateDev ?? '').compareTo(currentDev ?? '') > 0;
    }
    return false;
  }

  static SyncMergeResult merge({
    required BackupPayload local,
    required List<BackupPayload> remotes,
  }) {
    if (remotes.isEmpty) {
      return SyncMergeResult(
        merged: local,
        sessionsAdded: 0,
        sessionsUpdated: 0,
        sessionsDeleted: 0,
        mealsMerged: 0,
        metricsMerged: 0,
        profilesMerged: 0,
        templatesMerged: 0,
        localChanged: false,
      );
    }

    var localChanged = false;

    // 1. Tombstones: union across local + remotes, keeping latest timestamp.
    final tombstones = Map<String, String>.from(local.tombstones);
    for (final remote in remotes) {
      for (final entry in remote.tombstones.entries) {
        final prev = tombstones[entry.key];
        if (prev == null || entry.value.compareTo(prev) > 0) {
          tombstones[entry.key] = entry.value;
          localChanged = true;
        }
      }
    }

    // 2. Sessions (+ atomic blocks & sets from the winning payload).
    final localSessionsById = {for (final s in local.sessions) s.id: s};
    final winningSessions =
        <String, (BackupSession session, String? payloadDev, BackupPayload source)>{};
    for (final s in local.sessions) {
      winningSessions[s.id] = (s, s.deviceId ?? local.deviceId, local);
    }
    for (final remote in remotes) {
      for (final s in remote.sessions) {
        final dev = s.deviceId ?? remote.deviceId;
        final current = winningSessions[s.id];
        if (current == null ||
            _isNewer(s.updatedAt, dev, current.$1.updatedAt, current.$2)) {
          winningSessions[s.id] = (s, dev, remote);
        }
      }
    }

    var sessionsAdded = 0;
    var sessionsUpdated = 0;
    var sessionsDeleted = 0;
    final mergedSessions = <BackupSession>[];
    final mergedBlocks = <BackupBlock>[];
    final mergedSets = <BackupSet>[];

    final sortedSessionIds = winningSessions.keys.toList()..sort();
    for (final id in sortedSessionIds) {
      final (winner, _, sourcePayload) = winningSessions[id]!;
      final tombTs = tombstones['session:$id'];
      if (tombTs != null && tombTs.compareTo(winner.updatedAt) >= 0) {
        if (localSessionsById.containsKey(id)) {
          sessionsDeleted++;
          localChanged = true;
        }
        continue;
      }

      mergedSessions.add(winner);
      mergedBlocks.addAll(sourcePayload.blocks.where((b) => b.sessionId == id));
      mergedSets.addAll(sourcePayload.sets.where((st) => st.sessionId == id));

      final prevLocal = localSessionsById[id];
      if (prevLocal == null) {
        sessionsAdded++;
        localChanged = true;
      } else if (!identical(sourcePayload, local)) {
        if (winner.status == 'deleted' && prevLocal.status != 'deleted') {
          sessionsDeleted++;
        } else {
          sessionsUpdated++;
        }
        localChanged = true;
      }
    }

    // 3. Meals (per-ID LWW + tombstone).
    final localMealsById = {for (final m in local.meals) m.id: m};
    final winningMeals = <String, (BackupMeal meal, String? dev, bool isLocal)>{
      for (final m in local.meals) m.id: (m, m.deviceId ?? local.deviceId, true),
    };
    for (final remote in remotes) {
      for (final m in remote.meals) {
        final dev = m.deviceId ?? remote.deviceId;
        final current = winningMeals[m.id];
        if (current == null ||
            _isNewer(m.updatedAt, dev, current.$1.updatedAt, current.$2)) {
          winningMeals[m.id] = (m, dev, false);
        }
      }
    }
    var mealsMerged = 0;
    final mergedMeals = <BackupMeal>[];
    for (final id in winningMeals.keys.toList()..sort()) {
      final (meal, _, isLocal) = winningMeals[id]!;
      final tombTs = tombstones['meal:$id'];
      if (tombTs != null && tombTs.compareTo(meal.updatedAt) >= 0) {
        if (localMealsById.containsKey(id)) {
          mealsMerged++;
          localChanged = true;
        }
        continue;
      }
      mergedMeals.add(meal);
      if (!isLocal) {
        mealsMerged++;
        localChanged = true;
      }
    }

    // 4. Body Metrics (per-ID LWW + tombstone).
    final localMetricsById = {for (final m in local.bodyMetrics) m.id: m};
    final winningMetrics = <String, (BackupBodyMetric metric, String? dev, bool isLocal)>{
      for (final m in local.bodyMetrics) m.id: (m, m.deviceId ?? local.deviceId, true),
    };
    for (final remote in remotes) {
      for (final m in remote.bodyMetrics) {
        final dev = m.deviceId ?? remote.deviceId;
        final current = winningMetrics[m.id];
        if (current == null ||
            _isNewer(m.updatedAt, dev, current.$1.updatedAt, current.$2)) {
          winningMetrics[m.id] = (m, dev, false);
        }
      }
    }
    var metricsMerged = 0;
    final mergedMetrics = <BackupBodyMetric>[];
    for (final id in winningMetrics.keys.toList()..sort()) {
      final (metric, _, isLocal) = winningMetrics[id]!;
      final tombTs = tombstones['metric:$id'];
      if (tombTs != null && tombTs.compareTo(metric.updatedAt) >= 0) {
        if (localMetricsById.containsKey(id)) {
          metricsMerged++;
          localChanged = true;
        }
        continue;
      }
      mergedMetrics.add(metric);
      if (!isLocal) {
        metricsMerged++;
        localChanged = true;
      }
    }

    // 5. Equipment Profiles (per-ID LWW + tombstone, exactly 1 active).
    final localProfilesById = {for (final p in local.profiles) p.id: p};
    final localActiveId = local.profiles
        .where((p) => p.isActive)
        .map((p) => p.id)
        .firstOrNull;
    final winningProfiles = <String, (BackupProfile profile, String? dev, bool isLocal)>{
      for (final p in local.profiles) p.id: (p, local.deviceId, true),
    };
    for (final remote in remotes) {
      for (final p in remote.profiles) {
        final current = winningProfiles[p.id];
        if (current == null ||
            _isNewer(p.updatedAt, remote.deviceId, current.$1.updatedAt, current.$2)) {
          winningProfiles[p.id] = (p, remote.deviceId, false);
        }
      }
    }
    var profilesMerged = 0;
    final rawProfiles = <BackupProfile>[];
    for (final id in winningProfiles.keys.toList()..sort()) {
      final (profile, _, isLocal) = winningProfiles[id]!;
      final tombTs = tombstones['profile:$id'];
      if (tombTs != null && tombTs.compareTo(profile.updatedAt) >= 0) {
        if (localProfilesById.containsKey(id)) {
          profilesMerged++;
          localChanged = true;
        }
        continue;
      }
      rawProfiles.add(profile);
      if (!isLocal) {
        profilesMerged++;
        localChanged = true;
      }
    }
    final activeId = (localActiveId != null && rawProfiles.any((p) => p.id == localActiveId))
        ? localActiveId
        : (rawProfiles.isNotEmpty ? rawProfiles.first.id : null);
    final mergedProfiles = [
      for (final p in rawProfiles)
        BackupProfile(
          id: p.id,
          name: p.name,
          available: p.available,
          isCustom: p.isCustom,
          isActive: p.id == activeId,
          updatedAt: p.updatedAt,
        ),
    ];

    // 6. Exercise Gym Setups (composite key exerciseId::equipmentProfileId).
    final validProfileIds = mergedProfiles.map((p) => p.id).toSet();
    final winningSetups = <String, (BackupExerciseGymSetup setup, String? dev, bool isLocal)>{
      for (final g in local.exerciseGymSetups)
        '${g.exerciseId}::${g.equipmentProfileId}': (g, local.deviceId, true),
    };
    for (final remote in remotes) {
      for (final g in remote.exerciseGymSetups) {
        final key = '${g.exerciseId}::${g.equipmentProfileId}';
        final current = winningSetups[key];
        if (current == null ||
            _isNewer(g.updatedAt, remote.deviceId, current.$1.updatedAt, current.$2)) {
          winningSetups[key] = (g, remote.deviceId, false);
        }
      }
    }
    final mergedSetups = <BackupExerciseGymSetup>[];
    for (final key in winningSetups.keys.toList()..sort()) {
      final (setup, _, isLocal) = winningSetups[key]!;
      if (!validProfileIds.contains(setup.equipmentProfileId)) continue;
      mergedSetups.add(setup);
      if (!isLocal) localChanged = true;
    }

    // 7. Templates (prefer non-empty rawTemplateJson, respect tombstones).
    final localTemplatesById = {for (final t in local.templates) t.id: t};
    final winningTemplates = <String, (BackupTemplate tpl, bool isLocal)>{
      for (final t in local.templates) t.id: (t, true),
    };
    for (final remote in remotes) {
      for (final t in remote.templates) {
        final current = winningTemplates[t.id];
        if (current == null) {
          winningTemplates[t.id] = (t, false);
        } else {
          final curHasRaw = (current.$1.rawTemplateJson ?? '').trim().isNotEmpty;
          final candHasRaw = (t.rawTemplateJson ?? '').trim().isNotEmpty;
          if (!curHasRaw && candHasRaw) {
            winningTemplates[t.id] = (t, false);
          }
        }
      }
    }
    var templatesMerged = 0;
    final mergedTemplates = <BackupTemplate>[];
    for (final id in winningTemplates.keys.toList()..sort()) {
      final (tpl, isLocal) = winningTemplates[id]!;
      if (tombstones.containsKey('template:$id')) {
        if (localTemplatesById.containsKey(id)) {
          templatesMerged++;
          localChanged = true;
        }
        continue;
      }
      mergedTemplates.add(tpl);
      if (!isLocal) {
        templatesMerged++;
        localChanged = true;
      }
    }

    // 8. Custom Exercises (per-ID newer createdAt, respect tombstones).
    final localCustomById = {for (final c in local.customExercises) c.id: c};
    final winningCustom = <String, (BackupCustomExercise ex, String? dev, bool isLocal)>{
      for (final c in local.customExercises) c.id: (c, local.deviceId, true),
    };
    for (final remote in remotes) {
      for (final c in remote.customExercises) {
        final current = winningCustom[c.id];
        if (current == null ||
            _isNewer(c.createdAt, remote.deviceId, current.$1.createdAt, current.$2)) {
          winningCustom[c.id] = (c, remote.deviceId, false);
        }
      }
    }
    final mergedCustom = <BackupCustomExercise>[];
    for (final id in winningCustom.keys.toList()..sort()) {
      final (ex, _, isLocal) = winningCustom[id]!;
      final tombTs = tombstones['custom_ex:$id'];
      if (tombTs != null && tombTs.compareTo(ex.createdAt) >= 0) {
        if (localCustomById.containsKey(id)) localChanged = true;
        continue;
      }
      mergedCustom.add(ex);
      if (!isLocal) localChanged = true;
    }

    // 9. Shared UserSettings (keep local device-local keys untouched).
    final mergedSettings = Map<String, String>.from(local.settings);
    final sortedRemotes = List<BackupPayload>.from(remotes)
      ..sort((a, b) => a.exportedAt.compareTo(b.exportedAt));
    for (final remote in sortedRemotes) {
      if (remote.exportedAt.compareTo(local.exportedAt) <= 0) continue;
      for (final entry in remote.settings.entries) {
        if (deviceLocalSettingKeys.contains(entry.key)) continue;
        if (mergedSettings[entry.key] != entry.value) {
          mergedSettings[entry.key] = entry.value;
          localChanged = true;
        }
      }
    }

    return SyncMergeResult(
      merged: BackupPayload(
        version: 3,
        exportedAt: DateTime.now().toUtc().toIso8601String(),
        deviceId: local.deviceId,
        tombstones: tombstones,
        sessions: mergedSessions,
        blocks: mergedBlocks,
        sets: mergedSets,
        profiles: mergedProfiles,
        settings: mergedSettings,
        templates: mergedTemplates,
        bodyMetrics: mergedMetrics,
        meals: mergedMeals,
        customExercises: mergedCustom,
        exerciseGymSetups: mergedSetups,
      ),
      sessionsAdded: sessionsAdded,
      sessionsUpdated: sessionsUpdated,
      sessionsDeleted: sessionsDeleted,
      mealsMerged: mealsMerged,
      metricsMerged: metricsMerged,
      profilesMerged: profilesMerged,
      templatesMerged: templatesMerged,
      localChanged: localChanged,
    );
  }
}
