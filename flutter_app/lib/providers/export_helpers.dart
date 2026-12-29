import '../data/assets/exercise_def.dart';
import '../data/db/app_database.dart';
import '../data/repositories/data_repository.dart';
import '../engine/session_export_engine.dart';

/// Builds an [ExportableSession] DTO from Drift rows and catalog metadata.
ExportableSession buildExportableSession({
  required WorkoutSession session,
  required List<WorkoutBlock> blocks,
  required List<LoggedSet> sets,
  required Map<String, ExerciseDef> catalog,
}) {
  final setsByBlock = <String, List<LoggedSet>>{};
  final exerciseNames = <String, String>{};
  final exercisePrimaryMuscles = <String, String>{};

  for (final st in sets) {
    setsByBlock.putIfAbsent(st.blockId, () => <LoggedSet>[]).add(st);
    final ex = catalog[st.exerciseId];
    if (ex != null) {
      exerciseNames[st.exerciseId] = ex.name;
      if (ex.primaryMuscles.isNotEmpty) {
        exercisePrimaryMuscles[st.exerciseId] = ex.primaryMuscles.first;
      }
    }
  }

  final exportBlocks = blocks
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
          sets: (setsByBlock[b.id] ?? const <LoggedSet>[])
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
      .toList();

  return ExportableSession(
    id: session.id,
    date: session.date,
    title: session.title,
    status: session.status,
    location: session.location,
    startedAt: session.startedAt,
    completedAt: session.completedAt,
    sessionRpe: session.sessionRpe,
    bodyweightKg: session.bodyweightKg,
    notes: session.notes,
    blocks: exportBlocks,
    exerciseNames: exerciseNames,
    exercisePrimaryMuscles: exercisePrimaryMuscles,
  );
}

/// Loads all completed sessions (optionally filtered to [sinceDate]) as DTOs.
Future<List<ExportableSession>> loadCompletedExportableSessions({
  required DataRepository repo,
  required Map<String, ExerciseDef> catalog,
  String? sinceDate,
}) async {
  final sessions =
      await repo.watchRecentSessions(sinceDate: sinceDate).first;
  final completed =
      sessions.where((s) => s.status == 'completed').toList();
  final result = <ExportableSession>[];
  for (final s in completed) {
    final blocks = await repo.watchBlocks(s.id).first;
    final sets = await repo.watchSets(s.id).first;
    result.add(
      buildExportableSession(
        session: s,
        blocks: blocks,
        sets: sets,
        catalog: catalog,
      ),
    );
  }
  return result;
}
