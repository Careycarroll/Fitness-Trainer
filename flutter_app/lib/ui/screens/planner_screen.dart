import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../data/assets/exercise_def.dart';
import '../../data/db/app_database.dart';
import '../../engine/engine_defs.dart';
import '../../engine/engine_models.dart';
import '../../engine/planner_engine.dart';
import '../../providers/app_providers.dart';
import '../../providers/engine_providers.dart';
import '../../providers/feature_providers.dart';
import '../../providers/session_providers.dart';
import '../../providers/settings_provider.dart';
import '../theme/layout_breakpoints.dart';
import '../widgets/catalog/exercise_detail_sheet.dart';
import '../widgets/common/action_snackbar.dart';
import '../widgets/logger/swap_exercise_sheet.dart';

const _uuid = Uuid();

Set<String>? _decodeAvailableEquipment(EquipmentProfile? profile) {
  if (profile == null) return null;
  try {
    final list = (jsonDecode(profile.availableJson) as List<dynamic>)
        .map((e) => e.toString())
        .toSet();
    return list.isEmpty ? null : list;
  } catch (_) {
    return null;
  }
}

class _GymProfilePicker extends ConsumerWidget {
  const _GymProfilePicker();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final profiles = ref.watch(equipmentProfilesProvider).valueOrNull ?? const <EquipmentProfile>[];
    final active = ref.watch(activeProfileProvider);
    final selectedId = (active != null && profiles.any((p) => p.id == active.id))
        ? active.id
        : (profiles.isNotEmpty ? profiles.first.id : null);

    return Row(
      children: [
        Expanded(
          child: DropdownButtonFormField<String>(
            value: selectedId,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Gym / Equipment',
              prefixIcon: Icon(Icons.fitness_center, size: 18),
              border: OutlineInputBorder(),
              isDense: true,
            ),
            items: profiles.map((p) {
              final count = _decodeAvailableEquipment(p)?.length ?? 0;
              return DropdownMenuItem<String>(
                value: p.id,
                child: Text(
                  '${p.name} ($count items)',
                  overflow: TextOverflow.ellipsis,
                ),
              );
            }).toList(),
            onChanged: (id) {
              if (id != null) {
                ref.read(dataRepositoryProvider).setActiveProfile(id);
              }
            },
          ),
        ),
        const SizedBox(width: 6),
        IconButton(
          tooltip: 'Manage Gym Locations',
          icon: const Icon(Icons.tune),
          onPressed: () => context.go('/profile?section=gyms'),
        ),
      ],
    );
  }
}

