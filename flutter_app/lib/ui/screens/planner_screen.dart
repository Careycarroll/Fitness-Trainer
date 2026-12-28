import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../data/db/app_database.dart';
import '../../engine/engine_defs.dart';
import '../../engine/engine_models.dart';
import '../../engine/planner_engine.dart';
import '../../providers/app_providers.dart';
import '../../providers/engine_providers.dart';
import '../../providers/feature_providers.dart';
import '../../providers/session_providers.dart';
import '../../providers/settings_provider.dart';

const _uuid = Uuid();

Future<void> _persistGeneratedSessions({
  required WidgetRef ref,
  required List<GeneratedSession> sessions,
  required DateTime startDate,
  required String source,
  required String status,
  String? planId,
  int daySpacing = 2,
}) async {
  final repo = ref.read(dataRepositoryProvider);
  final sessRows = <WorkoutSessionsCompanion>[];
  final blockRows = <WorkoutBlocksCompanion>[];
  final setRows = <LoggedSetsCompanion>[];

  for (var sIdx = 0; sIdx < sessions.length; sIdx++) {
    final s = sessions[sIdx];
    final date = startDate.add(Duration(days: sIdx * daySpacing));
    final sessId = 'sess_${_uuid.v4().substring(0, 8)}';
    sessRows.add(
      WorkoutSessionsCompanion.insert(
        id: sessId,
        date: formatIsoDate(date),
        startedAt: status == 'in_progress'
            ? Value(DateTime.now().toUtc().toIso8601String())
            : const Value(null),
        title: s.dayLabel,
        source: Value(source),
        status: Value(status),
        planId: Value(planId),
      ),
    );
    var setOrder = 0;
    for (var bIdx = 0; bIdx < s.blocks.length; bIdx++) {
      final blk = s.blocks[bIdx];
      final blkId = 'blk_${_uuid.v4().substring(0, 8)}';
      blockRows.add(
        WorkoutBlocksCompanion.insert(
          id: blkId,
          sessionId: sessId,
          orderIndex: bIdx,
          blockType: Value(blk.blockType),
          title: Value(blk.title),
          timeCapSec: Value(blk.timeCapSec),
          roundsTarget: Value(blk.roundsTarget),
        ),
      );
      for (final item in blk.items) {
        for (var r = 0; r < item.setCount; r++) {
          setRows.add(
            LoggedSetsCompanion.insert(
              id: 'set_${_uuid.v4().substring(0, 8)}',
              sessionId: sessId,
              blockId: blkId,
              exerciseId: item.exerciseId,
              orderIndex: setOrder++,
              reps: Value(item.reps),
              durationSec: Value(item.durationSec),
              restSec: Value(item.restSec),
              rir: Value(item.rir.toDouble()),
            ),
          );
        }
      }
    }
  }

  if (sessRows.isNotEmpty) await repo.upsertSessions(sessRows);
  if (blockRows.isNotEmpty) await repo.upsertBlocks(blockRows);
  if (setRows.isNotEmpty) await repo.upsertSets(setRows);
}

