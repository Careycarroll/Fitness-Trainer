import 'dart:math' as math;

import '../data/assets/exercise_def.dart';
import 'engine_defs.dart';
import 'engine_models.dart';
import 'progression_engine.dart';
import 'seeded_rng.dart';
import 'time_crunch_engine.dart';

class PlannerEngine {
  static const Map<String, Set<String>> _positionTransitions = {
    'standing': {'standing', 'hinge', 'kneeling', 'plank'},
    'hinge': {'standing', 'hinge', 'plank', 'all_fours', 'kneeling'},
    'plank': {'plank', 'prone', 'all_fours', 'hinge', 'side_lying'},
    'prone': {'prone', 'all_fours', 'plank', 'side_lying', 'hinge', 'kneeling'},
    'all_fours': {'all_fours', 'kneeling', 'plank', 'prone', 'seated', 'supine'},
    'kneeling': {'kneeling', 'all_fours', 'standing', 'seated', 'side_lying'},
    'seated': {'seated', 'supine', 'all_fours', 'kneeling', 'side_lying'},
    'side_lying': {'side_lying', 'supine', 'prone', 'all_fours'},
    'supine': {'supine', 'seated', 'side_lying', 'all_fours'},
  };

  static bool _canTransition(String? fromPos, String? toPos) {
    if (fromPos == null || toPos == null) return true;
    return _positionTransitions[fromPos]?.contains(toPos) ?? false;
  }

  static SplitDef chooseSplit(
    List<SplitDef> splits,
    int daysPerWeek,
    StyleDef style,
  ) {
    final filtered = switch (style.domain) {
      'time' => splits.where((s) => s.id.startsWith('conditioning')).toList(),
      'mobility' => splits.where((s) => s.id.startsWith('mobility')).toList(),
      _ => splits
          .where((s) =>
              !s.id.startsWith('conditioning') && !s.id.startsWith('mobility'))
          .toList(),
    };
    final pool = filtered.isNotEmpty ? filtered : splits;

    final preferred = style.preferredSplits
        .map((id) => pool.cast<SplitDef?>().firstWhere((s) => s?.id == id, orElse: () => null))
        .whereType<SplitDef>()
        .toList();

    for (final s in preferred) {
      if (s.daysPerWeek == daysPerWeek) return s;
    }
    for (final s in pool) {
      if (s.daysPerWeek == daysPerWeek) return s;
    }
    final list = preferred.isNotEmpty ? preferred : pool;
    list.sort((a, b) =>
        (a.daysPerWeek - daysPerWeek).abs().compareTo((b.daysPerWeek - daysPerWeek).abs()));
    return list.isNotEmpty ? list.first : splits.first;
  }

