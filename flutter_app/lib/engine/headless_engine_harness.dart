import '../data/assets/exercise_def.dart';
import '../data/models/backup_payload.dart';
import 'engine_defs.dart';
import 'engine_models.dart';
import 'planner_engine.dart';
import 'plate_inventory.dart';
import 'progression_engine.dart';
import 'session_export_engine.dart';
import 'sync_merge_engine.dart';
import 'workout_logic.dart';

/// Pure-Dart JSON-in / JSON-out engine dispatcher (`#265`).
///
/// Zero Flutter or Drift imports so `ft-cli harness` (`#279`), scripts, and
/// external QA pipelines can drive the core engines deterministically.
abstract final class HeadlessEngineHarness {
  static const int schemaVersion = 1;

  static Map<String, dynamic> execute(
    Map<String, dynamic> request,
    EngineDefs defs,
  ) {
    final command = (request['command'] ?? '').toString().trim();
    final rawParams = request['params'];
    final params = rawParams is Map<String, dynamic>
        ? rawParams
        : (rawParams is Map
            ? rawParams.map((k, v) => MapEntry(k.toString(), v))
            : const <String, dynamic>{});

    if (command.isEmpty) {
      return _error('', 'Missing required "command" field.');
    }

    try {
      final data = switch (command) {
        'plan.generate' => _planGenerate(params, defs),
        'plan.daily_wod' => _planDailyWod(params, defs),
        'plates.solve' => _platesSolve(params),
        'progression.prescribe' => _progressionPrescribe(params, defs),
        'fatigue.audit' => _fatigueAudit(params, defs),
        'export.session' => _exportSession(params, defs),
        'sync.merge' => _syncMerge(params),
        _ => throw ArgumentError('Unknown command: "$command"'),
      };
      return <String, dynamic>{
        'ok': true,
        'schemaVersion': schemaVersion,
        'command': command,
        'data': data,
      };
    } catch (e) {
      return _error(command, e.toString());
    }
  }

  static Map<String, dynamic> _error(String command, String message) => {
        'ok': false,
        'schemaVersion': schemaVersion,
        'command': command,
        'error': message,
      };

  static Map<String, dynamic> _planGenerate(
    Map<String, dynamic> p,
    EngineDefs defs,
  ) {
    final availEquipRaw = p['availableEquipment'];
    final availEquip = availEquipRaw is List
        ? availEquipRaw.map((e) => e.toString()).toSet()
        : null;
    final avoidRaw = p['avoidJoints'];
    final avoidJoints =
        avoidRaw is List ? avoidRaw.map((e) => e.toString()).toSet() : <String>{};
    final daysRaw = p['availableDays'];
    final availDays = daysRaw is List && daysRaw.isNotEmpty
        ? daysRaw.map((e) => e.toString()).toList()
        : const ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'];
    final knownRaw = p['known1RmKg'];
    final known1RmKg = knownRaw is Map
        ? knownRaw.map((k, v) => MapEntry(k.toString(), (v as num).toDouble()))
        : const <String, double>{};

    final req = PlanRequest(
      styleId: (p['styleId'] as String?) ?? 'hypertrophy',
      equipmentProfileId:
          (p['equipmentProfileId'] as String?) ?? 'commercial-gym',
      availableEquipment: availEquip,
      splitId: p['splitId'] as String?,
      daysPerWeek: (p['daysPerWeek'] as num?)?.toInt() ?? 4,
      blockWeeks: (p['blockWeeks'] as num?)?.toInt() ?? 4,
      skillLevel: (p['skillLevel'] as num?)?.toInt() ?? 2,
      avoidJoints: avoidJoints,
      availableDays: availDays,
      liftVariance: (p['liftVariance'] as num?)?.toInt() ?? 50,
      seed: (p['seed'] as num?)?.toInt() ?? 1337,
      enableMesocycleRamp: (p['enableMesocycleRamp'] as bool?) ?? true,
      lockWeekExercises: (p['lockWeekExercises'] as bool?) ?? true,
      startWithDeload: (p['startWithDeload'] as bool?) ?? false,
      known1RmKg: known1RmKg,
      weightUnit: (p['weightUnit'] as String?) ?? 'lb',
      plateIncrement: (p['plateIncrement'] as num?)?.toDouble() ?? 5.0,
      targetSessionMinutes: (p['targetSessionMinutes'] as num?)?.toInt(),
    );

    final program = PlannerEngine.generate(req, defs);
    return serializeProgram(program);
  }

