import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:fitness_trainer/data/db/app_database.dart';
import 'package:fitness_trainer/data/repositories/drift_data_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('repository targeted lookups and date-windowed queries return exact slices', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = DriftDataRepository(db);

    for (final (id, date, status) in const [
      ('s1', '2026-01-10', 'completed'),
      ('s2', '2026-06-15', 'completed'),
      ('s3', '2026-12-20', 'completed'),
      ('s4', '2026-12-29', 'planned'),
    ]) {
      await repo.upsertSession(
        WorkoutSessionsCompanion.insert(
          id: id,
          date: date,
          title: 'Session $id',
          status: Value(status),
        ),
      );
      await repo.upsertBlocks([
        WorkoutBlocksCompanion.insert(id: 'b_$id', sessionId: id, orderIndex: 0),
      ]);
      await repo.upsertSets([
        LoggedSetsCompanion.insert(
          id: 'st_${id}_bench',
          sessionId: id,
          blockId: 'b_$id',
          exerciseId: 'barbell-bench-press',
          orderIndex: 0,
          isComplete: Value(status == 'completed' ? 1 : 0),
        ),
        LoggedSetsCompanion.insert(
          id: 'st_${id}_squat',
          sessionId: id,
          blockId: 'b_$id',
          exerciseId: 'back-squat',
          orderIndex: 1,
          isComplete: Value(status == 'completed' ? 1 : 0),
        ),
      ]);
    }

    expect((await repo.getSessionById('s2'))?.date, '2026-06-15');
    expect(await repo.getSessionById('missing'), isNull);
    expect(await repo.watchCompletedSessionCount().first, 3);

    final limited = await repo.watchRecentSessions(limit: 2).first;
    expect(limited.map((s) => s.id).toList(), ['s4', 's3']);

    final sinceJune = await repo.watchRecentSessions(sinceDate: '2026-06-01').first;
    expect(sinceJune.map((s) => s.id).toList(), ['s4', 's3', 's2']);

    final windowSets = await repo
        .watchCompletedSetsWithDate(sinceDate: '2026-06-01', untilDate: '2026-12-25')
        .first;
    expect(windowSets.map((e) => e.set.id).toList(), [
      'st_s2_bench',
      'st_s2_squat',
      'st_s3_bench',
      'st_s3_squat',
    ]);

    final benchOnly = await repo.getCompletedSetsForExercises(
      {'barbell-bench-press'},
      excludeSessionId: 's3',
    );
    expect(benchOnly.map((e) => e.set.id).toList(), ['st_s1_bench', 'st_s2_bench']);
  });
}