  static GeneratedProgram generate(PlanRequest request, EngineDefs defs) {
    final style = defs.styles.firstWhere(
      (s) => s.id == request.styleId,
      orElse: () => defs.styles.first,
    );
    final availableEquip = request.availableEquipment ??
        defs.equipmentProfiles
            .firstWhere(
              (p) => p.id == request.equipmentProfileId,
              orElse: () => defs.equipmentProfiles.first,
            )
            .available
            .toSet();

    final split = request.splitId != null
        ? defs.splits.firstWhere(
            (s) => s.id == request.splitId,
            orElse: () => chooseSplit(defs.splits, request.daysPerWeek, style),
          )
        : chooseSplit(defs.splits, request.daysPerWeek, style);

    final effectiveEquip = {...availableEquip, 'bodyweight'};
    final primaryAnchorPool = style.primaryLifts.values.expand((v) => v).toSet();
    final domainCatalog = defs.exercises.where((ex) {
      if (!ex.selectable) return false;
      if (ex.skill > request.skillLevel && !primaryAnchorPool.contains(ex.id)) {
        return false;
      }
      if (ex.jointLoad.any(request.avoidJoints.contains)) return false;
      if (!ex.equipment.every(effectiveEquip.contains)) return false;
      return switch (style.domain) {
        'load' => ex.scoring == 'load' || ex.scoring == 'both',
        'mobility' => ex.scoring == 'mobility',
        _ => ex.scoring == 'time' || ex.scoring == 'both',
      };
    }).toList();

    final exMap = {for (final e in defs.exercises) e.id: e};
    final dayNames = request.availableDays.isNotEmpty
        ? request.availableDays
        : const ['mon', 'tue', 'thu', 'fri'];
    final weekCount = request.blockWeeks.clamp(1, 12);

    final mergedLandmarks = <String, VolumeLandmarkDef>{
      ...defs.landmarks,
      ...?request.landmarkOverrides,
    };

    final accumIndices = <int>[];
    final deloadIndices = <int>{};
    if (request.startWithDeload && weekCount >= 2) {
      deloadIndices.add(0);
      for (var i = 1; i < weekCount; i++) {
        accumIndices.add(i);
      }
    } else {
      for (var i = 0; i < weekCount; i++) {
        if (weekCount >= 4 && i == weekCount - 1) {
          deloadIndices.add(i);
        } else {
          accumIndices.add(i);
        }
      }
    }

    final weeks = <GeneratedWeek>[];
    for (var wIdx = 0; wIdx < weekCount; wIdx++) {
      final isDeload = deloadIndices.contains(wIdx);
      final accumPos = accumIndices.indexOf(wIdx);
      final rampProgress = isDeload
          ? 0.0
          : (accumIndices.length <= 1
              ? 0.5
              : (accumPos / (accumIndices.length - 1)).clamp(0.0, 1.0));
      final phaseLabel = isDeload
          ? 'Deload'
          : (rampProgress <= 0.25
              ? 'MEV Base'
              : (rampProgress < 0.75 ? 'Build (MAV)' : 'Peak (Near MRV)'));
      final usedInWeek = <String>{};
      final usedPrimaryAnchorsInWeek = <String>{};
      final primaryAnchorByPattern = <String, String>{};
      final anchorSlotByPattern = <String, int>{};
      if (style.domain == 'load' && style.primaryLifts.isNotEmpty) {
        final domainIds = {for (final e in domainCatalog) e.id};
        // First pass: register patterns that lead a day (pIdx == 0)
        for (final day in split.days) {
          if (day.patterns.isEmpty) continue;
          final primaryPattern = day.patterns.first;
          if (primaryAnchorByPattern.containsKey(primaryPattern)) continue;
          final anchorList = style.primaryLifts[primaryPattern];
          if (anchorList == null || anchorList.isEmpty) continue;
          final chosenAnchor = anchorList
              .cast<String?>()
              .firstWhere((id) => domainIds.contains(id), orElse: () => null);
          if (chosenAnchor != null) {
            primaryAnchorByPattern[primaryPattern] = chosenAnchor;
            anchorSlotByPattern[primaryPattern] = 0;
          }
        }
        // Second pass: for splits where a competition pattern only appears at pIdx > 0
        // (e.g., push_h on full-body-3 / full-body-2, or hinge/push_h on full-body-1)
        for (final entry in style.primaryLifts.entries) {
          final pattern = entry.key;
          if (primaryAnchorByPattern.containsKey(pattern)) continue;
          if (entry.value.isEmpty) continue;
          int? earliestSlot;
          for (final day in split.days) {
            final idx = day.patterns.indexOf(pattern);
            if (idx >= 0 && (earliestSlot == null || idx < earliestSlot)) {
              earliestSlot = idx;
            }
          }
          if (earliestSlot == null) continue;
          final chosenAnchor = entry.value
              .cast<String?>()
              .firstWhere((id) => domainIds.contains(id), orElse: () => null);
          if (chosenAnchor != null) {
            primaryAnchorByPattern[pattern] = chosenAnchor;
            anchorSlotByPattern[pattern] = earliestSlot;
          }
        }
      }
      final weeklyMuscleSets = <String, double>{};
      final sessions = <GeneratedSession>[];

      for (var dIdx = 0; dIdx < split.days.length; dIdx++) {
        final day = split.days[dIdx];
        final rngSeed = (request.lockWeekExercises && style.domain == 'load')
            ? request.seed + dIdx * 7
            : request.seed + wIdx * 31 + dIdx * 7;
        final rng = SeededRng(rngSeed);
        final rawDay = dayNames[dIdx % dayNames.length];
        final weekday = rawDay.isEmpty
            ? rawDay
            : '${rawDay[0].toUpperCase()}${rawDay.substring(1)}';
        final labeledDay = day.copyWith(label: '$weekday · ${day.label}');

        final sess = switch (style.domain) {
          'time' => _buildTimeSession(labeledDay, style, domainCatalog, usedInWeek, rng),
          'mobility' => _buildMobilitySession(
              labeledDay, style, domainCatalog, defs.mobilityFlows, request.seed, dIdx),
          _ => _buildLoadSession(
              labeledDay,
              style,
              domainCatalog,
              usedInWeek,
              weeklyMuscleSets,
              mergedLandmarks,
              accumPos < 0 ? 0 : accumPos,
              isDeload,
              request.liftVariance,
              rng,
              skillLevel: request.skillLevel,
              enableMesocycleRamp: request.enableMesocycleRamp,
              rampProgress: rampProgress,
              known1RmKg: request.known1RmKg,
              weightUnit: request.weightUnit,
              plateIncrement: request.plateIncrement,
              primaryAnchorByPattern: primaryAnchorByPattern,
              anchorSlotByPattern: anchorSlotByPattern,
              usedPrimaryAnchorsInWeek: usedPrimaryAnchorsInWeek,
            ),
        };
        if (style.domain == 'load' && request.targetSessionMinutes != null) {
          final compressed = TimeCrunchEngine.compressSession(
            sess,
            exMap,
            targetMinutes: request.targetSessionMinutes!,
          );
          sessions.add(compressed.session);
        } else if (style.domain == 'load') {
          sessions.add(GeneratedSession(
            dayLabel: sess.dayLabel,
            blocks: sess.blocks,
            estimatedMinutes: TimeCrunchEngine.estimateSessionMinutes(sess, exMap),
          ));
        } else {
          sessions.add(sess);
        }
      }

      final volume = style.domain == 'load'
          ? computeWeeklyVolume(sessions, exMap, mergedLandmarks)
          : const <String, MuscleVolumeReport>{};
      final concerns = volumeConcerns(volume);
      weeks.add(GeneratedWeek(
        week: wIdx + 1,
        isDeload: isDeload,
        sessions: sessions,
        volume: volume,
        volumeConcerns: concerns,
        phaseLabel: phaseLabel,
        targetVolumeRatio: rampProgress,
      ));
    }

    return GeneratedProgram(
      styleId: style.id,
      styleName: style.name,
      splitId: split.id,
      splitName: split.name,
      weeks: weeks,
    );
  }