  static Map<String, dynamic> _planDailyWod(
    Map<String, dynamic> p,
    EngineDefs defs,
  ) {
    final availEquipRaw = p['availableEquipment'];
    final availEquip = availEquipRaw is List
        ? availEquipRaw.map((e) => e.toString()).toSet()
        : null;
    final avoidRaw = p['avoidJoints'];
    final avoidJoints =
        avoidRaw is List ? avoidRaw.map((e) => e.toString()).toSet() : <String>{};

    final (session, desc) = PlannerEngine.generateDailyWod(
      track: (p['track'] as String?) ?? 'hiit',
      sessionMinutes: (p['sessionMinutes'] as num?)?.toInt() ?? 30,
      benchmarkId: (p['benchmarkId'] as String?) ?? 'daily',
      equipmentProfileId:
          (p['equipmentProfileId'] as String?) ?? 'commercial-gym',
      availableEquipment: availEquip,
      skillLevel: (p['skillLevel'] as num?)?.toInt() ?? 2,
      seed: (p['seed'] as num?)?.toInt() ?? 42,
      defs: defs,
      avoidJoints: avoidJoints,
    );
    return {
      'session': serializeSession(session),
      'description': desc,
    };
  }

  static Map<String, dynamic> _platesSolve(Map<String, dynamic> p) {
    final target = (p['targetWeight'] as num?)?.toDouble();
    if (target == null) {
      throw ArgumentError('Missing required numeric "targetWeight".');
    }
    final unit = (p['unit'] as String?) ?? 'lb';
    final invRaw = p['inventory'];
    final inv = invRaw is Map
        ? GymPlateInventory.fromJson(
            invRaw.map((k, v) => MapEntry(k.toString(), v)),
          )
        : GymPlateInventory(isUnlimited: true);
    final bar = (p['barWeight'] as num?)?.toDouble() ??
        (unit == 'kg' ? inv.barWeightKg : inv.barWeightLb);
    final includeWarmup = (p['includeWarmupRamp'] as bool?) ?? false;

    final solved = PlateInventoryEngine.solveLoad(
      targetWeight: target,
      barWeight: bar,
      inventory: inv,
      unit: unit,
    );
    final out = <String, dynamic>{
      'achievable': solved.achievable,
      'targetWeight': solved.targetWeight,
      'resolvedWeight': solved.resolvedWeight,
      'barWeight': bar,
      'unit': unit,
      'formatted': solved.formatted,
      if (solved.note != null) 'note': solved.note,
      'perSide': [
        for (final pc in solved.perSide)
          {'plate': pc.plate, 'count': pc.count},
      ],
    };
    if (includeWarmup) {
      final ramp = PlateInventoryEngine.buildMinimalWarmupRamp(
        workingWeight: target,
        barWeight: bar,
        inventory: inv,
        unit: unit,
      );
      out['warmupRamp'] = [
        for (final st in ramp)
          {
            'weight': st.weight,
            'reps': st.reps,
            'restSec': st.restSec,
            'deltaLabel': st.deltaLabel,
            'platesRemoved': st.platesRemoved,
            'platesAdded': st.platesAdded,
            'perSide': [
              for (final pc in st.perSide)
                {'plate': pc.plate, 'count': pc.count},
            ],
          },
      ];
    }
    return out;
  }

  static Map<String, dynamic> _progressionPrescribe(
    Map<String, dynamic> p,
    EngineDefs defs,
  ) {
    final exId = (p['exerciseId'] as String?)?.trim() ?? '';
    if (exId.isEmpty) {
      throw ArgumentError('Missing required "exerciseId".');
    }
    final exercise = defs.exercises.cast<ExerciseDef?>().firstWhere(
          (e) => e?.id == exId,
          orElse: () => null,
        ) ??
        ExerciseDef(id: exId, name: exId);

    final histRaw = p['history'] as List<dynamic>? ?? const [];
    final history = <ExerciseSessionSnapshot>[];
    for (final raw in histRaw) {
      if (raw is! Map) continue;
      final m = raw.map((k, v) => MapEntry(k.toString(), v));
      final w = (m['topWeightKg'] ?? m['weightKg'] as num?) is num
          ? ((m['topWeightKg'] ?? m['weightKg']) as num).toDouble()
          : 0.0;
      final reps = ((m['minReps'] ?? m['reps']) as num?)?.toInt() ?? 0;
      final avgReps = ((m['avgReps'] ?? m['reps']) as num?)?.toDouble() ?? reps.toDouble();
      final rir = ((m['avgRir'] ?? m['rir']) as num?)?.toDouble() ?? 2.0;
      final e1rm = (m['bestE1rmKg'] as num?)?.toDouble() ??
          WorkoutLogic.estimate1RmKg(w, reps, rir: rir);
      history.add(
        ExerciseSessionSnapshot(
          date: (m['date'] as String?) ?? '',
          topWeightKg: w,
          minReps: reps,
          avgReps: avgReps,
          avgRir: rir,
          bestE1rmKg: e1rm,
        ),
      );
    }

    final rx = ProgressionEngine.prescribeNext(
      exercise: exercise,
      history: history,
      repMin: (p['repMin'] as num?)?.toInt() ?? 6,
      repMax: (p['repMax'] as num?)?.toInt() ?? 10,
      targetRir: (p['targetRir'] as num?)?.toDouble() ?? 2.0,
      unit: (p['unit'] as String?) ?? 'lb',
      customStep: (p['customStep'] as num?)?.toDouble(),
      defaultPlateIncrement:
          (p['defaultPlateIncrement'] as num?)?.toDouble() ?? 5.0,
      known1RmKg: (p['known1RmKg'] as num?)?.toDouble(),
      isDeload: (p['isDeload'] as bool?) ?? false,
    );
    return {
      'exerciseId': rx.exerciseId,
      'action': rx.action.name,
      'targetWeightKg': rx.targetWeightKg,
      'targetReps': rx.targetReps,
      'targetRir': rx.targetRir,
      'rationale': rx.rationale,
    };
  }

