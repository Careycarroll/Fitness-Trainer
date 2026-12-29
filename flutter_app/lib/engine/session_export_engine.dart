/// Pure-Dart RFC-4180 CSV and Obsidian Markdown session exporters (`#246`).
///
/// Zero Flutter/Drift imports so standalone CLI tools (`ft-cli`, `#279`) can
/// reuse the exact same formatting logic.
class ExportableSet {
  final int orderIndex;
  final String exerciseId;
  final String setType;
  final double? weightKg;
  final int? reps;
  final int? durationSec;
  final double? distanceM;
  final double? rir;
  final bool isComplete;
  final bool isPr;
  final String? notes;

  const ExportableSet({
    required this.orderIndex,
    required this.exerciseId,
    this.setType = 'working',
    this.weightKg,
    this.reps,
    this.durationSec,
    this.distanceM,
    this.rir,
    this.isComplete = true,
    this.isPr = false,
    this.notes,
  });
}

class ExportableBlock {
  final int orderIndex;
  final String blockType;
  final String? title;
  final int? timeCapSec;
  final int? roundsTarget;
  final int? roundsCompleted;
  final int? extraReps;
  final int? durationSec;
  final List<ExportableSet> sets;

  const ExportableBlock({
    required this.orderIndex,
    this.blockType = 'straight',
    this.title,
    this.timeCapSec,
    this.roundsTarget,
    this.roundsCompleted,
    this.extraReps,
    this.durationSec,
    this.sets = const [],
  });
}

class ExportableSession {
  final String id;
  final String date;
  final String title;
  final String status;
  final String? location;
  final String? startedAt;
  final String? completedAt;
  final double? sessionRpe;
  final double? bodyweightKg;
  final String? notes;
  final List<ExportableBlock> blocks;
  final Map<String, String> exerciseNames;
  final Map<String, String> exercisePrimaryMuscles;

  const ExportableSession({
    required this.id,
    required this.date,
    required this.title,
    this.status = 'completed',
    this.location,
    this.startedAt,
    this.completedAt,
    this.sessionRpe,
    this.bodyweightKg,
    this.notes,
    this.blocks = const [],
    this.exerciseNames = const {},
    this.exercisePrimaryMuscles = const {},
  });
}

class ExportOptions {
  final String weightUnit;
  final String distanceUnit;
  final bool includeWarmups;
  final String obsidianTagPrefix;

  const ExportOptions({
    this.weightUnit = 'lb',
    this.distanceUnit = 'mi',
    this.includeWarmups = true,
    this.obsidianTagPrefix = 'fitness/workout',
  });
}

abstract final class SessionExportEngine {
  static const double _kgToLb = 2.2046226218;
  static const double _metersPerMile = 1609.344;
  static const double _metersPerKm = 1000.0;

  static const String csvHeader =
      'session_date,session_id,session_title,location,block_index,block_type,'
      'exercise_id,exercise_name,set_index,set_type,weight,weight_unit,reps,'
      'duration_sec,distance,distance_unit,rir,rpe_session,is_pr,notes';

  /// Generates RFC-4180 CSV across [sessions] sorted chronologically.
  static String toCsv(
    List<ExportableSession> sessions, {
    ExportOptions options = const ExportOptions(),
  }) {
    final buf = StringBuffer()..writeln(csvHeader);
    final sortedSessions = _sortSessions(sessions);

    for (final s in sortedSessions) {
      final blocks = List<ExportableBlock>.from(s.blocks)
        ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
      for (final b in blocks) {
        final sets = List<ExportableSet>.from(b.sets)
          ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
        for (final st in sets) {
          if (!options.includeWarmups && st.setType == 'warmup') continue;
          final exName = _resolveExerciseName(s, st.exerciseId);
          final wt = st.weightKg != null
              ? _formatDecimal(_convertWeight(st.weightKg!, options.weightUnit))
              : '';
          final dist = st.distanceM != null
              ? _formatDecimal(
                  _convertDistance(st.distanceM!, options.distanceUnit),
                )
              : '';
          final row = <String>[
            s.date,
            s.id,
            s.title,
            s.location ?? '',
            '${b.orderIndex}',
            b.blockType,
            st.exerciseId,
            exName,
            '${st.orderIndex}',
            st.setType,
            wt,
            options.weightUnit,
            st.reps != null ? '${st.reps}' : '',
            st.durationSec != null ? '${st.durationSec}' : '',
            dist,
            options.distanceUnit,
            st.rir != null ? _formatDecimal(st.rir!) : '',
            s.sessionRpe != null ? _formatDecimal(s.sessionRpe!) : '',
            st.isPr ? '1' : '0',
            st.notes ?? '',
          ];
          buf.writeln(row.map(_escapeCsv).join(','));
        }
      }
    }
    return buf.toString();
  }