  static GeneratedSession _buildLoadSession(
    SplitDayDef day,
    StyleDef style,
    List<ExerciseDef> catalog,
    Set<String> usedInWeek,
    Map<String, double> weeklyMuscleSets,
    Map<String, VolumeLandmarkDef> landmarks,
    int weekIdx,
    bool isDeload,
    int liftVariance,
    SeededRng rng, {
    int skillLevel = 2,
    bool enableMesocycleRamp = true,
    double rampProgress = 0.0,
    Map<String, double> known1RmKg = const {},
    String weightUnit = 'lb',
    double plateIncrement = 5.0,
    Map<String, String> primaryAnchorByPattern = const {},
    Map<String, int> anchorSlotByPattern = const {},
    Set<String>? usedPrimaryAnchorsInWeek,
  }) {
    var fatigueUsed = 0;
    final blocks = <GeneratedBlock>[];
    final usedInSession = <String>{};
    final repMin = style.repRange?.min ?? 6;
    final repMax = style.repRange?.max ?? 12;
    final baseSets = style.setsPerMainLift != null
        ? (style.setsPerMainLift!.min + style.setsPerMainLift!.max) ~/ 2
        : 3;
    final baseIntensity = style.intensityBand != null
        ? (((style.intensityBand!.min + style.intensityBand!.max) / 2.0) * 100).round()
        : 75;

    for (var pIdx = 0; pIdx < day.patterns.length; pIdx++) {
      if (fatigueUsed >= style.fatigueBudget) break;
      final pattern = day.patterns[pIdx];
      final emphasis = style.patternEmphasis[pattern] ?? 0.5;
      if (emphasis <= 0.0) continue;

      final targetSlot = anchorSlotByPattern[pattern];
      final isAnchorTargetSlot = targetSlot != null && pIdx == targetSlot;

      final reservedAnchors = usedPrimaryAnchorsInWeek != null
          ? primaryAnchorByPattern.values
              .where((id) => !usedPrimaryAnchorsInWeek.contains(id))
              .toSet()
          : const <String>{};

      int scoreCandidate(ExerciseDef ex) {
        final compoundBonus = (ex.isCompound && pIdx < 2) ? 2 : 0;
        final sessionRepeatPenalty = usedInSession.contains(ex.id) ? 10 : 0;
        final repeatPenalty = usedInWeek.contains(ex.id) ? 3 : 0;
        final reservedAnchorPenalty =
            (!isAnchorTargetSlot && reservedAnchors.contains(ex.id)) ? 20 : 0;
        final mrvPrimaryHit = ex.primaryMuscles.any((m) {
          final lm = landmarks[m];
          return lm != null && (weeklyMuscleSets[m] ?? 0.0) >= lm.mrv;
        });
        final mrvSecondaryHit = ex.secondaryMuscles.any((m) {
          final lm = landmarks[m];
          return lm != null && (weeklyMuscleSets[m] ?? 0.0) >= lm.mrv;
        });
        final mrvPenalty = (mrvPrimaryHit ? 5 : 0) + (mrvSecondaryHit ? 2 : 0);
        return compoundBonus -
            sessionRepeatPenalty -
            repeatPenalty -
            reservedAnchorPenalty -
            mrvPenalty;
      }

      // Non-pinned slots still strictly obey requested skillLevel.
      final skillEligible = catalog
          .where((ex) => ex.pattern == pattern && ex.skill <= skillLevel)
          .toList();
      final patternPool = skillEligible.isNotEmpty
          ? skillEligible
          : catalog.where((ex) => ex.pattern == pattern).toList();
      final fresh = patternPool
          .where((ex) => !usedInSession.contains(ex.id))
          .toList();
      final candidates = (fresh.isNotEmpty ? fresh : patternPool)
        ..sort((a, b) => scoreCandidate(b).compareTo(scoreCandidate(a)));

      final int poolSize;
      if (liftVariance <= 15) {
        poolSize = 1;
      } else if (liftVariance >= 85) {
        poolSize = 12;
      } else {
        poolSize = ((liftVariance / 100.0) * 8.0).round().clamp(2, 10);
      }

      final anchorId = isAnchorTargetSlot ? primaryAnchorByPattern[pattern] : null;
      final shouldPinAnchor = anchorId != null &&
          !usedInSession.contains(anchorId) &&
          (usedPrimaryAnchorsInWeek == null ||
              !usedPrimaryAnchorsInWeek.contains(anchorId));
      final pinned = shouldPinAnchor
          ? catalog
              .cast<ExerciseDef?>()
              .firstWhere((ex) => ex?.id == anchorId, orElse: () => null)
          : null;
      final chosen = pinned ?? rng.pick(candidates.take(poolSize).toList());
      if (chosen == null) continue;
      if (pinned != null && usedPrimaryAnchorsInWeek != null) {
        usedPrimaryAnchorsInWeek.add(pinned.id);
      }

      final isMain = pinned != null || (pIdx < 2 && chosen.isCompound);
      final rawSets = isMain
          ? baseSets
          : math.max(2, (baseSets * (1.0 - style.accessoryRatio * 0.4)).round());
      var setCount = isDeload ? math.max(2, (rawSets * 0.65).round()) : rawSets;

      // Guard MRV across both primary (1.0x) and secondary (0.5x) muscles
      double? minHeadroom;
      for (final m in chosen.primaryMuscles) {
        final lm = landmarks[m];
        if (lm == null) continue;
        final h = lm.mrv - (weeklyMuscleSets[m] ?? 0.0);
        if (minHeadroom == null || h < minHeadroom) minHeadroom = h;
      }
      for (final m in chosen.secondaryMuscles) {
        final lm = landmarks[m];
        if (lm == null) continue;
        final h = (lm.mrv - (weeklyMuscleSets[m] ?? 0.0)) * 2.0;
        if (minHeadroom == null || h < minHeadroom) minHeadroom = h;
      }
      if (minHeadroom != null && minHeadroom <= 0.0 && !isMain && blocks.isNotEmpty) {
        continue;
      }
      if (minHeadroom != null && setCount > minHeadroom.floor()) {
        setCount = math.max(isMain ? 2 : 1, minHeadroom.floor());
      }

      usedInSession.add(chosen.id);
      usedInWeek.add(chosen.id);
      fatigueUsed += chosen.fatigueCost;
      for (final m in chosen.primaryMuscles) {
        if (m != 'systemic') {
          weeklyMuscleSets[m] = (weeklyMuscleSets[m] ?? 0.0) + setCount;
        }
      }
      for (final m in chosen.secondaryMuscles) {
        if (m != 'systemic') {
          weeklyMuscleSets[m] = (weeklyMuscleSets[m] ?? 0.0) + setCount * 0.5;
        }
      }

      final int reps;
      final int rir;
      final int intensity;
      if (pinned != null && skillLevel <= 1) {
        // Beginner competition lifts: prioritize form with lighter %1RM, higher RIR, top of rep range.
        reps = repMax;
        rir = isDeload
            ? 4
            : math.min(3, math.max(2, chosen.defaultRIR + 1 - (weekIdx ~/ 2)));
        intensity = (baseIntensity - 10).clamp(65, 80);
      } else if (pinned != null && skillLevel == 2) {
        // Intermediate competition lifts: balanced form + progressive load.
        reps = repMin + ((repMax - repMin) * 2 ~/ 3);
        rir = isDeload
            ? math.min(4, chosen.defaultRIR + 2)
            : math.max(1, chosen.defaultRIR - (weekIdx ~/ 2));
        intensity = (baseIntensity - 4).clamp(70, 88);
      } else {
        reps = isMain ? repMin + ((repMax - repMin) ~/ 3) : (repMin + repMax) ~/ 2;
        rir = isDeload
            ? math.min(4, chosen.defaultRIR + 2)
            : math.max(1, chosen.defaultRIR - (weekIdx ~/ 2));
        intensity = baseIntensity;
      }
      final rest = isMain
          ? (style.restSeconds?.main ?? chosen.restSeconds)
          : (style.restSeconds?.accessory ?? chosen.restSeconds);

      if (enableMesocycleRamp && !isDeload) {
        final bonus = (rampProgress * (isMain ? 2 : 1)).round();
        var rampedSets = setCount + bonus;
        if (minHeadroom != null) {
          rampedSets = math.min(rampedSets, math.max(isMain ? 2 : 1, minHeadroom.floor()));
        }
        setCount = rampedSets;
      }

      final baseRx = ProgressionEngine.prescribeNext(
        exercise: chosen,
        history: const [],
        repMin: repMin,
        repMax: repMax,
        targetRir: chosen.defaultRIR.toDouble(),
        unit: weightUnit,
        defaultPlateIncrement: plateIncrement,
        known1RmKg: known1RmKg[chosen.id],
        isDeload: false,
      );
      final weekRx = ProgressionEngine.projectWeekSpec(
        exercise: chosen,
        baseSpec: baseRx,
        weekIndex: weekIdx,
        repMin: repMin,
        repMax: repMax,
        baseRir: chosen.defaultRIR.toDouble(),
        unit: weightUnit,
        defaultPlateIncrement: plateIncrement,
        isDeload: isDeload,
      );

      blocks.add(
        GeneratedBlock(
          blockType: 'straight',
          items: [
            GeneratedSetSpec(
              exerciseId: chosen.id,
              exerciseName: chosen.name,
              trackingType: chosen.trackingType,
              setCount: setCount,
              reps: chosen.trackingType == 'time' ? null : reps,
              durationSec: chosen.trackingType == 'time' ? 45 : null,
              restSec: rest,
              rir: rir,
              intensityPct: isMain ? intensity : null,
              targetWeightKg: weekRx.targetWeightKg,
              progressionNote: weekRx.targetWeightKg != null ? weekRx.rationale : null,
            ),
          ],
        ),
      );
    }

    return GeneratedSession(dayLabel: day.label, blocks: blocks);
  }