  static Map<String, dynamic> _fatigueAudit(
    Map<String, dynamic> p,
    EngineDefs defs,
  ) {
    final backupRaw = p['backup'];
    if (backupRaw is! Map) {
      throw ArgumentError('Missing required "backup" payload map.');
    }
    final payload = BackupPayload.fromJson(
      backupRaw.map((k, v) => MapEntry(k.toString(), v)),
    );
    final refDateStr = (p['asOfDate'] as String?) ?? _latestSessionDate(payload);
    final refDate = DateTime.tryParse(refDateStr) ?? DateTime.now().toUtc();
    final cutoff = refDate.subtract(const Duration(days: 6));
    final cutoffIso = _isoDate(cutoff);

    final exById = <String, ExerciseDef>{
      for (final e in defs.exercises) e.id: e,
    };
    final sessionDates = <String, String>{
      for (final s in payload.sessions)
        if (s.status == 'completed') s.id: s.date,
    };

    final muscleSets = <String, double>{};
    var totalFatiguePts = 0.0;
    var completedWorkingSets = 0;

    for (final st in payload.sets) {
      if (st.isComplete != 1 || st.setType == 'warmup') continue;
      final date = sessionDates[st.sessionId];
      if (date == null || date.compareTo(cutoffIso) < 0) continue;
      completedWorkingSets++;
      final ex = exById[st.exerciseId];
      if (ex != null) {
        final rirMult = _rirMultiplier(st.rir);
        totalFatiguePts += ex.fatigueCost * rirMult;
        for (final m in ex.primaryMuscles) {
          muscleSets[m] = (muscleSets[m] ?? 0.0) + 1.0;
        }
        for (final m in ex.secondaryMuscles) {
          muscleSets[m] = (muscleSets[m] ?? 0.0) + 0.5;
        }
      }
    }

    final landmarks = <String, VolumeLandmarkDef>{...defs.landmarks};
    final overridesRaw = p['landmarkOverrides'];
    if (overridesRaw is Map) {
      for (final e in overridesRaw.entries) {
        if (e.value is Map) {
          landmarks[e.key.toString()] = VolumeLandmarkDef.fromJson(
            (e.value as Map).map((k, v) => MapEntry(k.toString(), v)),
          );
        }
      }
    }

    final overMrv = <String>[];
    final nearMrv = <String>[];
    final muscles = muscleSets.entries.map((e) {
      final lm = landmarks[e.key];
      final status = lm == null
          ? 'unknown'
          : (e.value > lm.mrv
              ? 'over_mrv'
              : (e.value >= lm.mav
                  ? 'near_mrv'
                  : (e.value >= lm.mev ? 'productive' : 'below_mev')));
      if (status == 'over_mrv') overMrv.add(e.key);
      if (status == 'near_mrv') nearMrv.add(e.key);
      return {
        'muscle': e.key,
        'weeklySets': double.parse(e.value.toStringAsFixed(2)),
        'status': status,
        if (lm != null) 'mev': lm.mev,
        if (lm != null) 'mav': lm.mav,
        if (lm != null) 'mrv': lm.mrv,
      };
    }).toList()
      ..sort((a, b) =>
          (b['weeklySets'] as double).compareTo(a['weeklySets'] as double));

    return {
      'windowStart': cutoffIso,
      'windowEnd': _isoDate(refDate),
      'completedWorkingSets': completedWorkingSets,
      'totalFatiguePoints': double.parse(totalFatiguePts.toStringAsFixed(2)),
      'overMrvMuscles': overMrv..sort(),
      'nearMrvMuscles': nearMrv..sort(),
      'muscles': muscles,
    };
  }

