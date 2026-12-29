import 'dart:convert';
import 'dart:io';

import '../data/assets/exercise_def.dart';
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

  factory EngineDefs.fromJsonMaps({
    required Map<String, dynamic> exercisesJson,
    required Map<String, dynamic> stylesJson,
    required Map<String, dynamic> splitsJson,
    required Map<String, dynamic> equipmentJson,
    required Map<String, dynamic> benchmarksJson,
    required Map<String, dynamic> landmarksJson,
    required Map<String, dynamic> mobilityJson,
    required Map<String, dynamic> staticProgramsJson,
  }) {
    final exercises = (exercisesJson['exercises'] as List<dynamic>? ?? const [])
        .map((e) => ExerciseDef.fromJson(e as Map<String, dynamic>))
        .toList();
    final profiles = (equipmentJson['profiles'] as List<dynamic>? ?? const [])
        .map((e) => BackupProfile.fromJson(e as Map<String, dynamic>))
        .toList();
    return EngineDefs.fromParsed(
      exercises: exercises,
      stylesJson: stylesJson,
      splitsJson: splitsJson,
      equipmentProfiles: profiles,
      benchmarksJson: benchmarksJson,
      landmarksJson: landmarksJson,
      mobilityJson: mobilityJson,
      staticProgramsJson: staticProgramsJson,
    );
  }

  factory EngineDefs.fromParsed({
    required List<ExerciseDef> exercises,
    required Map<String, dynamic> stylesJson,
    required Map<String, dynamic> splitsJson,
    required List<BackupProfile> equipmentProfiles,
    required Map<String, dynamic> benchmarksJson,
    required Map<String, dynamic> landmarksJson,
    required Map<String, dynamic> mobilityJson,
    required Map<String, dynamic> staticProgramsJson,
  }) {
    final landmarksRaw =
        landmarksJson['landmarks'] as Map<String, dynamic>? ?? const {};
    final landmarks = landmarksRaw.map(
      (k, v) =>
          MapEntry(k, VolumeLandmarkDef.fromJson(v as Map<String, dynamic>)),
    );

    return EngineDefs(
      exercises: exercises,
      styles: (stylesJson['styles'] as List<dynamic>? ?? const [])
          .map((e) => StyleDef.fromJson(e as Map<String, dynamic>))
          .toList(),
      splits: (splitsJson['splits'] as List<dynamic>? ?? const [])
          .map((e) => SplitDef.fromJson(e as Map<String, dynamic>))
          .toList(),
      equipmentProfiles: equipmentProfiles,
      benchmarks: (benchmarksJson['benchmarks'] as List<dynamic>? ?? const [])
          .map((e) => BenchmarkDef.fromJson(e as Map<String, dynamic>))
          .toList(),
      landmarks: landmarks,
      mobilityFlows: (mobilityJson['flows'] as List<dynamic>? ?? const [])
          .map((e) => MobilityFlowDef.fromJson(e as Map<String, dynamic>))
          .toList(),
      staticPrograms:
          (staticProgramsJson['programs'] as List<dynamic>? ?? const [])
              .map((e) => StaticProgramDef.fromJson(e as Map<String, dynamic>))
              .toList(),
    );
  }

  /// Loads all catalog & rule JSON assets directly from [dataDir] via `dart:io`.
  static Future<EngineDefs> loadFromDirectory(Directory dataDir) async {
    Future<Map<String, dynamic>> readJson(String name) async {
      final file = File('${dataDir.path}/$name');
      final raw = await file.readAsString();
      return jsonDecode(raw) as Map<String, dynamic>;
    }

    final results = await Future.wait<Map<String, dynamic>>([
      readJson('exercises.seed.json'),
      readJson('styles.json'),
      readJson('splits.json'),
      readJson('equipment.json'),
      readJson('benchmarks.json'),
      readJson('landmarks.json'),
      readJson('mobility-flows.json'),
      readJson('static_programs.json'),
    ]);

    return EngineDefs.fromJsonMaps(
      exercisesJson: results[0],
      stylesJson: results[1],
      splitsJson: results[2],
      equipmentJson: results[3],
      benchmarksJson: results[4],
      landmarksJson: results[5],
      mobilityJson: results[6],
      staticProgramsJson: results[7],
    );
  }
}