  static GeneratedSession _buildTimeSession(
    SplitDayDef day,
    StyleDef style,
    List<ExerciseDef> catalog,
    Set<String> usedInWeek,
    SeededRng rng,
  ) {
    final items = <GeneratedSetSpec>[];
    final wr = style.workRest ?? const WorkRestSpec();
    for (final pattern in day.patterns.take(4)) {
      var pool = catalog
          .where((ex) => ex.pattern == pattern && !usedInWeek.contains(ex.id))
          .toList();
      if (pool.isEmpty) {
        pool = catalog.where((ex) => ex.pattern == pattern).toList();
      }
      final chosen = rng.pick(pool.take(5).toList());
      if (chosen == null) continue;
      usedInWeek.add(chosen.id);
      items.add(
        GeneratedSetSpec(
          exerciseId: chosen.id,
          exerciseName: chosen.name,
          trackingType: 'time',
          setCount: wr.rounds,
          durationSec: wr.workSeconds,
          restSec: wr.restSeconds,
          rir: 2,
        ),
      );
    }
    return GeneratedSession(
      dayLabel: day.label,
      blocks: [
        GeneratedBlock(
          blockType: 'circuit',
          title: style.name,
          roundsTarget: wr.rounds,
          items: items,
        ),
      ],
    );
  }