  static Map<String, dynamic> _exportSession(
    Map<String, dynamic> p,
    EngineDefs defs,
  ) {
    final backupRaw = p['backup'];
    if (backupRaw is! Map) {
      throw ArgumentError('Missing required "backup" payload map.');
    }
    final payload = BackupPayload.fromJson(
      backupRaw.map((k, v) => MapEntry(k.toString(), v)),
    );
    final format = (p['format'] as String?) ?? 'csv';
    final opts = ExportOptions(
      weightUnit: (p['weightUnit'] as String?) ?? 'lb',
      distanceUnit: (p['distanceUnit'] as String?) ?? 'mi',
      includeWarmups: (p['includeWarmups'] as bool?) ?? true,
    );
    final sinceDate = p['sinceDate'] as String?;
    final exportables = exportableSessionsFromBackup(
      payload,
      defs,
      sinceDate: sinceDate,
    );

    return switch (format) {
      'csv' => {
          'format': 'csv',
          'sessionCount': exportables.length,
          'content': SessionExportEngine.toCsv(exportables, options: opts),
        },
      'obsidian' => {
          'format': 'obsidian',
          'sessionCount': exportables.length,
          'content': SessionExportEngine.toCombinedObsidianMarkdown(
            exportables,
            options: opts,
          ),
        },
      'obsidian_bundle' => {
          'format': 'obsidian_bundle',
          'sessionCount': exportables.length,
          'files': SessionExportEngine.toObsidianBundle(
            exportables,
            options: opts,
          ),
        },
      _ => throw ArgumentError('Unsupported export format: "$format"'),
    };
  }

  static Map<String, dynamic> _syncMerge(Map<String, dynamic> p) {
    final localRaw = p['local'];
    final remoteRaw = p['remote'];
    if (localRaw is! Map || remoteRaw is! Map) {
      throw ArgumentError('Missing required "local" or "remote" backup maps.');
    }
    final local = BackupPayload.fromJson(
      localRaw.map((k, v) => MapEntry(k.toString(), v)),
    );
    final remote = BackupPayload.fromJson(
      remoteRaw.map((k, v) => MapEntry(k.toString(), v)),
    );
    final res = SyncMergeEngine.merge(local: local, remotes: [remote]);
    return {
      'localChanged': res.localChanged,
      'sessionsAdded': res.sessionsAdded,
      'sessionsUpdated': res.sessionsUpdated,
      'sessionsDeleted': res.sessionsDeleted,
      'mealsMerged': res.mealsMerged,
      'metricsMerged': res.metricsMerged,
      'profilesMerged': res.profilesMerged,
      'templatesMerged': res.templatesMerged,
      'merged': res.merged.toJson(),
    };
  }

  /// Pure-Dart conversion from [BackupPayload] to [ExportableSession] list.
  static List<ExportableSession> exportableSessionsFromBackup(
    BackupPayload payload,
    EngineDefs defs, {
    String? sinceDate,
    bool completedOnly = true,
  }) {
    final exNames = <String, String>{
      for (final e in defs.exercises) e.id: e.name,
      for (final c in payload.customExercises) c.id: c.name,
    };
    final exMuscles = <String, String>{
      for (final e in defs.exercises)
        if (e.primaryMuscles.isNotEmpty) e.id: e.primaryMuscles.first,
      for (final c in payload.customExercises)
        if (c.primaryMuscle.isNotEmpty) c.id: c.primaryMuscle,
    };
    final blocksBySession = <String, List<BackupBlock>>{};
    for (final b in payload.blocks) {
      blocksBySession.putIfAbsent(b.sessionId, () => <BackupBlock>[]).add(b);
    }
    final setsByBlock = <String, List<BackupSet>>{};
    for (final st in payload.sets) {
      setsByBlock.putIfAbsent(st.blockId, () => <BackupSet>[]).add(st);
    }

    final sessions = payload.sessions.where((s) {
      if (completedOnly && s.status != 'completed') return false;
      if (s.status == 'deleted') return false;
      if (sinceDate != null && s.date.compareTo(sinceDate) < 0) return false;
      return true;
    }).toList();

    return sessions
        .map(
          (s) => ExportableSession(
            id: s.id,
            date: s.date,
            title: s.title,
            status: s.status,
            location: s.location,
            startedAt: s.startedAt,
            completedAt: s.completedAt,
            sessionRpe: s.sessionRpe,
            bodyweightKg: s.bodyweightKg,
            notes: s.notes,
            exerciseNames: exNames,
            exercisePrimaryMuscles: exMuscles,
            blocks: (blocksBySession[s.id] ?? const <BackupBlock>[])
                .map(
                  (b) => ExportableBlock(
                    orderIndex: b.orderIndex,
                    blockType: b.blockType,
                    title: b.title,
                    timeCapSec: b.timeCapSec,
                    roundsTarget: b.roundsTarget,
                    roundsCompleted: b.roundsCompleted,
                    extraReps: b.extraReps,
                    durationSec: b.durationSec,
                    sets: (setsByBlock[b.id] ?? const <BackupSet>[])
                        .map(
                          (st) => ExportableSet(
                            orderIndex: st.orderIndex,
                            exerciseId: st.exerciseId,
                            setType: st.setType,
                            weightKg: st.weightKg,
                            reps: st.reps,
                            durationSec: st.durationSec,
                            distanceM: st.distanceM,
                            rir: st.rir,
                            isComplete: st.isComplete == 1,
                            isPr: st.isPr == 1,
                            notes: st.notes,
                          ),
                        )
                        .toList(),
                  ),
                )
                .toList(),
          ),
        )
        .toList();
  }

