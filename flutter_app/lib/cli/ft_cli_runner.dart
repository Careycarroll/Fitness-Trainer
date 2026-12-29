import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../data/assets/exercise_def.dart';
import '../data/models/backup_payload.dart';
import '../engine/engine_defs.dart';
import '../engine/engine_models.dart';
import '../engine/headless_engine_harness.dart';
import '../engine/planner_engine.dart';
import '../engine/plate_inventory.dart';
import '../engine/session_export_engine.dart';
import '../engine/workout_logic.dart';

/// Standalone pure-Dart CLI runner (`ft-cli`, `#279`).
///
/// Zero Flutter/Drift imports so it runs directly via `dart run bin/ft_cli.dart`
/// or compiled natively via `dart compile exe bin/ft_cli.dart`.
class FtCliRunner {
  static const String version = '0.1.0';
  static const int exitOk = 0;
  static const int exitUsage = 64;
  static const int exitRuntime = 1;

  static Future<int> run(
    List<String> args, {
    StringSink? stdoutSink,
    StringSink? stderrSink,
    Stream<String>? stdinLines,
    Directory? defaultDataDir,
  }) async {
    final out = stdoutSink ?? stdout;
    final err = stderrSink ?? stderr;

    if (args.isEmpty ||
        args.first == 'help' ||
        args.first == '--help' ||
        args.first == '-h') {
      _printUsage(out);
      return exitOk;
    }
    if (args.first == '--version' || args.first == '-v') {
      out.writeln('ft-cli $version');
      return exitOk;
    }

    final command = args.first;
    final parsed = _ParsedArgs.parse(args.sublist(1));
    if (parsed.hasFlag('help') || parsed.hasFlag('h')) {
      _printUsage(out);
      return exitOk;
    }

    try {
      return switch (command) {
        'plan' => await _cmdPlan(parsed, out, err, defaultDataDir),
        'plates' => await _cmdPlates(parsed, out, err),
        'export' => await _cmdExport(parsed, out, err, defaultDataDir),
        'stats' => await _cmdStats(parsed, out, err, defaultDataDir),
        'harness' => await _cmdHarness(parsed, out, err, stdinLines, defaultDataDir),
        _ => () {
            err.writeln('Unknown command: "$command". Run "ft-cli help" for usage.');
            return exitUsage;
          }(),
      };
    } on _UsageException catch (e) {
      err.writeln('Error: ${e.message}');
      err.writeln('Run "ft-cli help" for usage.');
      return exitUsage;
    } catch (e) {
      err.writeln('Error: $e');
      return exitRuntime;
    }
  }

  static Future<EngineDefs> _loadDefs(
    _ParsedArgs parsed,
    Directory? defaultDataDir,
  ) async {
    final override = parsed.option('data-dir');
    Directory? dir;
    if (override != null) {
      dir = Directory(override);
    } else if (defaultDataDir != null) {
      dir = defaultDataDir;
    } else {
      final direct = Directory('assets/data');
      final nested = Directory('flutter_app/assets/data');
      if (direct.existsSync()) {
        dir = direct;
      } else if (nested.existsSync()) {
        dir = nested;
      }
    }
    if (dir == null || !dir.existsSync()) {
      throw StateError(
        'Could not locate assets/data directory. Pass --data-dir <path>.',
      );
    }
    return EngineDefs.loadFromDirectory(dir);
  }

