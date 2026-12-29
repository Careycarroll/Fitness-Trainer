import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/assets/exercise_def.dart';
import '../data/assets/static_data_loader.dart';
import '../data/db/app_database.dart';
import '../data/repositories/data_repository.dart';
import '../data/repositories/drift_data_repository.dart';
import '../services/session_creation_service.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final dataRepositoryProvider = Provider<DataRepository>((ref) {
  return DriftDataRepository(ref.watch(appDatabaseProvider));
});

final sessionCreationServiceProvider = Provider<SessionCreationService>((ref) {
  return SessionCreationService(ref.watch(dataRepositoryProvider));
});

final staticDataLoaderProvider = Provider<StaticDataLoader>((ref) {
  return StaticDataLoader();
});

final exercisesProvider = FutureProvider<Map<String, ExerciseDef>>((ref) async {
  return ref.watch(staticDataLoaderProvider).loadExercises();
});

final customExercisesProvider = StreamProvider<List<CustomExercise>>((ref) {
  return ref.watch(dataRepositoryProvider).watchCustomExercises();
});

final mergedExerciseCatalogProvider = Provider<Map<String, ExerciseDef>>((ref) {
  final base = ref.watch(exercisesProvider).valueOrNull ?? const <String, ExerciseDef>{};
  final custom = ref.watch(customExercisesProvider).valueOrNull ?? const <CustomExercise>[];
  if (custom.isEmpty) return base;
  final merged = Map<String, ExerciseDef>.from(base);
  for (final c in custom) {
    merged[c.id] = ExerciseDef(
      id: c.id,
      name: c.name,
      pattern: c.pattern,
      primaryMuscles: [c.primaryMuscle],
      secondaryMuscles: (jsonDecode(c.secondaryMusclesJson) as List<dynamic>)
          .map((e) => e.toString())
          .toList(),
      equipment: (jsonDecode(c.equipmentJson) as List<dynamic>)
          .map((e) => e.toString())
          .toList(),
      trackingType: c.trackingType,
      repLow: c.repLow,
      repHigh: c.repHigh,
      restSeconds: c.restSeconds,
      fatigueCost: c.fatigueCost,
      loadType: c.loadType,
      isCompound: c.isCompound,
      jointLoad: (jsonDecode(c.jointLoadJson) as List<dynamic>)
          .map((e) => e.toString())
          .toList(),
    );
  }
  return merged;
});

ExerciseDef resolveExerciseDisplay(
  String exerciseId,
  Map<String, ExerciseDef> catalog,
) {
  final found = catalog[exerciseId];
  if (found != null) return found;
  final raw = exerciseId.startsWith('custom:')
      ? exerciseId.substring('custom:'.length)
      : exerciseId;
  final title = raw
      .split(RegExp(r'[-_]'))
      .where((w) => w.isNotEmpty)
      .map((w) => '${w[0].toUpperCase()}${w.substring(1)}')
      .join(' ');
  return ExerciseDef(
    id: exerciseId,
    name: title.isEmpty ? exerciseId : title,
    pattern: 'isolation',
  );
}

final equipmentProfilesProvider = StreamProvider<List<EquipmentProfile>>((ref) {
  return ref.watch(dataRepositoryProvider).watchProfiles();
});

final activeEquipmentProfileIdProvider = Provider<String?>((ref) {
  final profiles = ref.watch(equipmentProfilesProvider).valueOrNull;
  if (profiles == null || profiles.isEmpty) return null;
  final active = profiles.where((p) => p.isActive);
  return active.isNotEmpty ? active.first.id : profiles.first.id;
});

final activeGymSetupNotesProvider = StreamProvider<Map<String, String>>((ref) {
  final profileId = ref.watch(activeEquipmentProfileIdProvider);
  if (profileId == null) return Stream.value(const <String, String>{});
  return ref
      .watch(dataRepositoryProvider)
      .watchExerciseGymSetups(profileId)
      .map((rows) => {
            for (final r in rows)
              if (r.setupNote.trim().isNotEmpty) r.exerciseId: r.setupNote,
          });
});

final seedBootstrapProvider = FutureProvider<void>((ref) async {
  final loader = ref.watch(staticDataLoaderProvider);
  final repo = ref.watch(dataRepositoryProvider);
  final defaults = await loader.loadEquipmentProfiles();
  await repo.seedDefaultProfilesIfEmpty(defaults);
});
