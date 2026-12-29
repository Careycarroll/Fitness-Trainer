import 'dart:convert';
import 'dart:io';

import 'package:fitness_trainer/cli/ft_cli_runner.dart';
import 'package:fitness_trainer/data/models/backup_payload.dart';
import 'package:flutter_test/flutter_test.dart';

Directory _resolveDataDir() {
  final direct = Directory('assets/data');
  if (direct.existsSync()) return direct;
  final nested = Directory('flutter_app/assets/data');
  if (nested.existsSync()) return nested;
  throw StateError('Unable to locate assets/data');
}

Directory _resolveLibDir() {
  final direct = Directory('lib');
  if (direct.existsSync()) return direct;
  final nested = Directory('flutter_app/lib');
  if (nested.existsSync()) return nested;
  throw StateError('Unable to locate lib/');
}

void main() {
  late Directory dataDir;
  late Directory tempDir;
  late File backupFile;

  setUp(() async {
    dataDir = _resolveDataDir();
    tempDir = await Directory.systemTemp.createTemp('ft_cli_test_');
    backupFile = File('${tempDir.path}/backup.json');
    final payload = BackupPayload(
      exportedAt: '2026-12-29T12:00:00Z',
      sessions: const [
        BackupSession(
          id: 's1',
          date: '2026-12-29',
          startedAt: '2026-12-29T10:00:00Z',
          completedAt: '2026-12-29T10:45:00Z',
          title: 'Push Day',
          status: 'completed',
        ),
      ],
      blocks: const [
        BackupBlock(id: 'b1', sessionId: 's1', orderIndex: 0, title: 'Bench'),
      ],
      sets: const [
        BackupSet(
          id: 'st1',
          sessionId: 's1',
          blockId: 'b1',
          exerciseId: 'barbell-bench-press',
          orderIndex: 0,
          weightKg: 100,
          reps: 5,
          rir: 2.0,
          isComplete: 1,
          isPr: 1,
        ),
      ],
    );
    await backupFile.writeAsString(payload.toPrettyJson());
  });

  tearDown(() async {
    if (await tempDir.exists()) await tempDir.delete(recursive: true);
  });

  test('help, --version, and invalid usage exit codes', () async {
    final out = StringBuffer();
    final err = StringBuffer();

    expect(await FtCliRunner.run(['help'], stdoutSink: out, stderrSink: err), 0);
    expect(out.toString(), contains('Fitness Trainer CLI'));

    out.clear();
    expect(await FtCliRunner.run(['--version'], stdoutSink: out, stderrSink: err), 0);
    expect(out.toString(), contains('ft-cli'));

    expect(await FtCliRunner.run(['bogus'], stdoutSink: out, stderrSink: err), 64);
    expect(await FtCliRunner.run(['plates'], stdoutSink: out, stderrSink: err), 64);
  });

  test('plan, plates, export (csv + obsidian-dir), stats, and harness subcommands', () async {
    final out = StringBuffer();
    final err = StringBuffer();

    // plan (json)
    expect(
      await FtCliRunner.run(
        ['plan', '--style', 'hypertrophy', '--days', '4', '--weeks', '4', '--seed', '42', '--format', 'json'],
        stdoutSink: out,
        stderrSink: err,
        defaultDataDir: dataDir,
      ),
      0,
    );
    final planJson = jsonDecode(out.toString()) as Map<String, dynamic>;
    expect((planJson['weeks'] as List).length, 4);

    // plates (text + warmup)
    out.clear();
    expect(
      await FtCliRunner.run(
        ['plates', '--weight', '225', '--warmup'],
        stdoutSink: out,
        stderrSink: err,
      ),
      0,
    );
    expect(out.toString(), contains('45 + 45'));
    expect(out.toString(), contains('Warmup Ramp'));

    // export csv to stdout
    out.clear();
    expect(
      await FtCliRunner.run(
        ['export', '--backup', backupFile.path, '--format', 'csv'],
        stdoutSink: out,
        stderrSink: err,
        defaultDataDir: dataDir,
      ),
      0,
    );
    expect(out.toString(), contains('session_date,session_id'));
    expect(out.toString(), contains('Push Day'));

    // export obsidian-dir
    final mdDir = Directory('${tempDir.path}/notes');
    out.clear();
    expect(
      await FtCliRunner.run(
        ['export', '--backup', backupFile.path, '--format', 'obsidian-dir', '--out', mdDir.path],
        stdoutSink: out,
        stderrSink: err,
        defaultDataDir: dataDir,
      ),
      0,
    );
    expect(File('${mdDir.path}/2026-12-29-push-day.md').existsSync(), isTrue);

    // stats json
    out.clear();
    expect(
      await FtCliRunner.run(
        ['stats', '--backup', backupFile.path, '--format', 'json'],
        stdoutSink: out,
        stderrSink: err,
        defaultDataDir: dataDir,
      ),
      0,
    );
    final statsJson = jsonDecode(out.toString()) as Map<String, dynamic>;
    expect(statsJson['completedSessions'], 1);
    expect(statsJson['prCount'], 1);

    // harness jsonl
    out.clear();
    final lines = Stream<String>.fromIterable([
      jsonEncode({'command': 'plates.solve', 'params': {'targetWeight': 135}}),
      jsonEncode({'command': 'bad.cmd'}),
    ]);
    expect(
      await FtCliRunner.run(
        ['harness', '--jsonl'],
        stdoutSink: out,
        stderrSink: err,
        stdinLines: lines,
        defaultDataDir: dataDir,
      ),
      0,
    );
    final jsonlLines = out.toString().trim().split('\n');
    expect(jsonlLines.length, 2);
    expect((jsonDecode(jsonlLines[0]) as Map)['ok'], isTrue);
    expect((jsonDecode(jsonlLines[1]) as Map)['ok'], isFalse);
  });

  test('pure-Dart CLI and core engine files contain zero package:flutter or dart:ui imports', () {
    final libDir = _resolveLibDir();
    final filesToCheck = <File>[
      ...Directory('${libDir.path}/cli').listSync(recursive: true).whereType<File>(),
      File('${libDir.path}/engine/engine_defs.dart'),
      File('${libDir.path}/engine/headless_engine_harness.dart'),
      File('${libDir.path}/engine/planner_engine.dart'),
      File('${libDir.path}/engine/plate_inventory.dart'),
      File('${libDir.path}/engine/progression_engine.dart'),
      File('${libDir.path}/engine/session_export_engine.dart'),
      File('${libDir.path}/engine/sync_merge_engine.dart'),
      File('${libDir.path}/engine/workout_logic.dart'),
    ];
    for (final file in filesToCheck) {
      if (!file.path.endsWith('.dart')) continue;
      final src = file.readAsStringSync();
      expect(
        src,
        isNot(contains('package:flutter')),
        reason: '${file.path} must stay pure Dart',
      );
      expect(
        src,
        isNot(contains('dart:ui')),
        reason: '${file.path} must stay pure Dart',
      );
    }
  });
}