  static GeneratedSession _buildMobilitySession(
    SplitDayDef day,
    StyleDef style,
    List<ExerciseDef> catalog,
    List<MobilityFlowDef> mobilityFlows,
    int seed,
    int dayIdx,
  ) {
    final exMap = {for (final e in catalog) e.id: e};
    final matchingFlows = mobilityFlows
        .where((f) => f.styles.isEmpty || f.styles.contains(style.id))
        .toList();

    if (matchingFlows.isNotEmpty) {
      final flow = matchingFlows[(seed.abs() + dayIdx) % matchingFlows.length];
      final items = flow.poses
          .map((pose) {
            final ex = exMap[pose.exerciseId];
            if (ex == null) return null;
            return GeneratedSetSpec(
              exerciseId: ex.id,
              exerciseName: ex.name,
              trackingType: 'time',
              setCount: 1,
              durationSec: pose.holdSeconds ?? 30,
              restSec: 5,
              rir: 0,
            );
          })
          .whereType<GeneratedSetSpec>()
          .toList();

      if (items.isNotEmpty) {
        return GeneratedSession(
          dayLabel: '${day.label} · ${flow.name}',
          blocks: [
            GeneratedBlock(
              blockType: 'flow',
              title: flow.name,
              items: items,
            ),
          ],
        );
      }
    }

    // Fallback: position-transitioned mobility sequence
    final rng = SeededRng(seed + dayIdx * 13);
    final chosen = <ExerciseDef>[];
    String? curPos;
    final used = <String>{};
    for (var i = 0; i < 6; i++) {
      var pool = catalog
          .where((ex) => !used.contains(ex.id) && _canTransition(curPos, ex.position))
          .toList();
      if (pool.isEmpty) {
        pool = catalog.where((ex) => !used.contains(ex.id)).toList();
      }
      final pick = rng.pick(pool);
      if (pick == null) break;
      chosen.add(pick);
      used.add(pick.id);
      curPos = pick.position;
    }

    return GeneratedSession(
      dayLabel: day.label,
      blocks: [
        GeneratedBlock(
          blockType: 'flow',
          title: style.name,
          items: chosen
              .map((ex) => GeneratedSetSpec(
                    exerciseId: ex.id,
                    exerciseName: ex.name,
                    trackingType: 'time',
                    setCount: 1,
                    durationSec: 30,
                    restSec: 5,
                    rir: 0,
                  ))
              .toList(),
        ),
      ],
    );
  }