Future<void> _persistGeneratedSessions({
  required WidgetRef ref,
  required List<GeneratedSession> sessions,
  required DateTime startDate,
  required String source,
  required String status,
  String? planId,
  int daySpacing = 2,
  List<int>? availableDays,
}) async {
  final validDays = (availableDays ?? const <int>[])
      .where((d) => d >= 1 && d <= 7)
      .toSet();
  DateTime cursor = DateTime(startDate.year, startDate.month, startDate.day);

  final items = <(GeneratedSession, String)>[];
  for (var sIdx = 0; sIdx < sessions.length; sIdx++) {
    final s = sessions[sIdx];
    final DateTime date;
    if (validDays.isNotEmpty) {
      while (!validDays.contains(cursor.weekday)) {
        cursor = cursor.add(const Duration(days: 1));
      }
      date = cursor;
      cursor = cursor.add(const Duration(days: 1));
    } else {
      date = startDate.add(Duration(days: sIdx * daySpacing));
    }
    items.add((s, formatIsoDate(date)));
  }

  final activeProfileId = ref.read(activeEquipmentProfileIdProvider);
  await ref.read(sessionCreationServiceProvider).createBatchFromGeneratedSessions(
        items,
        source: source,
        status: status,
        planId: planId,
        equipmentProfileId: activeProfileId,
      );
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
          toolbarHeight: LayoutBreakpoints.appBarHeight(context),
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
    final pd = ref.read(plannerDefaultsProvider);
    _styleId = widget.defs.styles.any((s) => s.id == pd.styleId)
        ? pd.styleId
        : (widget.defs.styles.isNotEmpty ? widget.defs.styles.first.id : _styleId);
    _splitId = pd.splitId;
    _daysPerWeek = pd.daysPerWeek.clamp(2, 6);
    _blockWeeks = const [4, 6, 8].contains(pd.blockWeeks) ? pd.blockWeeks : 4;
    _skillLevel = pd.skillLevel.clamp(1, 3);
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
        availableEquipment: _decodeAvailableEquipment(activeProfile),
        daysPerWeek: _daysPerWeek,
        blockWeeks: _blockWeeks,
        skillLevel: _skillLevel,
        liftVariance: _liftVariance,
        avoidJoints: prefs.effectiveAvoidJoints,
        seed: DateTime.now().millisecondsSinceEpoch & 0x7FFFFFFF,
      ),
      widget.defs,
    );
    setState(() {
      _preview = prog;
      _selectedWeekIdx = 0;
    });
  }

  Future<void> _swapPreviewExercise(
    int sessionIdx,
    int blockIdx,
    int itemIdx,
    GeneratedSetSpec item,
    ExerciseDef target,
  ) async {
    final prog = _preview;
    if (prog == null) return;
    final prefs = ref.read(appPreferencesProvider);
    final activeProfile = ref.read(activeProfileProvider);
    final availableEquip = _decodeAvailableEquipment(activeProfile) ??
        (widget.defs.equipmentProfiles.isNotEmpty
            ? widget.defs.equipmentProfiles.first.available.toSet()
            : const <String>{});

    final replacement = await showSwapExerciseSheet(
      context,
      target: target,
      catalog: widget.defs.exercises.where((e) => e.selectable),
      availableEquipment: {...availableEquip, 'bodyweight'},
      avoidJoints: prefs.effectiveAvoidJoints,
      unit: prefs.weightUnit,
    );
    if (replacement == null || !mounted) return;

    final exMap = {for (final e in widget.defs.exercises) e.id: e};
    final updatedWeeks = <GeneratedWeek>[];
    for (final w in prog.weeks) {
      final updatedSessions = <GeneratedSession>[];
      for (var sIdx = 0; sIdx < w.sessions.length; sIdx++) {
        final s = w.sessions[sIdx];
        if (sIdx != sessionIdx) {
          updatedSessions.add(s);
          continue;
        }
        final updatedBlocks = <GeneratedBlock>[];
        for (var bIdx = 0; bIdx < s.blocks.length; bIdx++) {
          final b = s.blocks[bIdx];
          if (bIdx != blockIdx) {
            updatedBlocks.add(b);
            continue;
          }
          final updatedItems = <GeneratedSetSpec>[];
          for (var iIdx = 0; iIdx < b.items.length; iIdx++) {
            final it = b.items[iIdx];
            if (iIdx == itemIdx && it.exerciseId == item.exerciseId) {
              final isTime = replacement.trackingType == 'time';
              updatedItems.add(
                GeneratedSetSpec(
                  exerciseId: replacement.id,
                  exerciseName: replacement.name,
                  trackingType: replacement.trackingType,
                  setCount: it.setCount,
                  reps: isTime ? null : (it.reps ?? 10),
                  durationSec: isTime ? (it.durationSec ?? 45) : null,
                  restSec: it.restSec,
                  rir: it.rir,
                  intensityPct: it.intensityPct,
                  isAmrap: it.isAmrap,
                  setRamps: it.setRamps,
                ),
              );
            } else {
              updatedItems.add(it);
            }
          }
          updatedBlocks.add(
            GeneratedBlock(
              blockType: b.blockType,
              title: b.title,
              timeCapSec: b.timeCapSec,
              roundsTarget: b.roundsTarget,
              items: updatedItems,
            ),
          );
        }
        updatedSessions.add(
          GeneratedSession(
            dayLabel: s.dayLabel,
            blocks: updatedBlocks,
            estimatedMinutes: s.estimatedMinutes,
          ),
        );
      }
      final recomputedVol = w.volume.isNotEmpty
          ? PlannerEngine.computeWeeklyVolume(
              updatedSessions,
              exMap,
              widget.defs.landmarks,
            )
          : w.volume;
      final recomputedConcerns = w.volume.isNotEmpty
          ? PlannerEngine.volumeConcerns(recomputedVol)
          : w.volumeConcerns;
      updatedWeeks.add(
        GeneratedWeek(
          week: w.week,
          isDeload: w.isDeload,
          sessions: updatedSessions,
          volume: recomputedVol,
          volumeConcerns: recomputedConcerns,
          phaseLabel: w.phaseLabel,
          targetVolumeRatio: w.targetVolumeRatio,
        ),
      );
    }

    setState(() {
      _preview = GeneratedProgram(
        styleId: prog.styleId,
        styleName: prog.styleName,
        splitId: prog.splitId,
        splitName: prog.splitName,
        weeks: updatedWeeks,
      );
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Swapped ${item.exerciseName} → ${replacement.name}')),
    );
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
    final pd = ref.read(plannerDefaultsProvider);
    await _persistGeneratedSessions(
      ref: ref,
      sessions: allSessions,
      startDate: _startDate,
      source: 'planner',
      status: 'planned',
      planId: 'plan_${_uuid.v4().substring(0, 8)}',
      availableDays: pd.availableDays.length >= _daysPerWeek ? pd.availableDays : null,
    );
    if (!mounted) return;
    showActionSnackBar(
      messenger,
      message: 'Scheduled ${allSessions.length} workouts.',
      actionLabel: 'View Calendar',
      onAction: () => context.go('/'),
    );
  }

  @override
  Widget build(BuildContext context) {
    final week = _preview != null && _preview!.weeks.isNotEmpty
        ? _preview!.weeks[_selectedWeekIdx.clamp(0, _preview!.weeks.length - 1)]
        : null;
    final isWide = MediaQuery.sizeOf(context).width >= 840;

    final configCard = Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _GymProfilePicker(),
            const SizedBox(height: 10),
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
    );

    final previewWidgets = <Widget>[
      if (_preview != null && week != null) ...[
        Wrap(
          spacing: 8,
          children: [
            for (var i = 0; i < _preview!.weeks.length; i++)
              ChoiceChip(
                label: Text(
                  _preview!.weeks[i].phaseLabel.isNotEmpty
                      ? 'W${i + 1} · ${_preview!.weeks[i].phaseLabel}'
                      : (_preview!.weeks[i].isDeload
                          ? 'W${i + 1} (Deload)'
                          : 'Week ${i + 1}'),
                ),
                selected: _selectedWeekIdx == i,
                onSelected: (_) => setState(() => _selectedWeekIdx = i),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (week.volume.isNotEmpty)
          Card(
            child: ExpansionTile(
              initiallyExpanded: week.volumeConcerns.isNotEmpty,
              leading: Icon(
                week.volumeConcerns.isNotEmpty
                    ? Icons.warning_amber_rounded
                    : Icons.bar_chart,
                color: week.volumeConcerns.isNotEmpty
                    ? const Color(0xFFF0B429)
                    : Theme.of(context).colorScheme.primary,
              ),
              title: Text(
                week.volumeConcerns.isNotEmpty
                    ? 'Weekly Volume (${week.volumeConcerns.length} MRV/MEV alert${week.volumeConcerns.length == 1 ? "" : "s"})'
                    : 'Weekly Volume Check',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final entry in (week.volume.values.toList()
                        ..sort((a, b) => b.total.compareTo(a.total))))
                        Chip(
                          visualDensity: VisualDensity.compact,
                          backgroundColor: entry.verdict == 'over-mrv'
                              ? Theme.of(context).colorScheme.errorContainer
                              : (entry.verdict == 'above-mav' || entry.verdict == 'under-mv')
                                  ? const Color(0xFFF0B429).withValues(alpha: 0.2)
                                  : null,
                          label: Text(
                            '${entry.muscle.replaceAll("_", " ")}: ${entry.total.toStringAsFixed(1)}'
                            '${entry.landmark != null ? " / ${entry.landmark!.mrv}" : ""}',
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 8),
        ...() {
          final exMap = {for (final e in widget.defs.exercises) e.id: e};
          return [
            for (var sIdx = 0; sIdx < week.sessions.length; sIdx++)
              Card(
                child: ExpansionTile(
                  title: Text(
                    week.sessions[sIdx].dayLabel,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text('${week.sessions[sIdx].blocks.length} blocks'),
                  children: [
                    for (var bIdx = 0; bIdx < week.sessions[sIdx].blocks.length; bIdx++)
                      for (var iIdx = 0; iIdx < week.sessions[sIdx].blocks[bIdx].items.length; iIdx++)
                        () {
                          final item = week.sessions[sIdx].blocks[bIdx].items[iIdx];
                          final ex = exMap[item.exerciseId];
                          return ListTile(
                            dense: true,
                            title: Text(item.exerciseName),
                            subtitle: Text(
                              item.reps != null
                                  ? '${item.setCount} × ${item.reps} @ RIR ${item.rir}'
                                  : '${item.setCount} × ${item.durationSec ?? 30}s',
                            ),
                            onTap: ex != null
                                ? () => showExerciseDetailSheet(context, ex)
                                : null,
                            trailing: ex == null
                                ? null
                                : Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        tooltip: 'Exercise Info',
                                        icon: const Icon(Icons.info_outline, size: 20),
                                        visualDensity: VisualDensity.compact,
                                        onPressed: () => showExerciseDetailSheet(context, ex),
                                      ),
                                      IconButton(
                                        tooltip: 'Swap Exercise',
                                        icon: const Icon(Icons.swap_horiz, size: 20),
                                        visualDensity: VisualDensity.compact,
                                        onPressed: () => _swapPreviewExercise(
                                          sIdx,
                                          bIdx,
                                          iIdx,
                                          item,
                                          ex,
                                        ),
                                      ),
                                    ],
                                  ),
                          );
                        }(),
                  ],
                ),
              ),
          ];
        }(),
        const SizedBox(height: 12),
        FilledButton.icon(
          icon: const Icon(Icons.event_available),
          label: const Text('Schedule to Calendar'),
          onPressed: _schedule,
        ),
      ],
    ];

    if (isWide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 420,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [configCard],
            ),
          ),
          const VerticalDivider(width: 1),
          Expanded(
            child: _preview == null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.auto_awesome_outlined,
                            size: 40,
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Configure your block on the left and tap "Generate Preview" to inspect weeks, volume landmarks, and sessions.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                                ),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: previewWidgets,
                  ),
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        configCard,
        if (previewWidgets.isNotEmpty) ...[
          const SizedBox(height: 14),
          ...previewWidgets,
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
  String _benchmarkId = 'daily';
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
      benchmarkId: _benchmarkId,
      equipmentProfileId: profileId,
      availableEquipment: _decodeAvailableEquipment(activeProfile),
      skillLevel: 2,
      seed: _seed++,
      defs: widget.defs,
      avoidJoints: prefs.effectiveAvoidJoints,
    );
    setState(() => _generated = res);
  }

  Future<void> _swapWodExercise(
    int blockIdx,
    int itemIdx,
    GeneratedSetSpec item,
    ExerciseDef target,
  ) async {
    final current = _generated;
    if (current == null) return;
    final prefs = ref.read(appPreferencesProvider);
    final activeProfile = ref.read(activeProfileProvider);
    final availableEquip = _decodeAvailableEquipment(activeProfile) ??
        (widget.defs.equipmentProfiles.isNotEmpty
            ? widget.defs.equipmentProfiles.first.available.toSet()
            : const <String>{});

    final replacement = await showSwapExerciseSheet(
      context,
      target: target,
      catalog: widget.defs.exercises.where((e) => e.selectable),
      availableEquipment: {...availableEquip, 'bodyweight'},
      avoidJoints: prefs.effectiveAvoidJoints,
      unit: prefs.weightUnit,
    );
    if (replacement == null || !mounted) return;

    final sess = current.$1;
    final updatedBlocks = <GeneratedBlock>[];
    for (var bIdx = 0; bIdx < sess.blocks.length; bIdx++) {
      final b = sess.blocks[bIdx];
      if (bIdx != blockIdx) {
        updatedBlocks.add(b);
        continue;
      }
      final updatedItems = <GeneratedSetSpec>[];
      for (var iIdx = 0; iIdx < b.items.length; iIdx++) {
        final it = b.items[iIdx];
        if (iIdx == itemIdx) {
          updatedItems.add(
            GeneratedSetSpec(
              exerciseId: replacement.id,
              exerciseName: replacement.name,
              trackingType: it.trackingType,
              setCount: it.setCount,
              reps: it.reps,
              durationSec: it.durationSec,
              restSec: it.restSec,
              rir: it.rir,
              intensityPct: it.intensityPct,
              isAmrap: it.isAmrap,
              setRamps: it.setRamps,
            ),
          );
        } else {
          updatedItems.add(it);
        }
      }
      updatedBlocks.add(
        GeneratedBlock(
          blockType: b.blockType,
          title: b.title,
          timeCapSec: b.timeCapSec,
          roundsTarget: b.roundsTarget,
          items: updatedItems,
        ),
      );
    }

    setState(() {
      _generated = (
        GeneratedSession(
          dayLabel: sess.dayLabel,
          blocks: updatedBlocks,
          estimatedMinutes: sess.estimatedMinutes,
        ),
        current.$2,
      );
    });
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Swapped ${item.exerciseName} → ${replacement.name}')),
    );
  }

  Future<void> _startNow() async {
    if (_generated == null) return;
    final activeProfileId = ref.read(activeEquipmentProfileIdProvider);
    final sessId =
        await ref.read(sessionCreationServiceProvider).createFromGeneratedSession(
              _generated!.$1,
              isoDate: formatIsoDate(DateTime.now()),
              source: 'wod',
              status: 'in_progress',
              equipmentProfileId: activeProfileId,
            );
    if (mounted) context.push('/session/$sessId');
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(appPreferencesProvider);
    final isWide = MediaQuery.sizeOf(context).width >= 840;

    final controlsCard = Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _GymProfilePicker(),
            const SizedBox(height: 10),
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
                runSpacing: 6,
                children: [
                  for (final m in const [12, 15, 20, 30, 45, 60])
                    ChoiceChip(
                      label: Text('${m}m'),
                      selected: _minutes == m,
                      onSelected: (_) => setState(() => _minutes = m),
                    ),
                ],
              )
            else
              DropdownButtonFormField<String>(
                value: _benchmarkId == 'daily' ||
                        widget.defs.benchmarks.any((b) => b.id == _benchmarkId)
                    ? _benchmarkId
                    : 'daily',
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Benchmark WOD',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: [
                  const DropdownMenuItem<String>(
                    value: 'daily',
                    child: Text('Daily Roll (Random)'),
                  ),
                  for (final b in widget.defs.benchmarks)
                    DropdownMenuItem<String>(
                      value: b.id,
                      child: Text('${b.name} (${b.blockType.replaceAll("_", " ").toUpperCase()})'),
                    ),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => _benchmarkId = v);
                },
              ),
            if (prefs.effectiveAvoidJoints.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Avoiding: ${prefs.effectiveAvoidJoints.map((j) => j.replaceAll("_", " ")).join(", ")}',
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
    );

    final wodPreviewCard = _generated == null
        ? null
        : Card(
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
                  for (var bIdx = 0; bIdx < _generated!.$1.blocks.length; bIdx++) ...[
                    if (bIdx > 0)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                          decoration: BoxDecoration(
                            color: Theme.of(context).colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.timer_outlined,
                                size: 16,
                                color: Theme.of(context).colorScheme.primary,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Break · Rest 2–3 min between blocks',
                                style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                      fontWeight: FontWeight.w600,
                                    ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.only(top: 4, bottom: 4),
                      child: Text(
                        _generated!.$1.blocks[bIdx].title ?? 'Block ${bIdx + 1}',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              color: Theme.of(context).colorScheme.primary,
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                    ),
                    for (var iIdx = 0; iIdx < _generated!.$1.blocks[bIdx].items.length; iIdx++) ...[
                      () {
                        final exMap = {for (final e in widget.defs.exercises) e.id: e};
                        final item = _generated!.$1.blocks[bIdx].items[iIdx];
                        final ex = exMap[item.exerciseId];
                        final detail = item.reps != null
                            ? '${item.setCount}×${item.reps}'
                            : item.restSec > 0
                                ? '${item.setCount}×${item.durationSec ?? 30}s / ${item.restSec}s'
                                : '${item.setCount}×${item.durationSec ?? 30}s';
                        return ListTile(
                          dense: true,
                          visualDensity: VisualDensity.compact,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                          leading: CircleAvatar(
                            radius: 12,
                            backgroundColor: Theme.of(context).colorScheme.secondaryContainer,
                            child: Text(
                              '${iIdx + 1}',
                              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                            ),
                          ),
                          title: Text(item.exerciseName),
                          subtitle: Text(
                            detail,
                            style: Theme.of(context).textTheme.labelMedium,
                          ),
                          onTap: ex != null
                              ? () => showExerciseDetailSheet(context, ex)
                              : null,
                          trailing: ex == null
                              ? null
                              : Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      tooltip: 'Exercise Info',
                                      icon: const Icon(Icons.info_outline, size: 18),
                                      visualDensity: VisualDensity.compact,
                                      onPressed: () => showExerciseDetailSheet(context, ex),
                                    ),
                                    IconButton(
                                      tooltip: 'Swap Exercise',
                                      icon: const Icon(Icons.swap_horiz, size: 18),
                                      visualDensity: VisualDensity.compact,
                                      onPressed: () => _swapWodExercise(
                                        bIdx,
                                        iIdx,
                                        item,
                                        ex,
                                      ),
                                    ),
                                  ],
                                ),
                        );
                      }(),
                    ],
                  ],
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
          );

    if (isWide) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 400,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [controlsCard],
            ),
          ),
          const VerticalDivider(width: 1),
          Expanded(
            child: wodPreviewCard == null
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.casino_outlined,
                            size: 40,
                            color: Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Pick a duration or benchmark on the left and tap "Generate WOD" to roll a session.',
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                                ),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.all(16),
                    children: [wodPreviewCard],
                  ),
          ),
        ],
      );
    }

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        controlsCard,
        if (wodPreviewCard != null) ...[
          const SizedBox(height: 12),
          wodPreviewCard,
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
    final isWide = MediaQuery.sizeOf(context).width >= 840;

    Widget buildPresetCard(StaticProgramDef preset) {
      return Card(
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
      );
    }

    final listContent = ListView(
      padding: EdgeInsets.all(isWide ? 16 : 14),
      children: [
        if (isWide)
          Row(
            children: [
              SizedBox(
                width: 320,
                child: TextField(
                  decoration: const InputDecoration(
                    prefixIcon: Icon(Icons.search),
                    hintText: 'Search presets…',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onChanged: (v) => setState(() => _query = v),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: [
                    for (final c in categories)
                      ChoiceChip(
                        label: Text(c),
                        selected: _category == c,
                        onSelected: (_) => setState(() => _category = c),
                      ),
                  ],
                ),
              ),
            ],
          )
        else ...[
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
        ],
        const SizedBox(height: 12),
        if (isWide)
          for (var i = 0; i < filtered.length; i += 2)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: buildPresetCard(filtered[i])),
                  const SizedBox(width: 12),
                  Expanded(
                    child: i + 1 < filtered.length
                        ? buildPresetCard(filtered[i + 1])
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            )
        else
          for (final preset in filtered) buildPresetCard(preset),
      ],
    );

    if (!isWide) return listContent;
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 1160),
        child: listContent,
      ),
    );
  }
}
