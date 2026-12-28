import '../data/assets/exercise_def.dart';
import '../data/assets/static_data_loader.dart';
import '../data/models/backup_payload.dart';
import 'engine_models.dart';

class EngineDefs {
  final List<ExerciseDef> exercises;
  final List<StyleDef> styles;
  final List<SplitDef> splits;
  final List<BackupProfile> equipmentProfiles;
  final List<BenchmarkDef> benchmarks;
  final Map<String, VolumeLandmarkDef> landmarks;
  final List<MobilityFlowDef> mobilityFlows;
  final List<StaticProgramDef> staticPrograms;

  const EngineDefs({
    this.exercises = const [],
    this.styles = const [],
    this.splits = const [],
    this.equipmentProfiles = const [],
    this.benchmarks = const [],
    this.landmarks = const {},
    this.mobilityFlows = const [],
    this.staticPrograms = const [],
  });

  EngineDefs copyWith({
    List<ExerciseDef>? exercises,
    List<StyleDef>? styles,
    List<SplitDef>? splits,
    List<BackupProfile>? equipmentProfiles,
    List<BenchmarkDef>? benchmarks,
    Map<String, VolumeLandmarkDef>? landmarks,
    List<MobilityFlowDef>? mobilityFlows,
    List<StaticProgramDef>? staticPrograms,
  }) =>
      EngineDefs(
        exercises: exercises ?? this.exercises,
        styles: styles ?? this.styles,
        splits: splits ?? this.splits,
        equipmentProfiles: equipmentProfiles ?? this.equipmentProfiles,
        benchmarks: benchmarks ?? this.benchmarks,
        landmarks: landmarks ?? this.landmarks,
        mobilityFlows: mobilityFlows ?? this.mobilityFlows,
        staticPrograms: staticPrograms ?? this.staticPrograms,
      );

  static Future<EngineDefs> loadFromAssets(StaticDataLoader loader) async {
    final exercisesMap = await loader.loadExercises();
    final stylesJson = await loader.loadStyles();
    final splitsJson = await loader.loadSplits();
    final profiles = await loader.loadEquipmentProfiles();
    final benchmarksJson = await loader.loadBenchmarks();
    final landmarksJson = await loader.loadLandmarks();
    final mobilityJson = await loader.loadMobilityFlows();
    final staticProgJson = await loader.loadStaticPrograms();

    final landmarksRaw = landmarksJson['landmarks'] as Map<String, dynamic>? ?? {};
    final landmarks = landmarksRaw.map(
      (k, v) => MapEntry(k, VolumeLandmarkDef.fromJson(v as Map<String, dynamic>)),
    );

    return EngineDefs(
      exercises: exercisesMap.values.toList(),
      styles: (stylesJson['styles'] as List<dynamic>? ?? [])
          .map((e) => StyleDef.fromJson(e as Map<String, dynamic>))
          .toList(),
      splits: (splitsJson['splits'] as List<dynamic>? ?? [])
          .map((e) => SplitDef.fromJson(e as Map<String, dynamic>))
          .toList(),
      equipmentProfiles: profiles,
      benchmarks: (benchmarksJson['benchmarks'] as List<dynamic>? ?? [])
          .map((e) => BenchmarkDef.fromJson(e as Map<String, dynamic>))
          .toList(),
      landmarks: landmarks,
      mobilityFlows: (mobilityJson['flows'] as List<dynamic>? ?? [])
          .map((e) => MobilityFlowDef.fromJson(e as Map<String, dynamic>))
          .toList(),
      staticPrograms: (staticProgJson['programs'] as List<dynamic>? ?? [])
          .map((e) => StaticProgramDef.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