  static Future<int> _cmdPlan(
    _ParsedArgs parsed,
    StringSink out,
    StringSink err,
    Directory? defaultDataDir,
  ) async {
    final defs = await _loadDefs(parsed, defaultDataDir);
    final styleId = parsed.option('style') ?? 'hypertrophy';
    final days = _parseIntOption(parsed, 'days', fallback: 4, min: 1, max: 7);
    final weeks = _parseIntOption(parsed, 'weeks', fallback: 4, min: 1, max: 12);
    final seed = _parseIntOption(parsed, 'seed', fallback: 42);
    final minutes = parsed.option('minutes') != null
        ? _parseIntOption(parsed, 'minutes', fallback: 45, min: 10, max: 180)
        : null;
    final unit = parsed.option('unit') ?? 'lb';
    final format = parsed.option('format') ?? 'text';
    final profileId = parsed.option('profile') ?? 'commercial-gym';
    final availEquip = parsed
        .option('equipment')
        ?.split(',')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toSet();
    final avoidJoints = parsed
            .option('avoid-joints')
            ?.split(',')
            .map((s) => s.trim())
            .where((s) => s.isNotEmpty)
            .toSet() ??
        const <String>{};

    final req = PlanRequest(
      styleId: styleId,
      equipmentProfileId: profileId,
      availableEquipment: availEquip,
      daysPerWeek: days,
      blockWeeks: weeks,
      seed: seed,
      avoidJoints: avoidJoints,
      weightUnit: unit,
      targetSessionMinutes: minutes,
    );
    final prog = PlannerEngine.generate(req, defs);

    if (format == 'json') {
      out.writeln(
        const JsonEncoder.withIndent('  ')
            .convert(HeadlessEngineHarness.serializeProgram(prog)),
      );
      return exitOk;
    }

    out.writeln('${prog.styleName} · ${prog.splitName} (${prog.weeks.length} wk, seed $seed)');
    for (final w in prog.weeks) {
      out.writeln('');
      out.writeln('Week ${w.week}${w.isDeload ? ' [DELOAD]' : ''}${w.phaseLabel.isNotEmpty ? ' — ${w.phaseLabel}' : ''}');
      for (final s in w.sessions) {
        out.writeln('  ${s.dayLabel}${s.estimatedMinutes != null ? ' (~${s.estimatedMinutes}m)' : ''}');
        for (final b in s.blocks) {
          for (final it in b.items) {
            final target = it.reps != null
                ? '${it.setCount}×${it.reps}'
                : (it.durationSec != null ? '${it.setCount}×${it.durationSec}s' : '${it.setCount} sets');
            out.writeln('    - ${it.exerciseName}: $target (RIR ${it.rir}, rest ${it.restSec}s)');
          }
        }
      }
    }
    return exitOk;
  }

  static Future<int> _cmdPlates(
    _ParsedArgs parsed,
    StringSink out,
    StringSink err,
  ) async {
    final weightStr = parsed.option('weight');
    if (weightStr == null) {
      throw _UsageException('Missing required --weight <number>.');
    }
    final targetWeight = double.tryParse(weightStr);
    if (targetWeight == null || targetWeight < 0) {
      throw _UsageException('Invalid --weight value: "$weightStr".');
    }
    final unit = parsed.option('unit') ?? 'lb';
    if (unit != 'lb' && unit != 'kg') {
      throw _UsageException('Invalid --unit "$unit" (expected lb or kg).');
    }

    GymPlateInventory inv = GymPlateInventory(isUnlimited: true);
    final invPath = parsed.option('inventory');
    if (invPath != null) {
      final raw = await File(invPath).readAsString();
      inv = GymPlateInventory.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    }

    final barStr = parsed.option('bar');
    final barWeight = barStr != null
        ? (double.tryParse(barStr) ??
            (throw _UsageException('Invalid --bar value: "$barStr".')))
        : (unit == 'kg' ? inv.barWeightKg : inv.barWeightLb);
    final includeWarmup = parsed.hasFlag('warmup');
    final format = parsed.option('format') ?? 'text';

    final solved = PlateInventoryEngine.solveLoad(
      targetWeight: targetWeight,
      barWeight: barWeight,
      inventory: inv,
      unit: unit,
    );
    final ramp = includeWarmup
        ? PlateInventoryEngine.buildMinimalWarmupRamp(
            workingWeight: targetWeight,
            barWeight: barWeight,
            inventory: inv,
            unit: unit,
          )
        : const <WarmupStep>[];

    if (format == 'json') {
      final map = <String, dynamic>{
        'achievable': solved.achievable,
        'targetWeight': solved.targetWeight,
        'resolvedWeight': solved.resolvedWeight,
        'barWeight': barWeight,
        'unit': unit,
        'formatted': solved.formatted,
        if (solved.note != null) 'note': solved.note,
        'perSide': [
          for (final p in solved.perSide) {'plate': p.plate, 'count': p.count},
        ],
        if (includeWarmup)
          'warmupRamp': [
            for (final st in ramp)
              {
                'weight': st.weight,
                'reps': st.reps,
                'restSec': st.restSec,
                'deltaLabel': st.deltaLabel,
                'platesRemoved': st.platesRemoved,
                'platesAdded': st.platesAdded,
              },
          ],
      };
      out.writeln(const JsonEncoder.withIndent('  ').convert(map));
      return exitOk;
    }

    out.writeln(
      'Target: ${WorkoutLogic.formatNum(targetWeight)} $unit · '
      'Resolved: ${WorkoutLogic.formatNum(solved.resolvedWeight)} $unit '
      '(bar ${WorkoutLogic.formatNum(barWeight)} $unit)',
    );
    out.writeln(solved.formatted);
    if (solved.note != null) {
      out.writeln('Note: ${solved.note}');
    }
    if (includeWarmup && ramp.isNotEmpty) {
      out.writeln('');
      out.writeln('Warmup Ramp:');
      for (final st in ramp) {
        out.writeln(
          '  ${WorkoutLogic.formatNum(st.weight)} $unit × ${st.reps} '
          '(rest ${st.restSec}s) [${st.deltaLabel}]',
        );
      }
    }
    return exitOk;
  }