class PlannerScreen extends ConsumerWidget {
  const PlannerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final defsAsync = ref.watch(engineDefsProvider);

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Plan'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Builder'),
              Tab(text: 'Daily WOD'),
              Tab(text: 'Presets'),
            ],
          ),
        ),
        body: defsAsync.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Failed to load planner data: $e')),
          data: (defs) => TabBarView(
            children: [
              _ProgramBuilderTab(defs: defs),
              _DailyWodTab(defs: defs),
              _ClassicPresetsTab(defs: defs),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProgramBuilderTab extends ConsumerStatefulWidget {
  const _ProgramBuilderTab({required this.defs});
  final EngineDefs defs;

  @override
  ConsumerState<_ProgramBuilderTab> createState() => _ProgramBuilderTabState();
}

class _ProgramBuilderTabState extends ConsumerState<_ProgramBuilderTab> {
  String _styleId = 'hypertrophy';
  String? _splitId;
  int _daysPerWeek = 4;
  int _blockWeeks = 4;
  int _skillLevel = 2;
  int _liftVariance = 50;
  DateTime _startDate = DateTime.now();
  GeneratedProgram? _preview;
  int _selectedWeekIdx = 0;

  @override
  void initState() {
    super.initState();
    if (widget.defs.styles.isNotEmpty &&
        !widget.defs.styles.any((s) => s.id == _styleId)) {
      _styleId = widget.defs.styles.first.id;
    }
  }

  void _generate() {
    final prefs = ref.read(appPreferencesProvider);
    final activeProfile = ref.read(activeProfileProvider);
    final profileId = activeProfile?.id ??
        (widget.defs.equipmentProfiles.isNotEmpty
            ? widget.defs.equipmentProfiles.first.id
            : 'commercial-gym');

    final prog = PlannerEngine.generate(
      PlanRequest(
        styleId: _styleId,
        splitId: _splitId,
        equipmentProfileId: profileId,
        daysPerWeek: _daysPerWeek,
        blockWeeks: _blockWeeks,
        skillLevel: _skillLevel,
        liftVariance: _liftVariance,
        avoidJoints: prefs.avoidJoints.toSet(),
        seed: DateTime.now().millisecondsSinceEpoch & 0x7FFFFFFF,
      ),
      widget.defs,
    );
    setState(() {
      _preview = prog;
      _selectedWeekIdx = 0;
    });
  }

  Future<void> _schedule() async {
    final prog = _preview;
    if (prog == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final startIso = formatIsoDate(_startDate);
    final replace = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Schedule to Calendar'),
        content: Text('Schedule ${prog.weeks.length} weeks starting $startIso?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Keep Existing'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Replace Planned'),
          ),
        ],
      ),
    );
    if (replace == null) return;
    if (replace) {
      await ref.read(dataRepositoryProvider).deletePlannedSessionsFrom(startIso);
    }
    final allSessions = prog.weeks.expand((w) => w.sessions).toList();
    await _persistGeneratedSessions(
      ref: ref,
      sessions: allSessions,
      startDate: _startDate,
      source: 'planner',
      status: 'planned',
      planId: 'plan_${_uuid.v4().substring(0, 8)}',
    );
    if (!mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text('Scheduled ${allSessions.length} workouts.'),
        action: SnackBarAction(
          label: 'View Calendar',
          onPressed: () => context.go('/'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeProfile = ref.watch(activeProfileProvider);
    final week = _preview != null && _preview!.weeks.isNotEmpty
        ? _preview!.weeks[_selectedWeekIdx.clamp(0, _preview!.weeks.length - 1)]
        : null;

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Equipment: ${activeProfile?.name ?? "Default"}',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    TextButton(
                      onPressed: () => context.go('/settings'),
                      child: const Text('Change'),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: widget.defs.styles.any((s) => s.id == _styleId)
                      ? _styleId
                      : (widget.defs.styles.isNotEmpty ? widget.defs.styles.first.id : null),
                  decoration: const InputDecoration(
                    labelText: 'Training Style',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: widget.defs.styles
                      .map((s) => DropdownMenuItem(value: s.id, child: Text(s.name)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _styleId = v);
                  },
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String?>(
                  value: _splitId,
                  decoration: const InputDecoration(
                    labelText: 'Split (Auto if blank)',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: [
                    const DropdownMenuItem<String?>(value: null, child: Text('Auto')),
                    ...widget.defs.splits
                        .map((s) => DropdownMenuItem<String?>(value: s.id, child: Text(s.name))),
                  ],
                  onChanged: (v) => setState(() => _splitId = v),
                ),
                const SizedBox(height: 10),
                Text('Days / Week: $_daysPerWeek'),
                SegmentedButton<int>(
                  segments: const [
                    ButtonSegment(value: 2, label: Text('2')),
                    ButtonSegment(value: 3, label: Text('3')),
                    ButtonSegment(value: 4, label: Text('4')),
                    ButtonSegment(value: 5, label: Text('5')),
                    ButtonSegment(value: 6, label: Text('6')),
                  ],
                  selected: {_daysPerWeek},
                  onSelectionChanged: (s) => setState(() => _daysPerWeek = s.first),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: SegmentedButton<int>(
                        segments: const [
                          ButtonSegment(value: 4, label: Text('4 wk')),
                          ButtonSegment(value: 6, label: Text('6 wk')),
                          ButtonSegment(value: 8, label: Text('8 wk')),
                        ],
                        selected: {_blockWeeks},
                        onSelectionChanged: (s) => setState(() => _blockWeeks = s.first),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Beginner'),
                      selected: _skillLevel == 1,
                      onSelected: (_) => setState(() => _skillLevel = 1),
                    ),
                    ChoiceChip(
                      label: const Text('Intermediate'),
                      selected: _skillLevel == 2,
                      onSelected: (_) => setState(() => _skillLevel = 2),
                    ),
                    ChoiceChip(
                      label: const Text('Advanced'),
                      selected: _skillLevel == 3,
                      onSelected: (_) => setState(() => _skillLevel = 3),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('Low Variance'),
                      selected: _liftVariance == 15,
                      onSelected: (_) => setState(() => _liftVariance = 15),
                    ),
                    ChoiceChip(
                      label: const Text('Medium'),
                      selected: _liftVariance == 50,
                      onSelected: (_) => setState(() => _liftVariance = 50),
                    ),
                    ChoiceChip(
                      label: const Text('High Variance'),
                      selected: _liftVariance == 90,
                      onSelected: (_) => setState(() => _liftVariance = 90),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  icon: const Icon(Icons.calendar_today),
                  label: Text('Start Date: ${formatIsoDate(_startDate)}'),
                  onPressed: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _startDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2035),
                    );
                    if (picked != null) setState(() => _startDate = picked);
                  },
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  icon: const Icon(Icons.auto_awesome),
                  label: const Text('Generate Preview'),
                  onPressed: _generate,
                ),
              ],
            ),
          ),
        ),
        if (_preview != null && week != null) ...[
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            children: [
              for (var i = 0; i < _preview!.weeks.length; i++)
                ChoiceChip(
                  label: Text(
                    _preview!.weeks[i].isDeload
                        ? 'W${i + 1} (Deload)'
                        : 'Week ${i + 1}',
                  ),
                  selected: _selectedWeekIdx == i,
                  onSelected: (_) => setState(() => _selectedWeekIdx = i),
                ),
            ],
          ),
          const SizedBox(height: 10),
          for (final sess in week.sessions)
            Card(
              child: ExpansionTile(
                title: Text(sess.dayLabel, style: const TextStyle(fontWeight: FontWeight.w600)),
                subtitle: Text('${sess.blocks.length} blocks'),
                children: [
                  for (final blk in sess.blocks)
                    for (final item in blk.items)
                      ListTile(
                        dense: true,
                        title: Text(item.exerciseName),
                        subtitle: Text(
                          item.reps != null
                              ? '${item.setCount} × ${item.reps} @ RIR ${item.rir}'
                              : '${item.setCount} × ${item.durationSec ?? 30}s',
                        ),
                      ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          FilledButton.icon(
            icon: const Icon(Icons.event_available),
            label: const Text('Schedule to Calendar'),
            onPressed: _schedule,
          ),
        ],
      ],
    );
  }
}