  static Map<String, MuscleVolumeReport> computeWeeklyVolume(
    List<GeneratedSession> sessions,
    Map<String, ExerciseDef> exMap,
    Map<String, VolumeLandmarkDef> landmarks,
  ) {
    final direct = <String, int>{};
    final indirect = <String, int>{};

    for (final s in sessions) {
      for (final b in s.blocks) {
        for (final item in b.items) {
          final ex = exMap[item.exerciseId];
          if (ex == null) continue;
          for (final m in ex.primaryMuscles) {
            if (m == 'systemic') continue;
            direct[m] = (direct[m] ?? 0) + item.setCount;
          }
          for (final m in ex.secondaryMuscles) {
            if (m == 'systemic') continue;
            indirect[m] = (indirect[m] ?? 0) + item.setCount;
          }
        }
      }
    }

    final allMuscles = <String>{...direct.keys, ...indirect.keys, ...landmarks.keys};
    final result = <String, MuscleVolumeReport>{};
    for (final m in allMuscles) {
      final d = direct[m] ?? 0;
      final ind = indirect[m] ?? 0;
      final total = d + ind * 0.5;
      final lm = landmarks[m];
      final String verdict;
      if (total <= 0.0) {
        verdict = 'untrained';
      } else if (lm == null) {
        verdict = 'productive';
      } else if (total < lm.mv) {
        verdict = 'under-mv';
      } else if (total < lm.mev) {
        verdict = 'maintenance';
      } else if (total <= lm.mav) {
        verdict = 'productive';
      } else if (total <= lm.mrv) {
        verdict = 'above-mav';
      } else {
        verdict = 'over-mrv';
      }
      result[m] = MuscleVolumeReport(
        muscle: m,
        direct: d,
        indirect: ind,
        total: total,
        landmark: lm,
        verdict: verdict,
      );
    }
    return result;
  }

