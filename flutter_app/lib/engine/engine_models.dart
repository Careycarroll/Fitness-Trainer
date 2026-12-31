class RangeInt {
  final int min;
  final int max;

  const RangeInt(this.min, this.max);

  factory RangeInt.fromJson(Map<String, dynamic> j) => RangeInt(
        (j['min'] as num?)?.toInt() ?? 0,
        (j['max'] as num?)?.toInt() ?? 0,
      );
}

class RangeDouble {
  final double min;
  final double max;

  const RangeDouble(this.min, this.max);

  factory RangeDouble.fromJson(Map<String, dynamic> j) => RangeDouble(
        (j['min'] as num?)?.toDouble() ?? 0.0,
        (j['max'] as num?)?.toDouble() ?? 0.0,
      );
}

class RestSpec {
  final int main;
  final int accessory;

  const RestSpec({this.main = 120, this.accessory = 90});

  factory RestSpec.fromJson(Map<String, dynamic> j) => RestSpec(
        main: (j['main'] as num?)?.toInt() ?? 120,
        accessory: (j['accessory'] as num?)?.toInt() ?? 90,
      );
}

class WorkRestSpec {
  final int workSeconds;
  final int restSeconds;
  final int rounds;

  const WorkRestSpec({
    this.workSeconds = 40,
    this.restSeconds = 20,
    this.rounds = 4,
  });

  factory WorkRestSpec.fromJson(Map<String, dynamic> j) => WorkRestSpec(
        workSeconds: (j['workSeconds'] as num?)?.toInt() ?? 40,
        restSeconds: (j['restSeconds'] as num?)?.toInt() ?? 20,
        rounds: (j['rounds'] as num?)?.toInt() ?? 4,
      );
}

class StyleDef {
  final String id;
  final String name;
  final String domain;
  final int tier;
  final RangeInt? repRange;
  final RangeDouble? intensityBand;
  final RangeInt? setsPerMainLift;
  final double accessoryRatio;
  final RestSpec? restSeconds;
  final WorkRestSpec? workRest;
  final Map<String, double> patternEmphasis;
  final List<String> preferredSplits;
  final Map<String, List<String>> primaryLifts;
  final int fatigueBudget;

  const StyleDef({
    required this.id,
    required this.name,
    this.domain = 'load',
    this.tier = 1,
    this.repRange,
    this.intensityBand,
    this.setsPerMainLift,
    this.accessoryRatio = 0.35,
    this.restSeconds,
    this.workRest,
    this.patternEmphasis = const {},
    this.preferredSplits = const [],
    this.primaryLifts = const {},
    this.fatigueBudget = 18,
  });

  factory StyleDef.fromJson(Map<String, dynamic> j) => StyleDef(
        id: j['id'] as String,
        name: j['name'] as String,
        domain: (j['domain'] as String?) ?? 'load',
        tier: (j['tier'] as num?)?.toInt() ?? 1,
        repRange: j['repRange'] is Map<String, dynamic>
            ? RangeInt.fromJson(j['repRange'] as Map<String, dynamic>)
            : null,
        intensityBand: j['intensityBand'] is Map<String, dynamic>
            ? RangeDouble.fromJson(j['intensityBand'] as Map<String, dynamic>)
            : null,
        setsPerMainLift: j['setsPerMainLift'] is Map<String, dynamic>
            ? RangeInt.fromJson(j['setsPerMainLift'] as Map<String, dynamic>)
            : null,
        accessoryRatio: (j['accessoryRatio'] as num?)?.toDouble() ?? 0.35,
        restSeconds: j['restSeconds'] is Map<String, dynamic>
            ? RestSpec.fromJson(j['restSeconds'] as Map<String, dynamic>)
            : null,
        workRest: j['workRest'] is Map<String, dynamic>
            ? WorkRestSpec.fromJson(j['workRest'] as Map<String, dynamic>)
            : null,
        patternEmphasis: (j['patternEmphasis'] as Map<String, dynamic>? ?? {})
            .map((k, v) => MapEntry(k, (v as num).toDouble())),
        preferredSplits: (j['preferredSplits'] as List<dynamic>? ?? [])
            .map((e) => e.toString())
            .toList(),
        primaryLifts: (j['primaryLifts'] as Map<String, dynamic>? ?? {}).map(
          (k, v) => MapEntry(
            k,
            (v as List<dynamic>? ?? []).map((e) => e.toString()).toList(),
          ),
        ),
        fatigueBudget: (j['fatigueBudget'] as num?)?.toInt() ?? 18,
      );
}

