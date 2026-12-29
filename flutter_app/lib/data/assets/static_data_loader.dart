import 'dart:convert';
import 'dart:isolate';

import 'package:flutter/services.dart';

import '../../engine/engine_defs.dart';
import '../models/backup_payload.dart';
import 'exercise_def.dart';

const int _kIsolateDecodeThresholdBytes = 64 * 1024; // 64 KB

Future<Map<String, dynamic>> _decodeJsonMap(String raw) async {
  if (raw.length < _kIsolateDecodeThresholdBytes) {
    return jsonDecode(raw) as Map<String, dynamic>;
  }
  return Isolate.run(() => jsonDecode(raw) as Map<String, dynamic>);
}

class ExerciseInstruction {
  final List<String> steps;
  final String source;

  const ExerciseInstruction({required this.steps, required this.source});

  factory ExerciseInstruction.fromJson(Map<String, dynamic> j) =>
      ExerciseInstruction(
        steps: (j['steps'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList(),
        source: (j['source'] as String?) ?? '',
      );
}

class StaticDataLoader {
  StaticDataLoader({AssetBundle? bundle}) : _bundle = bundle ?? rootBundle;

  final AssetBundle _bundle;

  Map<String, ExerciseDef>? _exercises;
  List<BackupProfile>? _equipmentProfiles;
  Map<String, dynamic>? _styles;
  Map<String, dynamic>? _splits;
  Map<String, dynamic>? _landmarks;
  Map<String, dynamic>? _benchmarks;
  Map<String, dynamic>? _substitutionWeights;
  Map<String, dynamic>? _staticPrograms;
  Map<String, dynamic>? _mobilityFlows;
  Map<String, ExerciseInstruction>? _instructions;

  Future<Map<String, ExerciseDef>> loadExercises() async {
    if (_exercises != null) return _exercises!;
    final raw = await _bundle.loadString('assets/data/exercises.seed.json');
    final decoded = await _decodeJsonMap(raw);
    final list = decoded['exercises'] as List<dynamic>? ?? const [];
    final map = <String, ExerciseDef>{};
    for (final item in list) {
      final def = ExerciseDef.fromJson(item as Map<String, dynamic>);
      map[def.id] = def;
    }
    _exercises = map;
    return map;
  }

  Future<List<BackupProfile>> loadEquipmentProfiles() async {
    if (_equipmentProfiles != null) return _equipmentProfiles!;
    final raw = await _bundle.loadString('assets/data/equipment.json');
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final list = decoded['profiles'] as List<dynamic>? ?? const [];
    _equipmentProfiles = list
        .map((item) => BackupProfile.fromJson(item as Map<String, dynamic>))
        .toList();
    return _equipmentProfiles!;
  }

  Future<Map<String, dynamic>> loadStyles() async =>
      _styles ??= await _loadJsonMap('assets/data/styles.json');

  Future<Map<String, dynamic>> loadSplits() async =>
      _splits ??= await _loadJsonMap('assets/data/splits.json');

  Future<Map<String, dynamic>> loadLandmarks() async =>
      _landmarks ??= await _loadJsonMap('assets/data/landmarks.json');

  Future<Map<String, dynamic>> loadBenchmarks() async =>
      _benchmarks ??= await _loadJsonMap('assets/data/benchmarks.json');

  Future<Map<String, dynamic>> loadSubstitutionWeights() async =>
      _substitutionWeights ??=
          await _loadJsonMap('assets/data/substitution-weights.json');

  Future<Map<String, dynamic>> loadStaticPrograms() async =>
      _staticPrograms ??= await _loadJsonMap('assets/data/static_programs.json');

  Future<Map<String, dynamic>> loadMobilityFlows() async =>
      _mobilityFlows ??= await _loadJsonMap('assets/data/mobility-flows.json');

  Future<Map<String, ExerciseInstruction>> loadInstructions() async {
    if (_instructions != null) return _instructions!;
    final raw = await _loadJsonMap('assets/data/instructions.json');
    final mapRaw = raw['instructions'] as Map<String, dynamic>? ?? const {};
    _instructions = mapRaw.map(
      (k, v) => MapEntry(k, ExerciseInstruction.fromJson(v as Map<String, dynamic>)),
    );
    return _instructions!;
  }

  Future<EngineDefs> loadEngineDefs() async {
    final exercisesMap = await loadExercises();
    final stylesJson = await loadStyles();
    final splitsJson = await loadSplits();
    final profiles = await loadEquipmentProfiles();
    final benchmarksJson = await loadBenchmarks();
    final landmarksJson = await loadLandmarks();
    final mobilityJson = await loadMobilityFlows();
    final staticProgramsJson = await loadStaticPrograms();

    return EngineDefs.fromParsed(
      exercises: exercisesMap.values.toList(),
      stylesJson: stylesJson,
      splitsJson: splitsJson,
      equipmentProfiles: profiles,
      benchmarksJson: benchmarksJson,
      landmarksJson: landmarksJson,
      mobilityJson: mobilityJson,
      staticProgramsJson: staticProgramsJson,
    );
  }

  Future<Map<String, dynamic>> _loadJsonMap(String assetPath) async {
    final raw = await _bundle.loadString(assetPath);
    return _decodeJsonMap(raw);
  }
}