class _DailyWodTab extends ConsumerStatefulWidget {
  const _DailyWodTab({required this.defs});
  final EngineDefs defs;

  @override
  ConsumerState<_DailyWodTab> createState() => _DailyWodTabState();
}

class _DailyWodTabState extends ConsumerState<_DailyWodTab> {
  String _track = 'hiit';
  int _minutes = 20;
  int _seed = 1;
  (GeneratedSession, String)? _generated;

  void _roll() {
    final prefs = ref.read(appPreferencesProvider);
    final activeProfile = ref.read(activeProfileProvider);
    final profileId = activeProfile?.id ??
        (widget.defs.equipmentProfiles.isNotEmpty
            ? widget.defs.equipmentProfiles.first.id
            : 'commercial-gym');
    final res = PlannerEngine.generateDailyWod(
      track: _track,
      sessionMinutes: _minutes,
      benchmarkId: 'daily',
      equipmentProfileId: profileId,
      skillLevel: 2,
      seed: _seed++,
      defs: widget.defs,
      avoidJoints: prefs.avoidJoints.toSet(),
    );
    setState(() => _generated = res);
  }

  Future<void> _startNow() async {
    if (_generated == null) return;
    final sessId = 'sess_${_uuid.v4().substring(0, 8)}';
    final repo = ref.read(dataRepositoryProvider);
    final s = _generated!.$1;
    await repo.upsertSession(
      WorkoutSessionsCompanion.insert(
        id: sessId,
        date: formatIsoDate(DateTime.now()),
        startedAt: Value(DateTime.now().toUtc().toIso8601String()),
        title: s.dayLabel,
        source: const Value('wod'),
        status: const Value('in_progress'),
      ),
    );
    final blockRows = <WorkoutBlocksCompanion>[];
    final setRows = <LoggedSetsCompanion>[];
    var setOrd = 0;
    for (var bIdx = 0; bIdx < s.blocks.length; bIdx++) {
      final blk = s.blocks[bIdx];
      final blkId = 'blk_${_uuid.v4().substring(0, 8)}';
      blockRows.add(WorkoutBlocksCompanion.insert(
        id: blkId,
        sessionId: sessId,
        orderIndex: bIdx,
        blockType: Value(blk.blockType),
        title: Value(blk.title),
        timeCapSec: Value(blk.timeCapSec),
        roundsTarget: Value(blk.roundsTarget),
      ));
      for (final item in blk.items) {
        for (var r = 0; r < item.setCount; r++) {
          setRows.add(LoggedSetsCompanion.insert(
            id: 'set_${_uuid.v4().substring(0, 8)}',
            sessionId: sessId,
            blockId: blkId,
            exerciseId: item.exerciseId,
            orderIndex: setOrd++,
            reps: Value(item.reps),
            durationSec: Value(item.durationSec),
            restSec: Value(item.restSec),
            rir: Value(item.rir.toDouble()),
          ));
        }
      }
    }
    if (blockRows.isNotEmpty) await repo.upsertBlocks(blockRows);
    if (setRows.isNotEmpty) await repo.upsertSets(setRows);
    if (mounted) context.push('/session/$sessId');
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(appPreferencesProvider);
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'hiit', label: Text('HIIT')),
                    ButtonSegment(value: 'crossfit', label: Text('Benchmarks')),
                  ],
                  selected: {_track},
                  onSelectionChanged: (s) => setState(() => _track = s.first),
                ),
                const SizedBox(height: 10),
                if (_track == 'hiit')
                  Wrap(
                    spacing: 8,
                    children: [
                      for (final m in const [12, 15, 20, 30])
                        ChoiceChip(
                          label: Text('${m}m'),
                          selected: _minutes == m,
                          onSelected: (_) => setState(() => _minutes = m),
                        ),
                    ],
                  ),
                if (prefs.avoidJoints.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Avoiding: ${prefs.avoidJoints.join(", ")}',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
                const SizedBox(height: 12),
                FilledButton.icon(
                  icon: const Icon(Icons.casino),
                  label: const Text('Generate WOD'),
                  onPressed: _roll,
                ),
              ],
            ),
          ),
        ),
        if (_generated != null) ...[
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _generated!.$1.dayLabel,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(_generated!.$2, style: Theme.of(context).textTheme.bodySmall),
                  const Divider(),
                  for (final blk in _generated!.$1.blocks)
                    for (final item in blk.items)
                      ListTile(
                        dense: true,
                        title: Text(item.exerciseName),
                        trailing: Text(
                          item.reps != null
                              ? '${item.setCount}×${item.reps}'
                              : '${item.setCount}×${item.durationSec ?? 30}s',
                        ),
                      ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton(
                          onPressed: _startNow,
                          child: const Text('Start Now'),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: DateTime.now(),
                              firstDate: DateTime(2020),
                              lastDate: DateTime(2035),
                            );
                            if (picked == null) return;
                            await _persistGeneratedSessions(
                              ref: ref,
                              sessions: [_generated!.$1],
                              startDate: picked,
                              source: 'wod',
                              status: 'planned',
                            );
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text('Scheduled for ${formatIsoDate(picked)}')),
                              );
                            }
                          },
                          child: const Text('Schedule'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _ClassicPresetsTab extends ConsumerStatefulWidget {
  const _ClassicPresetsTab({required this.defs});
  final EngineDefs defs;

  @override
  ConsumerState<_ClassicPresetsTab> createState() => _ClassicPresetsTabState();
}

class _ClassicPresetsTabState extends ConsumerState<_ClassicPresetsTab> {
  String _category = 'All';
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final presets = widget.defs.staticPrograms;
    final categories = <String>{'All', ...presets.map((p) => p.category)};
    final q = _query.trim().toLowerCase();
    final filtered = presets.where((p) {
      final catOk = _category == 'All' || p.category == _category;
      final qOk = q.isEmpty || p.name.toLowerCase().contains(q) || p.summary.toLowerCase().contains(q);
      return catOk && qOk;
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        TextField(
          decoration: const InputDecoration(
            prefixIcon: Icon(Icons.search),
            hintText: 'Search presets…',
            border: OutlineInputBorder(),
            isDense: true,
          ),
          onChanged: (v) => setState(() => _query = v),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final c in categories)
              ChoiceChip(
                label: Text(c),
                selected: _category == c,
                onSelected: (_) => setState(() => _category = c),
              ),
          ],
        ),
        const SizedBox(height: 10),
        for (final preset in filtered)
          Card(
            child: ListTile(
              title: Text(preset.name, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text('${preset.category} · ${preset.summary}'),
              trailing: FilledButton.tonal(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: DateTime.now(),
                    firstDate: DateTime(2020),
                    lastDate: DateTime(2035),
                  );
                  if (picked == null) return;
                  final allSessions = preset.weeks.expand((w) => w.sessions).toList();
                  await _persistGeneratedSessions(
                    ref: ref,
                    sessions: allSessions,
                    startDate: picked,
                    source: 'preset',
                    status: 'planned',
                    planId: preset.id,
                  );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text('Scheduled ${preset.name} (${allSessions.length} days)')),
                    );
                  }
                },
                child: const Text('Schedule'),
              ),
            ),
          ),
      ],
    );
  }
}