  static List<MuscleVolumeReport> volumeConcerns(
    Map<String, MuscleVolumeReport> volume,
  ) =>
      volume.values
          .where((r) =>
              r.verdict == 'over-mrv' ||
              r.verdict == 'above-mav' ||
              r.verdict == 'under-mv')
          .toList()
        ..sort((a, b) => b.total.compareTo(a.total));

  static GeneratedSession expandBenchmark(
    BenchmarkDef benchmark,
    EngineDefs defs,
  ) {
    final exMap = {for (final e in defs.exercises) e.id: e};
    final items = benchmark.movements.map((mv) {
      final ex = exMap[mv.exerciseId];
      return GeneratedSetSpec(
        exerciseId: mv.exerciseId,
        exerciseName: ex?.name ?? mv.exerciseId,
        trackingType: mv.workSeconds != null ? 'time' : (ex?.trackingType ?? 'weight_reps'),
        setCount: benchmark.rounds ?? 1,
        reps: mv.reps,
        durationSec: mv.workSeconds,
        restSec: mv.restSeconds,
        rir: 1,
      );
    }).toList();
    return GeneratedSession(
      dayLabel: benchmark.name,
      blocks: [
        GeneratedBlock(
          blockType: benchmark.blockType,
          title: benchmark.name,
          timeCapSec: benchmark.timeCapSeconds,
          roundsTarget: benchmark.rounds,
          items: items,
        ),
      ],
    );
  }