  static Future<int> _cmdExport(
    _ParsedArgs parsed,
    StringSink out,
    StringSink err,
    Directory? defaultDataDir,
  ) async {
    final backupPath = parsed.option('backup');
    if (backupPath == null) {
      throw _UsageException('Missing required --backup <path.json>.');
    }
    final defs = await _loadDefs(parsed, defaultDataDir);
    final raw = await File(backupPath).readAsString();
    final payload = BackupPayload.fromJson(jsonDecode(raw) as Map<String, dynamic>);

    final format = parsed.option('format') ?? 'csv';
    final outPath = parsed.option('out');
    final opts = ExportOptions(
      weightUnit: parsed.option('unit') ?? 'lb',
      distanceUnit: parsed.option('distance-unit') ?? 'mi',
      includeWarmups: !parsed.hasFlag('no-warmups'),
    );
    final sessions = HeadlessEngineHarness.exportableSessionsFromBackup(
      payload,
      defs,
      sinceDate: parsed.option('since'),
    );

    if (format == 'csv') {
      final csv = SessionExportEngine.toCsv(sessions, options: opts);
      if (outPath != null) {
        await File(outPath).writeAsString(csv);
        out.writeln('Exported ${sessions.length} session(s) to $outPath');
      } else {
        out.write(csv);
      }
      return exitOk;
    }

    if (format == 'obsidian') {
      final md = SessionExportEngine.toCombinedObsidianMarkdown(
        sessions,
        options: opts,
      );
      if (outPath != null) {
        await File(outPath).writeAsString(md);
        out.writeln('Exported ${sessions.length} session(s) to $outPath');
      } else {
        out.write(md);
      }
      return exitOk;
    }

    if (format == 'obsidian-dir') {
      if (outPath == null) {
        throw _UsageException('--out <dir> is required for --format obsidian-dir.');
      }
      final dir = Directory(outPath);
      if (!await dir.exists()) {
        await dir.create(recursive: true);
      }
      final bundle = SessionExportEngine.toObsidianBundle(sessions, options: opts);
      for (final entry in bundle.entries) {
        await File('${dir.path}/${entry.key}').writeAsString(entry.value);
      }
      out.writeln('Wrote ${bundle.length} Obsidian note(s) to ${dir.path}');
      return exitOk;
    }

    throw _UsageException(
      'Invalid --format "$format" (expected csv, obsidian, or obsidian-dir).',
    );
  }

