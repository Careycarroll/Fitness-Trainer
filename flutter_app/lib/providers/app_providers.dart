import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/assets/exercise_def.dart';
import '../data/assets/static_data_loader.dart';
import '../data/db/app_database.dart';
import '../data/repositories/data_repository.dart';
import '../data/repositories/drift_data_repository.dart';

final appDatabaseProvider = Provider<AppDatabase>((ref) {
  final db = AppDatabase();
  ref.onDispose(db.close);
  return db;
});

final dataRepositoryProvider = Provider<DataRepository>((ref) {
  return DriftDataRepository(ref.watch(appDatabaseProvider));
});

final staticDataLoaderProvider = Provider<StaticDataLoader>((ref) {
  return StaticDataLoader();
});

final exercisesProvider = FutureProvider<Map<String, ExerciseDef>>((ref) async {
  return ref.watch(staticDataLoaderProvider).loadExercises();
});

final equipmentProfilesProvider = StreamProvider<List<EquipmentProfile>>((ref) {
  return ref.watch(dataRepositoryProvider).watchProfiles();
});

final seedBootstrapProvider = FutureProvider<void>((ref) async {
  final loader = ref.watch(staticDataLoaderProvider);
  final repo = ref.watch(dataRepositoryProvider);
  final defaults = await loader.loadEquipmentProfiles();
  await repo.seedDefaultProfilesIfEmpty(defaults);
});
