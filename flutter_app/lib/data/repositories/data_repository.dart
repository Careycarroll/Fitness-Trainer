import '../db/app_database.dart';
import '../models/backup_payload.dart';

class CompletedSetWithDate {
  final LoggedSet set;
  final String sessionDate;
  final String sessionTitle;

  const CompletedSetWithDate({
    required this.set,
    required this.sessionDate,
    required this.sessionTitle,
  });
}

abstract class DataRepository {
  // Reactive streams
  Stream<List<WorkoutSession>> watchSessionsInRange(String startDate, String endDate);
  Stream<List<WorkoutSession>> watchRecentSessions({int? limit, String? sinceDate});
  Stream<int> watchCompletedSessionCount();
  Future<WorkoutSession?> getSessionById(String sessionId);
  Stream<WorkoutSession?> watchInProgressSession();
  Stream<List<WorkoutBlock>> watchBlocks(String sessionId);
  Stream<List<LoggedSet>> watchSets(String sessionId);
  Stream<List<EquipmentProfile>> watchProfiles();
  Stream<Map<String, String>> watchAllSettings();
  Stream<String?> watchSetting(String key);

  // Settings
  Future<String?> getSetting(String key);
  Future<void> setSetting(String key, String valueJson);

  // Sessions
  Stream<List<WorkoutSession>> watchDeletedSessions();
  Future<void> upsertSession(WorkoutSessionsCompanion session);
  Future<void> upsertSessions(List<WorkoutSessionsCompanion> sessions);
  Future<void> rescheduleSession(String sessionId, String newDate);
  Future<void> softDeleteSession(String sessionId);
  Future<void> restoreSession(String sessionId);
  Future<void> permanentlyDeleteSession(String sessionId);
  Future<int> purgeExpiredTrash({
    Duration retention = const Duration(days: 30),
    DateTime? now,
  });
  Future<void> deleteSession(String sessionId);
  Future<void> deletePlannedSessionsFrom(String isoDate);
  Future<void> deletePlannedSessionsByPlan(String planId);
  Future<void> deleteAllPlannedSessions();

  // Blocks & Sets
  Future<void> upsertBlocks(List<WorkoutBlocksCompanion> blocks);
  Future<void> upsertSets(List<LoggedSetsCompanion> sets);
  Future<void> deleteSet(String setId);
  Future<void> deleteBlock(String blockId);

  // Profiles
  Future<void> upsertProfile(EquipmentProfilesCompanion profile);
  Future<void> setActiveProfile(String profileId);
  Future<void> deleteProfile(String profileId);
  Future<void> seedDefaultProfilesIfEmpty(List<BackupProfile> defaults);

  // Backup & Sync
  Future<BackupPayload> exportSnapshot();
  Future<void> importSnapshot(BackupPayload payload);
  Future<void> applyMergedPayload(BackupPayload merged);
  Future<Map<String, String>> getTombstones();
  Future<void> saveTombstones(Map<String, String> tombstones);

  // Trends
  Stream<List<CompletedSetWithDate>> watchCompletedSetsWithDate({
    String? sinceDate,
    String? untilDate,
  });
  Future<List<CompletedSetWithDate>> getCompletedSetsForExercises(
    Set<String> exerciseIds, {
    String? excludeSessionId,
  });

  // Templates
  Stream<List<WorkoutTemplate>> watchTemplates();
  Future<void> upsertTemplate(WorkoutTemplatesCompanion template);
  Future<void> deleteTemplate(String id);

  // Body Metrics
  Stream<List<BodyMetric>> watchBodyMetrics();
  Future<void> upsertBodyMetric(BodyMetricsCompanion metric);
  Future<void> deleteBodyMetric(String id);

  // Meal Logs
  Stream<List<MealLog>> watchMealsByDate(String isoDate);
  Stream<List<MealLog>> watchRecentMeals({int limit = 50});
  Future<void> upsertMeal(MealLogsCompanion meal);
  Future<void> deleteMeal(String id);

  // Custom Exercises
  Stream<List<CustomExercise>> watchCustomExercises();
  Future<void> upsertCustomExercise(CustomExercisesCompanion entry);
  Future<void> deleteCustomExercise(String id);

  // Per-Gym Machine Pin & Seat Setups
  Stream<List<ExerciseGymSetup>> watchExerciseGymSetups(String equipmentProfileId);
  Future<void> upsertExerciseGymSetup(ExerciseGymSetupsCompanion setup);
  Future<void> deleteExerciseGymSetup(String exerciseId, String equipmentProfileId);

  // Prior History & Non-Destructive Backup Merge
  Future<List<CompletedSetWithDate>> getPriorSetsForExercise(
    String exerciseId, {
    String? excludeSessionId,
    int limit = 60,
  });
  Future<void> mergeSnapshot(BackupPayload payload);
}