  static Future<int> _cmdStats(
    _ParsedArgs parsed,
    StringSink out,
    StringSink err,
    Directory? defaultDataDir,
  ) async {
    final backupPath = parsed.option('backup');
    if (backupPath == null) {
      throw _UsageException('Missing required --backup <path.json>.');
    }
    final defs = await _loadDefs(parsed, defaultDataDir);
    final raw = await File(backupPath).readAsString();
    final payload = BackupPayload.fromJson(jsonDecode(raw) as Map<String, dynamic>);

    final unit = parsed.option('unit') ?? 'lb';
    final days = _parseIntOption(parsed, 'days', fallback: 30, min: 1, max: 3650);
    final format = parsed.option('format') ?? 'text';

    var latestDate = '';
    for (final s in payload.sessions) {
      if (s.status == 'completed' && s.date.compareTo(latestDate) > 0) {
        latestDate = s.date;
      }
    }
    final refDate = DateTime.tryParse(latestDate) ?? DateTime.now().toUtc();
    final cutoffIso = _isoDate(refDate.subtract(Duration(days: days - 1)));
    final weekCutoffIso = _isoDate(refDate.subtract(const Duration(days: 6)));

    final completedSessions = payload.sessions
        .where((s) => s.status == 'completed' && s.date.compareTo(cutoffIso) >= 0)
        .toList();
    final sessionDates = {for (final s in completedSessions) s.id: s.date};
    final exById = <String, ExerciseDef>{
      for (final e in defs.exercises) e.id: e,
    };
    final exNames = <String, String>{
      for (final e in defs.exercises) e.id: e.name,
      for (final c in payload.customExercises) c.id: c.name,
    };

    var totalVolumeDisp = 0.0;
    var totalSets = 0;
    var prCount = 0;
    final bestE1rmKg = <String, double>{};
    final weeklyMuscleSets = <String, double>{};

    for (final st in payload.sets) {
      if (st.isComplete != 1) continue;
      final date = sessionDates[st.sessionId];
      if (date == null) continue;
      totalSets++;
      if (st.isPr == 1) prCount++;

      final ex = exById[st.exerciseId];
      if (st.weightKg != null && st.reps != null && st.reps! > 0) {
        final mult = WorkoutLogic.volumeLoadMultiplier(ex);
        totalVolumeDisp +=
            WorkoutLogic.kgToDisplay(st.weightKg, unit) * st.reps! * mult;
        final est = WorkoutLogic.estimate1RmKg(
          st.weightKg!,
          st.reps!,
          rir: st.rir,
        );
        if (est > (bestE1rmKg[st.exerciseId] ?? 0.0)) {
          bestE1rmKg[st.exerciseId] = est;
        }
      }

      if (st.setType != 'warmup' && date.compareTo(weekCutoffIso) >= 0 && ex != null) {
        for (final m in ex.primaryMuscles) {
          weeklyMuscleSets[m] = (weeklyMuscleSets[m] ?? 0.0) + 1.0;
        }
        for (final m in ex.secondaryMuscles) {
          weeklyMuscleSets[m] = (weeklyMuscleSets[m] ?? 0.0) + 0.5;
        }
      }
    }

    final topPrs = bestE1rmKg.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final musclesSorted = weeklyMuscleSets.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    if (format == 'json') {
      final json = {
        'windowDays': days,
        'windowStart': cutoffIso,
        'windowEnd': _isoDate(refDate),
        'unit': unit,
        'completedSessions': completedSessions.length,
        'completedSets': totalSets,
        'prCount': prCount,
        'totalVolume': totalVolumeDisp.round(),
        'topE1rms': [
          for (final e in topPrs.take(10))
            {
              'exerciseId': e.key,
              'exerciseName': exNames[e.key] ?? e.key,
              'e1rm': double.parse(
                WorkoutLogic.kgToDisplay(e.value, unit).toStringAsFixed(1),
              ),
            },
        ],
        'weeklyMuscleSets': {
          for (final e in musclesSorted)
            e.key: double.parse(e.value.toStringAsFixed(1)),
        },
      };
      out.writeln(const JsonEncoder.withIndent('  ').convert(json));
      return exitOk;
    }

    out.writeln(
      'Stats (last $days days: $cutoffIso → ${_isoDate(refDate)})',
    );
    out.writeln('  Completed sessions: ${completedSessions.length}');
    out.writeln('  Completed sets:     $totalSets');
    out.writeln('  Total volume:       ${totalVolumeDisp.round()} $unit');
    out.writeln('  PRs hit:            $prCount');
    if (topPrs.isNotEmpty) {
      out.writeln('');
      out.writeln('Top Estimated 1RMs:');
      for (final e in topPrs.take(5)) {
        out.writeln(
          '  - ${exNames[e.key] ?? e.key}: '
          '${WorkoutLogic.kgToDisplay(e.value, unit).toStringAsFixed(1)} $unit',
        );
      }
    }
    if (musclesSorted.isNotEmpty) {
      out.writeln('');
      out.writeln('7-Day Muscle Sets:');
      for (final e in musclesSorted.take(8)) {
        out.writeln('  - ${e.key}: ${e.value.toStringAsFixed(1)} sets');
      }
    }
    return exitOk;
  }

  static Future<int> _cmdHarness(
    _ParsedArgs parsed,
    StringSink out,
    StringSink err,
    Stream<String>? stdinLines,
    Directory? defaultDataDir,
  ) async {
    final defs = await _loadDefs(parsed, defaultDataDir);
    final inputPath = parsed.option('input');
    final jsonl = parsed.hasFlag('jsonl');

    if (jsonl) {
      final stream = inputPath != null
          ? File(inputPath)
              .openRead()
              .transform(utf8.decoder)
              .transform(const LineSplitter())
          : (stdinLines ??
              stdin.transform(utf8.decoder).transform(const LineSplitter()));
      await for (final line in stream) {
        final trimmed = line.trim();
        if (trimmed.isEmpty) continue;
        final res = _executeHarnessLine(trimmed, defs);
        out.writeln(jsonEncode(res));
      }
      return exitOk;
    }

    final String raw;
    if (inputPath != null) {
      raw = await File(inputPath).readAsString();
    } else if (stdinLines != null) {
      final buf = StringBuffer();
      await for (final line in stdinLines) {
        buf.writeln(line);
      }
      raw = buf.toString();
    } else {
      raw = await stdin.transform(utf8.decoder).join();
    }

    final res = _executeHarnessLine(raw.trim(), defs);
    out.writeln(const JsonEncoder.withIndent('  ').convert(res));
    return (res['ok'] == true) ? exitOk : exitRuntime;
  }