  static (GeneratedSession, String) generateDailyWod({
    required String track,
    required int sessionMinutes,
    required String benchmarkId,
    required String equipmentProfileId,
    Set<String>? availableEquipment,
    required int skillLevel,
    required int seed,
    required EngineDefs defs,
    Set<String> avoidJoints = const {},
  }) {
    final rawEquip = availableEquipment ??
        defs.equipmentProfiles
            .firstWhere(
              (p) => p.id == equipmentProfileId,
              orElse: () => defs.equipmentProfiles.first,
            )
            .available
            .toSet();
    final effectiveEquip = {...rawEquip, 'bodyweight'};

    if (track == 'crossfit' && defs.benchmarks.isNotEmpty) {
      final exById = {for (final e in defs.exercises) e.id: e};
      bool hasAvoidedJoint(BenchmarkDef bm) =>
          avoidJoints.isNotEmpty &&
          bm.movements.any((mv) =>
              exById[mv.exerciseId]?.jointLoad.any(avoidJoints.contains) == true);
      bool matchesEquipment(BenchmarkDef bm) => bm.movements.every((mv) {
            final eq = exById[mv.exerciseId]?.equipment ?? const <String>[];
            return eq.every(effectiveEquip.contains);
          });

      final BenchmarkDef bm;
      if (benchmarkId == 'daily') {
        final equipAndJointSafe = defs.benchmarks
            .where((b) => matchesEquipment(b) && !hasAvoidedJoint(b))
            .toList();
        final equipSafe = defs.benchmarks.where(matchesEquipment).toList();
        final jointSafe = defs.benchmarks.where((b) => !hasAvoidedJoint(b)).toList();
        final pool = equipAndJointSafe.isNotEmpty
            ? equipAndJointSafe
            : (equipSafe.isNotEmpty
                ? equipSafe
                : (jointSafe.isNotEmpty ? jointSafe : defs.benchmarks));
        bm = SeededRng(seed).pick(pool) ?? pool.first;
      } else {
        bm = defs.benchmarks.firstWhere(
          (b) => b.id == benchmarkId,
          orElse: () => defs.benchmarks.first,
        );
      }
      final notes = <String>[];
      if (hasAvoidedJoint(bm)) {
        notes.add(
            'includes movement(s) loading avoided joint(s): ${avoidJoints.map((j) => j.replaceAll('_', ' ')).join(', ')}');
      }
      if (!matchesEquipment(bm)) {
        notes.add('some movements require equipment outside your active gym');
      }
      final suffix = notes.isEmpty ? '' : ' · Note: ${notes.join('; ')}';
      return (expandBenchmark(bm, defs), bm.description + suffix);
    }

    const slowSetupEquip = {
      'barbell',
      'smith_machine',
      'rack',
      'leg_press',
      'hack_squat',
      'belt_squat',
    };

    final eligibleAll = defs.exercises
        .where((ex) =>
            ex.selectable &&
            ex.skill <= skillLevel &&
            ex.equipment.every(effectiveEquip.contains) &&
            ex.jointLoad.every((j) => !avoidJoints.contains(j)))
        .toList();
    final hiitFast = eligibleAll
        .where((ex) => ex.equipment.every((e) => !slowSetupEquip.contains(e)))
        .toList();
    final rng = SeededRng(seed);
    final (workSec, restSec) = skillLevel <= 2
        ? (30, 30)
        : (skillLevel == 3 ? (40, 20) : (45, 15));
    final usedIds = <String>{};

    List<ExerciseDef> pickStations(List<String> patterns, int count) {
      final picked = <ExerciseDef>[];
      for (final pat in patterns) {
        if (picked.length >= count) break;
        final fastPool = hiitFast
            .where((ex) => ex.pattern == pat && !usedIds.contains(ex.id))
            .toList();
        final pool = fastPool.isNotEmpty
            ? fastPool
            : eligibleAll
                .where((ex) => ex.pattern == pat && !usedIds.contains(ex.id))
                .toList();
        final ex = rng.pick(pool);
        if (ex != null) {
          picked.add(ex);
          usedIds.add(ex.id);
        }
      }
      if (picked.length < count) {
        final fallback = (hiitFast.isNotEmpty ? hiitFast : eligibleAll);
        while (picked.length < count) {
          final rem = fallback.where((ex) => !usedIds.contains(ex.id)).toList();
          final ex = rng.pick(rem);
          if (ex == null) break;
          picked.add(ex);
          usedIds.add(ex.id);
        }
      }
      return picked;
    }

    GeneratedBlock toBlock(String blockTitle, List<ExerciseDef> stations, int rounds) {
      return GeneratedBlock(
        blockType: 'circuit',
        title: blockTitle,
        timeCapSec: stations.length * rounds * (workSec + restSec),
        roundsTarget: rounds,
        items: stations
            .map((ex) => GeneratedSetSpec(
                  exerciseId: ex.id,
                  exerciseName: ex.name,
                  trackingType: 'time',
                  setCount: rounds,
                  durationSec: workSec,
                  restSec: restSec,
                  rir: 2,
                ))
            .toList(),
      );
    }

    const blockAPatterns = ['squat', 'push_h', 'hinge', 'pull_h', 'core', 'monostructural'];
    const blockBPatterns = ['lunge', 'push_v', 'hinge', 'pull_v', 'core', 'carry', 'monostructural'];

    final List<GeneratedBlock> blocks;
    if (sessionMinutes <= 15) {
      blocks = [toBlock('Circuit (3 rounds)', pickStations(blockAPatterns, 4), 3)];
    } else if (sessionMinutes <= 20) {
      blocks = [toBlock('Circuit (4 rounds)', pickStations(blockAPatterns, 5), 4)];
    } else if (sessionMinutes <= 30) {
      blocks = [toBlock('Circuit (4 rounds)', pickStations(blockAPatterns, 6), 4)];
    } else if (sessionMinutes <= 45) {
      blocks = [
        toBlock('Block A · Strength & Power (4 rounds)', pickStations(blockAPatterns, 4), 4),
        toBlock('Block B · Metabolic Finisher (4 rounds)', pickStations(blockBPatterns, 4), 4),
      ];
    } else {
      blocks = [
        toBlock('Block A · Strength & Power (4 rounds)', pickStations(blockAPatterns, 5), 4),
        toBlock('Block B · Metabolic Finisher (4 rounds)', pickStations(blockBPatterns, 5), 4),
      ];
    }

    final totalExercises = blocks.fold<int>(0, (sum, b) => sum + b.items.length);
    final title = 'Daily Full-Body HIIT (${sessionMinutes}m)';
    final desc = blocks.length > 1
        ? '2 blocks · $totalExercises stations · ${workSec}s work / ${restSec}s rest'
        : '${blocks.first.roundsTarget ?? 4} rounds · ${workSec}s work / ${restSec}s rest · $totalExercises stations';
    return (GeneratedSession(dayLabel: title, blocks: blocks), desc);
  }
}
