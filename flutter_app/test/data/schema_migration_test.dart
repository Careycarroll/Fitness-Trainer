import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:fitness_trainer/data/db/app_database.dart';
import 'package:fitness_trainer/data/models/backup_payload.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart' as sql;

void main() {
  test('v1 -> v3 migration preserves rows, cleans orphans, enables FKs & indexes', () async {
    final tempDir = await Directory.systemTemp.createTemp('ft_mig_v1_');
    final dbFile = File('${tempDir.path}/v1.sqlite');
    addTearDown(() async {
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });

    // Build a raw v1 SQLite database fixture (no custom_exercises table).
    final raw = sql.sqlite3.open(dbFile.path);
    raw.execute('PRAGMA user_version = 1;');
    raw.execute('''
      CREATE TABLE workout_sessions (
        id TEXT NOT NULL PRIMARY KEY,
        date TEXT NOT NULL,
        started_at TEXT,
        completed_at TEXT,
        title TEXT NOT NULL,
        source TEXT NOT NULL DEFAULT 'custom',
        status TEXT NOT NULL DEFAULT 'planned',
        plan_id TEXT,
        plan_session_id TEXT,
        template_id TEXT,
        equipment_profile_id TEXT,
        location TEXT,
        session_rpe REAL,
        bodyweight_kg REAL,
        notes TEXT
      );
    ''');
    raw.execute('''
      CREATE TABLE workout_blocks (
        id TEXT NOT NULL PRIMARY KEY,
        session_id TEXT NOT NULL,
        order_index INTEGER NOT NULL,
        block_type TEXT NOT NULL DEFAULT 'straight',
        title TEXT,
        time_cap_sec INTEGER,
        rounds_target INTEGER,
        rounds_completed INTEGER,
        extra_reps INTEGER,
        duration_sec INTEGER,
        rest_between_rounds_sec INTEGER,
        notes TEXT
      );
    ''');
    raw.execute('''
      CREATE TABLE logged_sets (
        id TEXT NOT NULL PRIMARY KEY,
        session_id TEXT NOT NULL,
        block_id TEXT NOT NULL,
        exercise_id TEXT NOT NULL,
        order_index INTEGER NOT NULL,
        set_type TEXT NOT NULL DEFAULT 'working',
        weight_kg REAL,
        reps INTEGER,
        duration_sec INTEGER,
        distance_m REAL,
        rir REAL,
        rest_sec INTEGER,
        is_complete INTEGER NOT NULL DEFAULT 0,
        completed_at TEXT,
        is_pr INTEGER NOT NULL DEFAULT 0,
        parent_set_id TEXT,
        drop_index INTEGER,
        notes TEXT
      );
    ''');
    raw.execute('''
      CREATE TABLE equipment_profiles (
        id TEXT NOT NULL PRIMARY KEY,
        name TEXT NOT NULL,
        available_json TEXT NOT NULL DEFAULT '[]',
        is_custom INTEGER NOT NULL DEFAULT 1,
        is_active INTEGER NOT NULL DEFAULT 0,
        updated_at TEXT NOT NULL DEFAULT ''
      );
    ''');
    raw.execute('''
      CREATE TABLE user_settings (
        key TEXT NOT NULL PRIMARY KEY,
        value_json TEXT NOT NULL
      );
    ''');
    raw.execute('''
      CREATE TABLE workout_templates (
        id TEXT NOT NULL PRIMARY KEY,
        name TEXT NOT NULL,
        summary TEXT NOT NULL DEFAULT '',
        exercise_ids_json TEXT NOT NULL DEFAULT '[]',
        raw_template_json TEXT
      );
    ''');
    raw.execute('''
      CREATE TABLE body_metrics (
        id TEXT NOT NULL PRIMARY KEY,
        date TEXT NOT NULL,
        weight_kg REAL NOT NULL
      );
    ''');
    raw.execute('''
      CREATE TABLE meal_logs (
        id TEXT NOT NULL PRIMARY KEY,
        date TEXT NOT NULL,
        name TEXT NOT NULL,
        meal_slot TEXT NOT NULL DEFAULT 'meal',
        calories INTEGER NOT NULL DEFAULT 0,
        protein_g INTEGER NOT NULL DEFAULT 0,
        carbs_g INTEGER NOT NULL DEFAULT 0,
        fat_g INTEGER NOT NULL DEFAULT 0
      );
    ''');

    raw.execute(
      "INSERT INTO workout_sessions (id, date, title, status) VALUES ('s1', '2026-01-01', 'Push', 'completed')",
    );
    raw.execute(
      "INSERT INTO workout_blocks (id, session_id, order_index) VALUES ('b1', 's1', 0)",
    );
    raw.execute(
      "INSERT INTO logged_sets (id, session_id, block_id, exercise_id, order_index, weight_kg, reps, is_complete) "
      "VALUES ('st1', 's1', 'b1', 'barbell-bench-press', 0, 80.0, 8, 1)",
    );
    // Intentional orphan set pointing to non-existent session/block.
    raw.execute(
      "INSERT INTO logged_sets (id, session_id, block_id, exercise_id, order_index) "
      "VALUES ('orphan1', 'missing-s', 'missing-b', 'barbell-squat', 0)",
    );
    raw.execute(
      "INSERT INTO equipment_profiles (id, name, is_active) VALUES ('home', 'Home Gym', 1)",
    );
    raw.execute(
      "INSERT INTO body_metrics (id, date, weight_kg) VALUES ('bm1', '2026-01-01', 82.5)",
    );
    raw.execute(
      "INSERT INTO meal_logs (id, date, name, calories) VALUES ('m1', '2026-01-01', 'Eggs', 350)",
    );
    raw.dispose();

    final db = AppDatabase(NativeDatabase(dbFile));
    addTearDown(db.close);

    // Valid rows survive with default timestamps.
    final sessions = await db.select(db.workoutSessions).get();
    expect(sessions.length, 1);
    expect(sessions.first.id, 's1');
    expect(sessions.first.updatedAt, '');

    final sets = await db.select(db.loggedSets).get();
    expect(sets.length, 1);
    expect(sets.first.id, 'st1');

    // Foreign key integrity check passes with zero violations.
    final fkViolations = await db.customSelect('PRAGMA foreign_key_check').get();
    expect(fkViolations, isEmpty);

    // Composite index is used for session set query.
    final plan = await db
        .customSelect(
          "EXPLAIN QUERY PLAN SELECT * FROM logged_sets WHERE session_id = 's1' ORDER BY order_index",
        )
        .get();
    final planText = plan.map((r) => r.data.values.join(' ')).join(' | ');
    expect(planText, contains('idx_logged_sets_session_order'));

    // Deleting session cascades to blocks and sets.
    await (db.delete(db.workoutSessions)..where((t) => t.id.equals('s1'))).go();
    expect(await db.select(db.workoutBlocks).get(), isEmpty);
    expect(await db.select(db.loggedSets).get(), isEmpty);
  });

  test('BackupPayload.fromJson cleanly parses legacy v2 JSON without v3 fields', () {
    final legacyJson = jsonEncode({
      'version': 2,
      'exportedAt': '2026-01-01T00:00:00Z',
      'customExercises': [
        {
          'id': 'custom:cable-fly',
          'name': 'Low Cable Fly',
          'primaryMuscle': 'chest',
        },
      ],
    });
    final payload = BackupPayload.fromJson(jsonDecode(legacyJson) as Map<String, dynamic>);
    expect(payload.customExercises.length, 1);
    expect(payload.customExercises.first.fatigueCost, 2);
    expect(payload.customExercises.first.loadType, 'external');
    expect(payload.customExercises.first.isCompound, isFalse);
    expect(payload.customExercises.first.jointLoad, isEmpty);
    expect(payload.exerciseGymSetups, isEmpty);
  });
}