  static Map<String, dynamic> _executeHarnessLine(
    String raw,
    EngineDefs defs,
  ) {
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        return {
          'ok': false,
          'schemaVersion': HeadlessEngineHarness.schemaVersion,
          'command': '',
          'error': 'Harness input must be a JSON object.',
        };
      }
      return HeadlessEngineHarness.execute(
        decoded.map((k, v) => MapEntry(k.toString(), v)),
        defs,
      );
    } catch (e) {
      return {
        'ok': false,
        'schemaVersion': HeadlessEngineHarness.schemaVersion,
        'command': '',
        'error': 'Invalid JSON input: $e',
      };
    }
  }

  static int _parseIntOption(
    _ParsedArgs parsed,
    String key, {
    required int fallback,
    int? min,
    int? max,
  }) {
    final raw = parsed.option(key);
    if (raw == null) return fallback;
    final val = int.tryParse(raw);
    if (val == null) {
      throw _UsageException('Invalid --$key value: "$raw" (expected integer).');
    }
    if (min != null && val < min) {
      throw _UsageException('--$key must be >= $min (got $val).');
    }
    if (max != null && val > max) {
      throw _UsageException('--$key must be <= $max (got $val).');
    }
    return val;
  }

  static String _isoDate(DateTime dt) =>
      '${dt.year.toString().padLeft(4, '0')}-'
      '${dt.month.toString().padLeft(2, '0')}-'
      '${dt.day.toString().padLeft(2, '0')}';

  static void _printUsage(StringSink out) {
    out.writeln('''
Fitness Trainer CLI (ft-cli $version)

Usage:
  ft-cli <command> [options]

Commands:
  plan      Generate a deterministic workout plan (--style, --days, --weeks, --equipment, --profile, --avoid-joints, --minutes, --seed, --unit, --format text|json)
  plates    Solve barbell plates & optional warmup ramp (--weight <num>, --bar <num>, --unit lb|kg, --inventory <path.json>, --warmup, --format text|json)
  export    Export completed sessions from a backup JSON (--backup <path.json>, --format csv|obsidian|obsidian-dir, --out <path>, --unit lb|kg, --distance-unit mi|km|m, --since YYYY-MM-DD, --no-warmups)
  stats     Print volume, PRs, e1RMs, and 7-day muscle sets (--backup <path.json>, --unit lb|kg, --days <int>, --format text|json)
  harness   Execute HeadlessEngineHarness JSON request(s) (--input <path.json>, --jsonl)
  help      Show this usage guide
  --version Print version

Global options:
  --data-dir <path>   Override path to assets/data directory
''');
  }
}

class _UsageException implements Exception {
  const _UsageException(this.message);
  final String message;
}

class _ParsedArgs {
  final Map<String, String> options;
  final Set<String> flags;

  const _ParsedArgs(this.options, this.flags);

  String? option(String name) => options[name];
  bool hasFlag(String name) => flags.contains(name);

  static _ParsedArgs parse(List<String> args) {
    final options = <String, String>{};
    final flags = <String>{};
    for (var i = 0; i < args.length; i++) {
      final token = args[i];
      if (token.startsWith('--')) {
        final body = token.substring(2);
        final eq = body.indexOf('=');
        if (eq >= 0) {
          options[body.substring(0, eq)] = body.substring(eq + 1);
          continue;
        }
        final nextIsValue = i + 1 < args.length && !args[i + 1].startsWith('-');
        if (nextIsValue && !_booleanFlags.contains(body)) {
          options[body] = args[++i];
        } else {
          flags.add(body);
        }
      } else if (token.startsWith('-') && token.length == 2) {
        flags.add(token.substring(1));
      }
    }
    return _ParsedArgs(options, flags);
  }

  static const Set<String> _booleanFlags = {
    'warmup',
    'no-warmups',
    'jsonl',
    'help',
  };
}