  /// Generates an Obsidian-ready Markdown note with YAML frontmatter & tables.
  static String toObsidianMarkdown(
    ExportableSession session, {
    ExportOptions options = const ExportOptions(),
  }) {
    final blocks = List<ExportableBlock>.from(session.blocks)
      ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));

    final includedSets = <ExportableSet>[];
    final muscles = <String>{};
    double totalVolume = 0.0;
    int workingSets = 0;
    int prs = 0;

    for (final b in blocks) {
      final sets = List<ExportableSet>.from(b.sets)
        ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
      for (final st in sets) {
        if (!options.includeWarmups && st.setType == 'warmup') continue;
        includedSets.add(st);
        final m = session.exercisePrimaryMuscles[st.exerciseId];
        if (m != null && m.trim().isNotEmpty) {
          muscles.add(m.trim().toLowerCase().replaceAll(' ', '_'));
        }
        if (st.setType != 'warmup') {
          workingSets++;
        }
        if (st.isPr) prs++;
        if (st.weightKg != null && st.reps != null && st.reps! > 0) {
          totalVolume +=
              _convertWeight(st.weightKg!, options.weightUnit) * st.reps!;
        }
      }
    }

    final durationMin = _computeDurationMin(session.startedAt, session.completedAt);
    final sortedMuscles = muscles.toList()..sort();
    final volRounded = totalVolume.round();

    final buf = StringBuffer()
      ..writeln('---')
      ..writeln('date: ${session.date}')
      ..writeln('title: "${_escapeYaml(session.title)}"')
      ..writeln('status: ${session.status}');
    if (session.location != null && session.location!.trim().isNotEmpty) {
      buf.writeln('location: "${_escapeYaml(session.location!.trim())}"');
    }
    if (durationMin != null) {
      buf.writeln('duration_min: $durationMin');
    }
    if (session.sessionRpe != null) {
      buf.writeln('session_rpe: ${session.sessionRpe!.toStringAsFixed(1)}');
    }
    if (session.bodyweightKg != null) {
      buf.writeln(
        'bodyweight_${options.weightUnit}: '
        '${_formatDecimal(_convertWeight(session.bodyweightKg!, options.weightUnit))}',
      );
    }
    buf
      ..writeln('total_volume_${options.weightUnit}: $volRounded')
      ..writeln('working_sets: $workingSets')
      ..writeln('prs: $prs')
      ..writeln('tags:')
      ..writeln('  - ${options.obsidianTagPrefix}');
    for (final m in sortedMuscles) {
      buf.writeln('  - fitness/muscle/$m');
    }
    buf
      ..writeln('---')
      ..writeln()
      ..writeln('# ${session.title} — ${session.date}')
      ..writeln();

    final summaryParts = <String>[
      if (durationMin != null) '**Duration:** $durationMin min',
      '**Volume:** $volRounded ${options.weightUnit}',
      '**Working sets:** $workingSets',
      '**PRs:** $prs',
    ];
    buf
      ..writeln('> [!summary] Session Summary')
      ..writeln('> ${summaryParts.join(' · ')}')
      ..writeln();

    for (var i = 0; i < blocks.length; i++) {
      final b = blocks[i];
      final sets = List<ExportableSet>.from(b.sets)
        ..sort((a, b) => a.orderIndex.compareTo(b.orderIndex));
      final visibleSets = options.includeWarmups
          ? sets
          : sets.where((st) => st.setType != 'warmup').toList();

      final headingLabel = _blockHeadingLabel(session, b, visibleSets);
      buf
        ..writeln('## Block ${i + 1}: $headingLabel')
        ..writeln();

      final isConditioning = const {
        'amrap',
        'emom',
        'for_time',
        'tabata',
      }.contains(b.blockType);

      if (isConditioning) {
        final meta = <String>[
          '**Format:** ${b.blockType.toUpperCase()}',
          if (b.timeCapSec != null) '**Time cap:** ${_formatClock(b.timeCapSec!)}',
          if (b.roundsTarget != null) '**Target rounds:** ${b.roundsTarget}',
          if (b.roundsCompleted != null)
            '**Completed:** ${b.roundsCompleted}'
                '${b.extraReps != null && b.extraReps! > 0 ? ' + ${b.extraReps} reps' : ''} rounds',
          if (b.durationSec != null) '**Time:** ${_formatClock(b.durationSec!)}',
        ];
        buf
          ..writeln(meta.join(' · '))
          ..writeln();
      }

      if (visibleSets.isEmpty) {
        buf
          ..writeln('_No logged sets._')
          ..writeln();
        continue;
      }

      buf
        ..writeln('| Exercise | Set | Type | Load | Reps / Time | RIR | PR | Notes |')
        ..writeln('| --- | --- | --- | --- | --- | --- | --- | --- |');

      for (var sIdx = 0; sIdx < visibleSets.length; sIdx++) {
        final st = visibleSets[sIdx];
        final exName = _sanitizeWikiLink(_resolveExerciseName(session, st.exerciseId));
        final loadStr = st.weightKg != null
            ? '${_formatDecimal(_convertWeight(st.weightKg!, options.weightUnit))} ${options.weightUnit}'
            : 'BW';
        final repsTime = _formatRepsOrTime(st, options.distanceUnit);
        final rirStr = st.rir != null ? _formatDecimal(st.rir!) : '—';
        final prStr = st.isPr ? '★ PR' : '';
        final noteStr = (st.notes ?? '').replaceAll('|', r'\|').replaceAll('\n', ' ').trim();
        buf.writeln(
          '| [[$exName]] | ${sIdx + 1} | ${st.setType} | $loadStr | $repsTime | $rirStr | $prStr | $noteStr |',
        );
      }
      buf.writeln();
    }

    if (session.notes != null && session.notes!.trim().isNotEmpty) {
      buf
        ..writeln('## Notes')
        ..writeln()
        ..writeln(session.notes!.trim())
        ..writeln();
    }

    return buf.toString();
  }

  /// Generates individual `YYYY-MM-DD-<slug>.md` notes for each session,
  /// disambiguating same-day slug collisions with `-2`, `-3`, etc.
  static Map<String, String> toObsidianBundle(
    List<ExportableSession> sessions, {
    ExportOptions options = const ExportOptions(),
  }) {
    final sorted = _sortSessions(sessions);
    final result = <String, String>{};
    final usedCounts = <String, int>{};

    for (final s in sorted) {
      final base = '${s.date}-${_slugify(s.title)}';
      final nextCount = (usedCounts[base] ?? 0) + 1;
      usedCounts[base] = nextCount;
      final fileName = nextCount == 1 ? '$base.md' : '$base-$nextCount.md';
      result[fileName] = toObsidianMarkdown(s, options: options);
    }
    return result;
  }

  /// Combines multiple sessions into a single Markdown document for quick share.
  static String toCombinedObsidianMarkdown(
    List<ExportableSession> sessions, {
    ExportOptions options = const ExportOptions(),
  }) {
    final sorted = _sortSessions(sessions);
    if (sorted.isEmpty) {
      return '# Fitness Trainer Export\n\n_No completed workouts to export._\n';
    }
    return sorted
        .map((s) => toObsidianMarkdown(s, options: options).trimRight())
        .join('\n\n---\n\n');
  }

  static List<ExportableSession> _sortSessions(List<ExportableSession> sessions) {
    final copy = List<ExportableSession>.from(sessions);
    copy.sort((a, b) {
      final byDate = a.date.compareTo(b.date);
      if (byDate != 0) return byDate;
      final byStart = (a.startedAt ?? '').compareTo(b.startedAt ?? '');
      if (byStart != 0) return byStart;
      return a.id.compareTo(b.id);
    });
    return copy;
  }

  static String _resolveExerciseName(ExportableSession s, String exerciseId) =>
      s.exerciseNames[exerciseId] ?? exerciseId;

  static String _blockHeadingLabel(
    ExportableSession session,
    ExportableBlock block,
    List<ExportableSet> sets,
  ) {
    final rawTitle = block.title?.trim();
    if (rawTitle != null && rawTitle.isNotEmpty) return rawTitle;
    if (block.blockType != 'straight') {
      return block.blockType.toUpperCase().replaceAll('_', ' ');
    }
    if (sets.isNotEmpty) {
      return _resolveExerciseName(session, sets.first.exerciseId);
    }
    return 'Block';
  }

  static String _formatRepsOrTime(ExportableSet st, String distanceUnit) {
    final parts = <String>[];
    if (st.reps != null) parts.add('${st.reps} reps');
    if (st.durationSec != null) parts.add(_formatClock(st.durationSec!));
    if (st.distanceM != null) {
      parts.add('${_formatDecimal(_convertDistance(st.distanceM!, distanceUnit))} $distanceUnit');
    }
    return parts.isEmpty ? '—' : parts.join(' / ');
  }

  static int? _computeDurationMin(String? startedAt, String? completedAt) {
    if (startedAt == null || completedAt == null) return null;
    final s = DateTime.tryParse(startedAt);
    final c = DateTime.tryParse(completedAt);
    if (s == null || c == null) return null;
    final mins = c.difference(s).inMinutes;
    if (mins <= 0) return null;
    return mins > 360 ? 360 : mins;
  }

  static double _convertWeight(double kg, String unit) =>
      unit == 'kg' ? kg : kg * _kgToLb;

  static double _convertDistance(double meters, String unit) => switch (unit) {
        'mi' => meters / _metersPerMile,
        'km' => meters / _metersPerKm,
        _ => meters,
      };

  static String _formatDecimal(double value) {
    final rounded = (value * 100).round() / 100.0;
    if (rounded == rounded.roundToDouble()) return rounded.round().toString();
    var str = rounded.toStringAsFixed(2);
    while (str.contains('.') && str.endsWith('0')) {
      str = str.substring(0, str.length - 1);
    }
    if (str.endsWith('.')) str = str.substring(0, str.length - 1);
    return str;
  }

  static String _formatClock(int totalSec) {
    final safe = totalSec < 0 ? 0 : totalSec;
    final m = safe ~/ 60;
    final s = safe % 60;
    return '$m:${s.toString().padLeft(2, '0')}';
  }

  static String _escapeCsv(String field) {
    final needsQuotes = field.contains(',') ||
        field.contains('"') ||
        field.contains('\n') ||
        field.contains('\r');
    if (!needsQuotes) return field;
    return '"${field.replaceAll('"', '""')}"';
  }

  static String _escapeYaml(String value) =>
      value.replaceAll(r'\', r'\\').replaceAll('"', r'\"').replaceAll('\n', ' ');

  static String _sanitizeWikiLink(String name) =>
      name.replaceAll(RegExp(r'[/\\:*?"<>|]'), '').trim();

  static String _slugify(String title) {
    final slug = title
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    return slug.isEmpty ? 'workout' : slug;
  }
}