class SplitDayDef {
  final String label;
  final List<String> patterns;

  const SplitDayDef({required this.label, this.patterns = const []});

  SplitDayDef copyWith({String? label, List<String>? patterns}) =>
      SplitDayDef(label: label ?? this.label, patterns: patterns ?? this.patterns);

  factory SplitDayDef.fromJson(Map<String, dynamic> j) => SplitDayDef(
        label: j['label'] as String,
        patterns: (j['patterns'] as List<dynamic>? ?? [])
            .map((e) => e.toString())
            .toList(),
      );
}

class SplitDef {
  final String id;
  final String name;
  final int daysPerWeek;
  final int? sessionsPerWeek;
  final List<SplitDayDef> days;

  const SplitDef({
    required this.id,
    required this.name,
    required this.daysPerWeek,
    this.sessionsPerWeek,
    this.days = const [],
  });

  factory SplitDef.fromJson(Map<String, dynamic> j) => SplitDef(
        id: j['id'] as String,
        name: j['name'] as String,
        daysPerWeek: (j['daysPerWeek'] as num?)?.toInt() ?? 3,
        sessionsPerWeek: (j['sessionsPerWeek'] as num?)?.toInt(),
        days: (j['days'] as List<dynamic>? ?? [])
            .map((e) => SplitDayDef.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class BenchmarkMovementDef {
  final String exerciseId;
  final int? reps;
  final int? workSeconds;
  final int restSeconds;
  final String? loadNote;

  const BenchmarkMovementDef({
    required this.exerciseId,
    this.reps,
    this.workSeconds,
    this.restSeconds = 0,
    this.loadNote,
  });

  factory BenchmarkMovementDef.fromJson(Map<String, dynamic> j) =>
      BenchmarkMovementDef(
        exerciseId: j['exerciseId'] as String,
        reps: (j['reps'] as num?)?.toInt(),
        workSeconds: (j['workSeconds'] as num?)?.toInt(),
        restSeconds: (j['restSeconds'] as num?)?.toInt() ?? 0,
        loadNote: j['loadNote'] as String?,
      );
}

class BenchmarkDef {
  final String id;
  final String name;
  final String category;
  final String format;
  final String blockType;
  final int? timeCapSeconds;
  final int? rounds;
  final String description;
  final List<BenchmarkMovementDef> movements;

  const BenchmarkDef({
    required this.id,
    required this.name,
    this.category = 'Benchmark',
    this.format = 'intervals',
    this.blockType = 'circuit',
    this.timeCapSeconds,
    this.rounds,
    this.description = '',
    this.movements = const [],
  });

  factory BenchmarkDef.fromJson(Map<String, dynamic> j) => BenchmarkDef(
        id: j['id'] as String,
        name: j['name'] as String,
        category: (j['category'] as String?) ?? 'Benchmark',
        format: (j['format'] as String?) ?? 'intervals',
        blockType: (j['blockType'] as String?) ?? 'circuit',
        timeCapSeconds: (j['timeCapSeconds'] as num?)?.toInt(),
        rounds: (j['rounds'] as num?)?.toInt(),
        description: (j['description'] as String?) ?? '',
        movements: (j['movements'] as List<dynamic>? ?? [])
            .map((e) => BenchmarkMovementDef.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class VolumeLandmarkDef {
  final int mv;
  final int mev;
  final int mav;
  final int mrv;

  const VolumeLandmarkDef({
    required this.mv,
    required this.mev,
    required this.mav,
    required this.mrv,
  });

  factory VolumeLandmarkDef.fromJson(Map<String, dynamic> j) => VolumeLandmarkDef(
        mv: (j['mv'] as num?)?.toInt() ?? 0,
        mev: (j['mev'] as num?)?.toInt() ?? 0,
        mav: (j['mav'] as num?)?.toInt() ?? 0,
        mrv: (j['mrv'] as num?)?.toInt() ?? 0,
      );
}

class MobilityPoseDef {
  final String exerciseId;
  final int? holdSeconds;

  const MobilityPoseDef({required this.exerciseId, this.holdSeconds});

  factory MobilityPoseDef.fromJson(Map<String, dynamic> j) => MobilityPoseDef(
        exerciseId: j['exerciseId'] as String,
        holdSeconds: (j['holdSeconds'] as num?)?.toInt(),
      );
}

class MobilityFlowDef {
  final String id;
  final String name;
  final List<String> styles;
  final List<MobilityPoseDef> poses;

  const MobilityFlowDef({
    required this.id,
    required this.name,
    this.styles = const [],
    this.poses = const [],
  });

  factory MobilityFlowDef.fromJson(Map<String, dynamic> j) => MobilityFlowDef(
        id: j['id'] as String,
        name: j['name'] as String,
        styles: (j['styles'] as List<dynamic>? ?? []).map((e) => e.toString()).toList(),
        poses: (j['poses'] as List<dynamic>? ?? [])
            .map((e) => MobilityPoseDef.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class PlanRequest {
  final String styleId;
  final String equipmentProfileId;
  final Set<String>? availableEquipment;
  final String? splitId;
  final int daysPerWeek;
  final int blockWeeks;
  final int skillLevel;
  final Set<String> avoidJoints;
  final List<String> availableDays;
  final int liftVariance;
  final int seed;
  final Map<String, VolumeLandmarkDef>? landmarkOverrides;
  final bool enableMesocycleRamp;
  final bool lockWeekExercises;
  final bool startWithDeload;
  final Map<String, double> known1RmKg;
  final String weightUnit;
  final double plateIncrement;
  final int? targetSessionMinutes;

  const PlanRequest({
    this.styleId = 'hypertrophy',
    this.equipmentProfileId = 'commercial-gym',
    this.availableEquipment,
    this.splitId,
    this.daysPerWeek = 4,
    this.blockWeeks = 4,
    this.skillLevel = 2,
    this.avoidJoints = const {},
    this.availableDays = const ['mon', 'tue', 'wed', 'thu', 'fri', 'sat', 'sun'],
    this.liftVariance = 50,
    this.seed = 1337,
    this.landmarkOverrides,
    this.enableMesocycleRamp = true,
    this.lockWeekExercises = true,
    this.startWithDeload = false,
    this.known1RmKg = const {},
    this.weightUnit = 'lb',
    this.plateIncrement = 5.0,
    this.targetSessionMinutes,
  });
}

class SetPrescriptionDef {
  final int? reps;
  final int? intensityPct;
  final bool isAmrap;
  final int? rir;

  const SetPrescriptionDef({
    this.reps,
    this.intensityPct,
    this.isAmrap = false,
    this.rir,
  });

  factory SetPrescriptionDef.fromJson(Map<String, dynamic> j) => SetPrescriptionDef(
        reps: (j['reps'] as num?)?.toInt(),
        intensityPct: (j['intensityPct'] as num?)?.toInt(),
        isAmrap: (j['isAmrap'] as bool?) ?? false,
        rir: (j['rir'] as num?)?.toInt(),
      );
}

class GeneratedSetSpec {
  final String exerciseId;
  final String exerciseName;
  final String trackingType;
  final int setCount;
  final int? reps;
  final int? durationSec;
  final int restSec;
  final int rir;
  final int? intensityPct;
  final bool isAmrap;
  final List<SetPrescriptionDef> setRamps;
  final double? targetWeightKg;
  final String? progressionNote;

  const GeneratedSetSpec({
    required this.exerciseId,
    required this.exerciseName,
    required this.trackingType,
    required this.setCount,
    this.reps,
    this.durationSec,
    this.restSec = 90,
    this.rir = 2,
    this.intensityPct,
    this.isAmrap = false,
    this.setRamps = const [],
    this.targetWeightKg,
    this.progressionNote,
  });

  factory GeneratedSetSpec.fromJson(Map<String, dynamic> j) => GeneratedSetSpec(
        exerciseId: j['exerciseId'] as String,
        exerciseName: (j['exerciseName'] as String?) ?? (j['exerciseId'] as String),
        trackingType: (j['trackingType'] as String?) ?? 'weight_reps',
        setCount: (j['setCount'] as num?)?.toInt() ?? 1,
        reps: (j['reps'] as num?)?.toInt(),
        durationSec: (j['durationSec'] as num?)?.toInt(),
        restSec: (j['restSec'] as num?)?.toInt() ?? 90,
        rir: (j['rir'] as num?)?.toInt() ?? 2,
        intensityPct: (j['intensityPct'] as num?)?.toInt(),
        isAmrap: (j['isAmrap'] as bool?) ?? false,
        setRamps: (j['setRamps'] as List<dynamic>? ?? [])
            .map((e) => SetPrescriptionDef.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class GeneratedBlock {
  final String blockType;
  final String? title;
  final int? timeCapSec;
  final int? roundsTarget;
  final List<GeneratedSetSpec> items;

  const GeneratedBlock({
    this.blockType = 'straight',
    this.title,
    this.timeCapSec,
    this.roundsTarget,
    required this.items,
  });

  factory GeneratedBlock.fromJson(Map<String, dynamic> j) => GeneratedBlock(
        blockType: (j['blockType'] as String?) ?? 'straight',
        title: j['title'] as String?,
        timeCapSec: (j['timeCapSec'] as num?)?.toInt(),
        roundsTarget: (j['roundsTarget'] as num?)?.toInt(),
        items: (j['items'] as List<dynamic>? ?? [])
            .map((e) => GeneratedSetSpec.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class GeneratedSession {
  final String dayLabel;
  final List<GeneratedBlock> blocks;
  final int? estimatedMinutes;

  const GeneratedSession({
    required this.dayLabel,
    required this.blocks,
    this.estimatedMinutes,
  });

  factory GeneratedSession.fromJson(Map<String, dynamic> j) => GeneratedSession(
        dayLabel: (j['dayLabel'] as String?) ?? 'Session',
        blocks: (j['blocks'] as List<dynamic>? ?? [])
            .map((e) => GeneratedBlock.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class MuscleVolumeReport {
  final String muscle;
  final int direct;
  final int indirect;
  final double total;
  final VolumeLandmarkDef? landmark;
  final String verdict;

  const MuscleVolumeReport({
    required this.muscle,
    required this.direct,
    required this.indirect,
    required this.total,
    this.landmark,
    required this.verdict,
  });
}

class GeneratedWeek {
  final int week;
  final bool isDeload;
  final List<GeneratedSession> sessions;
  final Map<String, MuscleVolumeReport> volume;
  final List<MuscleVolumeReport> volumeConcerns;
  final String phaseLabel;
  final double targetVolumeRatio;

  const GeneratedWeek({
    required this.week,
    required this.isDeload,
    required this.sessions,
    this.volume = const {},
    this.volumeConcerns = const [],
    this.phaseLabel = '',
    this.targetVolumeRatio = 0.0,
  });

  factory GeneratedWeek.fromJson(Map<String, dynamic> j) => GeneratedWeek(
        week: (j['week'] as num?)?.toInt() ?? 1,
        isDeload: (j['isDeload'] as bool?) ?? false,
        sessions: (j['sessions'] as List<dynamic>? ?? [])
            .map((e) => GeneratedSession.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class GeneratedProgram {
  final String styleId;
  final String styleName;
  final String splitId;
  final String splitName;
  final List<GeneratedWeek> weeks;

  const GeneratedProgram({
    required this.styleId,
    required this.styleName,
    required this.splitId,
    required this.splitName,
    required this.weeks,
  });
}

class StaticProgramDef {
  final String id;
  final String name;
  final String category;
  final String summary;
  final double trainingMaxFactor;
  final String difficulty;
  final String goal;
  final List<GeneratedWeek> weeks;

  const StaticProgramDef({
    required this.id,
    required this.name,
    this.category = 'Classic',
    this.summary = '',
    this.trainingMaxFactor = 1.0,
    this.difficulty = 'Intermediate',
    this.goal = 'Strength & Hypertrophy',
    this.weeks = const [],
  });

  factory StaticProgramDef.fromJson(Map<String, dynamic> j) => StaticProgramDef(
        id: j['id'] as String,
        name: j['name'] as String,
        category: (j['category'] as String?) ?? 'Classic',
        summary: (j['summary'] as String?) ?? '',
        trainingMaxFactor: (j['trainingMaxFactor'] as num?)?.toDouble() ?? 1.0,
        difficulty: (j['difficulty'] as String?) ?? 'Intermediate',
        goal: (j['goal'] as String?) ?? 'Strength & Hypertrophy',
        weeks: (j['weeks'] as List<dynamic>? ?? [])
            .map((e) => GeneratedWeek.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}