  static Map<String, dynamic> serializeProgram(GeneratedProgram prog) => {
        'styleId': prog.styleId,
        'styleName': prog.styleName,
        'splitId': prog.splitId,
        'splitName': prog.splitName,
        'weeks': [
          for (final w in prog.weeks)
            {
              'week': w.week,
              'isDeload': w.isDeload,
              'phaseLabel': w.phaseLabel,
              'targetVolumeRatio': w.targetVolumeRatio,
              'sessions': [for (final s in w.sessions) serializeSession(s)],
              'volume': {
                for (final e in w.volume.entries)
                  e.key: {
                    'muscle': e.value.muscle,
                    'direct': e.value.direct,
                    'indirect': e.value.indirect,
                    'total': e.value.total,
                    'verdict': e.value.verdict,
                  },
              },
              'volumeConcerns': [
                for (final c in w.volumeConcerns)
                  {
                    'muscle': c.muscle,
                    'total': c.total,
                    'verdict': c.verdict,
                  },
              ],
            },
        ],
      };

  static Map<String, dynamic> serializeSession(GeneratedSession s) => {
        'dayLabel': s.dayLabel,
        if (s.estimatedMinutes != null) 'estimatedMinutes': s.estimatedMinutes,
        'blocks': [
          for (final b in s.blocks)
            {
              'blockType': b.blockType,
              if (b.title != null) 'title': b.title,
              if (b.timeCapSec != null) 'timeCapSec': b.timeCapSec,
              if (b.roundsTarget != null) 'roundsTarget': b.roundsTarget,
              'items': [
                for (final it in b.items)
                  {
                    'exerciseId': it.exerciseId,
                    'exerciseName': it.exerciseName,
                    'trackingType': it.trackingType,
                    'setCount': it.setCount,
                    if (it.reps != null) 'reps': it.reps,
                    if (it.durationSec != null) 'durationSec': it.durationSec,
                    'restSec': it.restSec,
                    'rir': it.rir,
                    if (it.intensityPct != null) 'intensityPct': it.intensityPct,
                    if (it.isAmrap) 'isAmrap': it.isAmrap,
                    if (it.targetWeightKg != null)
                      'targetWeightKg': it.targetWeightKg,
                    if (it.progressionNote != null)
                      'progressionNote': it.progressionNote,
                  },
              ],
            },
        ],
      };

  static double _rirMultiplier(double? rir) {
    if (rir == null) return 1.00;
    if (rir <= 0.5) return 1.20;
    if (rir <= 1.5) return 1.10;
    if (rir <= 2.5) return 1.00;
    return 0.85;
  }

  static String _latestSessionDate(BackupPayload payload) {
    var latest = '';
    for (final s in payload.sessions) {
      if (s.status == 'completed' && s.date.compareTo(latest) > 0) {
        latest = s.date;
      }
    }
    return latest.isNotEmpty ? latest : _isoDate(DateTime.now().toUtc());
  }

  static String _isoDate(DateTime dt) =>
      '${dt.year.toString().padLeft(4, '0')}-'
      '${dt.month.toString().padLeft(2, '0')}-'
      '${dt.day.toString().padLeft(2, '0')}';
}
