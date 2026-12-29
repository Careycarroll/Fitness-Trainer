import 'dart:io';

import 'package:fitness_trainer/data/models/backup_payload.dart';
import 'package:fitness_trainer/engine/engine_defs.dart';
import 'package:fitness_trainer/engine/headless_engine_harness.dart';
import 'package:flutter_test/flutter_test.dart';

Directory _resolveDataDir() {
  final direct = Directory('assets/data');
  if (direct.existsSync()) return direct;
  final nested = Directory('flutter_app/assets/data');
  if (nested.existsSync()) return nested;
  throw StateError('Unable to locate assets/data');
}

BackupPayload _sampleBackup({
  String deviceId = 'devA',
  String sessionId = 's1',
  String date = '2026-12-28',
  String updatedAt = '2026-12-28T12:00:00Z',
  Map<String, String> tombstones = const {},
}) =>
    BackupPayload(
      exportedAt: updatedAt,
      deviceId: deviceId,
      tombstones: tombstones,
      sessions: [
        BackupSession(
          id: sessionId,
          date: date,
          startedAt: '${date}T10:00:00Z',
          completedAt: '${date}T10:50:00Z',
          title: 'Upper A',
          status: 'completed',
          updatedAt: updatedAt,
          deviceId: deviceId,
        ),
      ],
      blocks: [
        BackupBlock(
          id: 'b_$sessionId',
          sessionId: sessionId,
          orderIndex: 0,
          blockType: 'straight',
          title: 'Bench',
        ),
      ],
      sets: [
        BackupSet(
          id: 'st_${sessionId}_1',
          sessionId: sessionId,
          blockId: 'b_$sessionId',
          exerciseId: 'barbell-bench-press',
          orderIndex: 0,
          weightKg: 100,
          reps: 5,
          rir: 1.5,
          isComplete: 1,
          isPr: 1,
          updatedAt: updatedAt,
          deviceId: deviceId,
        ),
      ],
    );

void main() {
  late EngineDefs defs;

  setUpAll(() async {
    defs = await EngineDefs.loadFromDirectory(_resolveDataDir());
  });

  test('executes all 7 harness commands deterministically', () {
    // 1. plan.generate
    final planRes = HeadlessEngineHarness.execute(
      {
        'command': 'plan.generate',
        'params': {'styleId': 'hypertrophy', 'daysPerWeek': 4, 'blockWeeks': 4, 'seed': 42},
      },
      defs,
    );
    expect(planRes['ok'], isTrue);
    expect(planRes['schemaVersion'], 1);
    final weeks = (planRes['data'] as Map<String, dynamic>)['weeks'] as List<dynamic>;
    expect(weeks.length, 4);

    // 2. plan.daily_wod
    final wodRes = HeadlessEngineHarness.execute(
      {
        'command': 'plan.daily_wod',
        'params': {'track': 'hiit', 'sessionMinutes': 20, 'seed': 7},
      },
      defs,
    );
    expect(wodRes['ok'], isTrue);
    expect((wodRes['data'] as Map)['description'], isNotEmpty);

    // 3. plates.solve
    final plateRes = HeadlessEngineHarness.execute(
      {
        'command': 'plates.solve',
        'params': {'targetWeight': 225, 'unit': 'lb', 'includeWarmupRamp': true},
      },
      defs,
    );
    expect(plateRes['ok'], isTrue);
    expect((plateRes['data'] as Map)['resolvedWeight'], 225.0);
    expect((plateRes['data'] as Map)['warmupRamp'], isNotEmpty);

    // 4. progression.prescribe
    final rxRes = HeadlessEngineHarness.execute(
      {
        'command': 'progression.prescribe',
        'params': {
          'exerciseId': 'barbell-bench-press',
          'repMin': 6,
          'repMax': 8,
          'targetRir': 2.0,
          'unit': 'lb',
          'history': [
            {'date': '2026-12-20', 'weightKg': 100.0, 'reps': 8, 'rir': 2.0},
          ],
        },
      },
      defs,
    );
    expect(rxRes['ok'], isTrue);
    expect((rxRes['data'] as Map)['action'], 'increaseLoad');

    // 5. fatigue.audit
    final fatRes = HeadlessEngineHarness.execute(
      {
        'command': 'fatigue.audit',
        'params': {
          'backup': _sampleBackup().toJson(),
          'asOfDate': '2026-12-28',
        },
      },
      defs,
    );
    expect(fatRes['ok'], isTrue);
    expect((fatRes['data'] as Map)['completedWorkingSets'], 1);

    // 6. export.session (csv + obsidian_bundle)
    final expCsv = HeadlessEngineHarness.execute(
      {
        'command': 'export.session',
        'params': {'backup': _sampleBackup().toJson(), 'format': 'csv'},
      },
      defs,
    );
    expect(expCsv['ok'], isTrue);
    expect((expCsv['data'] as Map)['content'].toString(), contains('session_date,session_id'));

    final expBundle = HeadlessEngineHarness.execute(
      {
        'command': 'export.session',
        'params': {'backup': _sampleBackup().toJson(), 'format': 'obsidian_bundle'},
      },
      defs,
    );
    expect(expBundle['ok'], isTrue);
    expect((expBundle['data'] as Map)['files'], isA<Map>());

    // 7. sync.merge
    final mergeRes = HeadlessEngineHarness.execute(
      {
        'command': 'sync.merge',
        'params': {
          'local': _sampleBackup(deviceId: 'A', sessionId: 's1').toJson(),
          'remote': _sampleBackup(deviceId: 'B', sessionId: 's2').toJson(),
        },
      },
      defs,
    );
    expect(mergeRes['ok'], isTrue);
    expect((mergeRes['data'] as Map)['sessionsAdded'], 1);
  });

  test('returns structured ok:false errors for invalid commands and params', () {
    final unknown = HeadlessEngineHarness.execute({'command': 'nope.run'}, defs);
    expect(unknown['ok'], isFalse);
    expect(unknown['error'], contains('Unknown command'));

    final badPlates = HeadlessEngineHarness.execute({'command': 'plates.solve'}, defs);
    expect(badPlates['ok'], isFalse);
    expect(badPlates['error'], contains('targetWeight'));

    final emptyCmd = HeadlessEngineHarness.execute({}, defs);
    expect(emptyCmd['ok'], isFalse);
  });
}
