import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/assets/exercise_def.dart';
import '../../data/db/app_database.dart';
import '../../engine/workout_logic.dart';
import '../../providers/app_providers.dart';
import '../../providers/logger_controller.dart';
import '../../providers/session_providers.dart';
import '../../providers/settings_provider.dart';
import '../widgets/logger/add_exercise_sheet.dart';
import '../widgets/logger/card_mode_view.dart';
import '../widgets/logger/exercise_history_tab.dart';
import '../widgets/logger/exercise_info_tab.dart';
import '../widgets/logger/exercise_settings_sheet.dart';
import '../widgets/logger/focus_mode_view.dart';
import '../widgets/logger/group_settings_sheet.dart';
import '../widgets/logger/list_mode_view.dart';
import '../widgets/logger/plate_calculator_dialog.dart';
import '../widgets/logger/rest_timer_bar.dart';
import '../widgets/logger/swap_exercise_sheet.dart';

enum LoggerViewMode { focus, list, card }

enum _FocusSubTab { track, history, info }

class WorkoutLoggerScreen extends ConsumerStatefulWidget {
  const WorkoutLoggerScreen({super.key, required this.sessionId});

  final String sessionId;

  @override
  ConsumerState<WorkoutLoggerScreen> createState() => _WorkoutLoggerScreenState();
}

class _WorkoutLoggerScreenState extends ConsumerState<WorkoutLoggerScreen> {
  LoggerViewMode _mode = LoggerViewMode.focus;
  _FocusSubTab _focusTab = _FocusSubTab.track;
  bool _initializedMode = false;
  int _focusedIndex = 0;

  // Block Management Edit Mode state
  bool _editOrder = false;
  final Set<String> _selectedBlockIds = {};
  String _selectedGroupType = 'superset';

  @override
  Widget build(BuildContext context) {
    final blocks = ref.watch(sessionBlocksProvider(widget.sessionId)).valueOrNull ?? const <WorkoutBlock>[];
    if (!_initializedMode && blocks.isNotEmpty) {
      _initializedMode = true;
      final hasGrouped = blocks.any((b) => WorkoutLogic.isGroupedBlockType(b.blockType));
      if (hasGrouped) {
        _mode = LoggerViewMode.card;
      }
    }
    final sets = ref.watch(sessionSetsProvider(widget.sessionId)).valueOrNull ?? const <LoggedSet>[];
    final exercises = ref.watch(mergedExerciseCatalogProvider);
    final prefs = ref.watch(appPreferencesProvider);
    final sessions = ref.watch(recentSessionsProvider).valueOrNull ?? const <WorkoutSession>[];
    final session = sessions.where((s) => s.id == widget.sessionId).firstOrNull;
    final ctrl = ref.read(loggerControllerProvider(widget.sessionId));

    final profiles = ref.watch(equipmentProfilesProvider).valueOrNull ?? const <EquipmentProfile>[];
    final activeProfile = profiles.isEmpty
        ? null
        : profiles.firstWhere((p) => p.isActive, orElse: () => profiles.first);
    final activeEquip = activeProfile == null
        ? <String>{}
        : (jsonDecode(activeProfile.availableJson) as List<dynamic>)
            .map((e) => e.toString())
            .toSet();

    // Distinct exercise entries in session order for Jump Pills
    final jumpExercises = <({String blockId, String exerciseId, int firstSetIdx, bool allDone})>[];
    final seenJump = <String>{};
    for (var i = 0; i < sets.length; i++) {
      final s = sets[i];
      final key = '${s.blockId}:${s.exerciseId}';
      if (seenJump.add(key)) {
        final exSets = sets.where((x) => x.blockId == s.blockId && x.exerciseId == s.exerciseId);
        jumpExercises.add((
          blockId: s.blockId,
          exerciseId: s.exerciseId,
          firstSetIdx: i,
          allDone: exSets.every((x) => x.isComplete == 1),
        ));
      }
    }

    final scheme = Theme.of(context).colorScheme;
    final focusedSet = sets.isNotEmpty ? sets[_focusedIndex.clamp(0, sets.length - 1)] : null;
    final focusedEx = focusedSet != null
        ? resolveExerciseDisplay(focusedSet.exerciseId, exercises)
        : null;

    return Scaffold(
      appBar: AppBar(
        title: GestureDetector(
          onTap: () => _renameDialog(context, ctrl, session?.title ?? 'Workout'),
          child: Text(session?.title ?? 'Workout'),
        ),
        actions: [
          IconButton(
            tooltip: _editOrder ? 'Done Editing Blocks' : 'Edit / Group Blocks',
            icon: Icon(_editOrder ? Icons.check : Icons.edit_outlined),
            onPressed: () {
              setState(() {
                _editOrder = !_editOrder;
                if (_editOrder) {
                  _mode = LoggerViewMode.card;
                } else {
                  _selectedBlockIds.clear();
                }
              });
            },
          ),
          IconButton(
            tooltip: 'Location & Workout Notes',
            icon: Icon(
              (session?.notes?.isNotEmpty == true || session?.location?.isNotEmpty == true)
                  ? Icons.note_alt
                  : Icons.note_alt_outlined,
            ),
            onPressed: () => _editSessionMetaDialog(context, ctrl, session, activeProfile?.name),
          ),
          TextButton.icon(
            icon: const Icon(Icons.add),
            label: const Text('Exercise'),
            onPressed: () async {
              final opts = <TargetBlockOption>[
                const TargetBlockOption(blockId: null, label: 'New standalone exercise'),
                for (final blk in blocks) ...[
                  () {
                    final names = sets
                        .where((s) => s.blockId == blk.id)
                        .map((s) => resolveExerciseDisplay(s.exerciseId, exercises).name)
                        .toSet()
                        .toList();
                    final label = blk.title?.trim().isNotEmpty == true
                        ? blk.title!
                        : (names.isNotEmpty ? names.join(' + ') : 'Block');
                    return TargetBlockOption(blockId: blk.id, label: 'Add to: $label');
                  }(),
                ],
              ];
              final picked = await showAddExerciseSheet(
                context,
                catalog: exercises.values,
                targetOptions: opts,
              );
              if (picked != null) {
                await ctrl.addExercise(
                  picked.exercise,
                  targetBlockId: picked.targetBlockId,
                );
              }
            },
          ),
          FilledButton(
            onPressed: () => _finish(context, ctrl),
            child: const Text('Finish'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            child: Row(
              children: [
                Expanded(
                  child: SegmentedButton<LoggerViewMode>(
                    segments: const [
                      ButtonSegment(value: LoggerViewMode.focus, label: Text('Focus')),
                      ButtonSegment(value: LoggerViewMode.list, label: Text('List')),
                      ButtonSegment(value: LoggerViewMode.card, label: Text('Card')),
                    ],
                    selected: {_mode},
                    onSelectionChanged: (s) => setState(() {
                      _mode = s.first;
                      if (_mode != LoggerViewMode.card) {
                        _editOrder = false;
                        _selectedBlockIds.clear();
                      }
                    }),
                  ),
                ),
              ],
            ),
          ),
          if (session?.location != null && session!.location!.trim().isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 4),
              child: Row(
                children: [
                  Icon(Icons.location_on_outlined, size: 14, color: scheme.onSurfaceVariant),
                  const SizedBox(width: 4),
                  Text(
                    session.location!,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                ],
              ),
            ),
          if (_editOrder)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: scheme.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: scheme.primary.withValues(alpha: 0.4)),
              ),
              child: Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    '${_selectedBlockIds.length} selected',
                    style: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  DropdownButton<String>(
                    value: _selectedGroupType,
                    isDense: true,
                    underline: const SizedBox.shrink(),
                    items: const [
                      DropdownMenuItem(value: 'superset', child: Text('Superset')),
                      DropdownMenuItem(value: 'circuit', child: Text('Circuit')),
                      DropdownMenuItem(value: 'emom', child: Text('EMOM')),
                      DropdownMenuItem(value: 'amrap', child: Text('AMRAP')),
                      DropdownMenuItem(value: 'for_time', child: Text('For Time')),
                      DropdownMenuItem(value: 'tabata', child: Text('Tabata')),
                    ],
                    onChanged: (v) {
                      if (v != null) setState(() => _selectedGroupType = v);
                    },
                  ),
                  FilledButton.icon(
                    icon: const Icon(Icons.link, size: 16),
                    label: const Text('Group'),
                    onPressed: _selectedBlockIds.length >= 2
                        ? () async {
                            await ctrl.groupSelectedBlocks(
                              _selectedBlockIds.toList(),
                              _selectedGroupType,
                            );
                            if (mounted) setState(() => _selectedBlockIds.clear());
                          }
                        : null,
                  ),
                  if (_selectedBlockIds.isNotEmpty)
                    TextButton(
                      onPressed: () => setState(() => _selectedBlockIds.clear()),
                      child: const Text('Clear'),
                    ),
                ],
              ),
            ),
          if (!_editOrder && jumpExercises.length > 1)
            SizedBox(
              height: 40,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                itemCount: jumpExercises.length,
                separatorBuilder: (_, __) => const SizedBox(width: 6),
                itemBuilder: (_, i) {
                  final je = jumpExercises[i];
                  final ex = resolveExerciseDisplay(je.exerciseId, exercises);
                  final isCurrent = _mode == LoggerViewMode.focus &&
                      focusedSet?.blockId == je.blockId &&
                      focusedSet?.exerciseId == je.exerciseId;
                  return ActionChip(
                    visualDensity: VisualDensity.compact,
                    avatar: je.allDone
                        ? const Icon(Icons.check_circle, size: 16, color: Color(0xFF3FB950))
                        : null,
                    backgroundColor: isCurrent ? scheme.primary.withValues(alpha: 0.2) : null,
                    label: Text(ex.name, overflow: TextOverflow.ellipsis),
                    onPressed: () {
                      setState(() {
                        _focusedIndex = je.firstSetIdx;
                        _mode = LoggerViewMode.focus;
                        _focusTab = _FocusSubTab.track;
                      });
                    },
                  );
                },
              ),
            ),
          if (_mode == LoggerViewMode.focus && focusedSet != null && focusedEx != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 0),
              child: SegmentedButton<_FocusSubTab>(
                segments: const [
                  ButtonSegment(value: _FocusSubTab.track, label: Text('Track')),
                  ButtonSegment(value: _FocusSubTab.history, label: Text('History')),
                  ButtonSegment(value: _FocusSubTab.info, label: Text('Info')),
                ],
                selected: {_focusTab},
                onSelectionChanged: (s) => setState(() => _focusTab = s.first),
              ),
            ),
          Expanded(
            child: switch (_mode) {
              LoggerViewMode.focus => _buildFocusBody(
                  context,
                  ctrl: ctrl,
                  sets: sets,
                  exercises: exercises,
                  focusedSet: focusedSet,
                  focusedEx: focusedEx,
                  prefs: prefs,
                  activeEquip: activeEquip,
                ),
              LoggerViewMode.list => ListModeView(
                  sets: sets,
                  exercises: exercises,
                  unit: prefs.weightUnit,
                  onStepWeight: (s, d) => ctrl.stepWeight(s, d, prefs.weightUnit),
                  onSetWeight: (s, v) => ctrl.setWeightDirect(s, v, prefs.weightUnit),
                  onStepReps: ctrl.stepReps,
                  onSetReps: ctrl.setRepsDirect,
                  onToggleComplete: ctrl.toggleComplete,
                  onOpenSetSettings: (s, ex) => _openSetSettings(
                    context,
                    ctrl,
                    s,
                    ex,
                    exercises,
                    activeEquip,
                    prefs.avoidJoints.toSet(),
                  ),
                ),
              LoggerViewMode.card => CardModeView(
                  blocks: blocks,
                  sets: sets,
                  exercises: exercises,
                  unit: prefs.weightUnit,
                  editOrder: _editOrder,
                  selectedBlockIds: _selectedBlockIds,
                  onToggleBlockSelection: (id) {
                    setState(() {
                      if (_selectedBlockIds.contains(id)) {
                        _selectedBlockIds.remove(id);
                      } else {
                        _selectedBlockIds.add(id);
                      }
                    });
                  },
                  onMoveBlock: ctrl.moveBlock,
                  onMoveExerciseInBlock: ctrl.moveExerciseInBlock,
                  onUnlinkExercise: ctrl.unlinkExercise,
                  onEditGroupSettings: (blk) async {
                    final res = await showGroupSettingsSheet(
                      context,
                      currentTitle: blk.title,
                      currentBlockType: blk.blockType,
                      currentRounds: blk.roundsTarget,
                      currentTimeCapSec: blk.timeCapSec,
                      currentRestSec: blk.restBetweenRoundsSec,
                    );
                    if (res != null) {
                      await ctrl.updateGroupSettings(
                        blk.id,
                        title: res.title,
                        blockType: res.blockType,
                        roundsTarget: res.roundsTarget,
                        timeCapSec: res.timeCapSec,
                        restBetweenRoundsSec: res.restBetweenRoundsSec,
                      );
                    }
                  },
                  onSaveWodScore: (blkId, dur, rounds, extra) => ctrl.saveWodScore(
                    blkId,
                    durationSec: dur,
                    roundsCompleted: rounds,
                    extraReps: extra,
                  ),
                  onStepWeight: (s, d) => ctrl.stepWeight(s, d, prefs.weightUnit),
                  onSetWeight: (s, v) => ctrl.setWeightDirect(s, v, prefs.weightUnit),
                  onStepReps: ctrl.stepReps,
                  onSetReps: ctrl.setRepsDirect,
                  onToggleComplete: ctrl.toggleComplete,
                  onAddSet: ctrl.addSet,
                  onOpenSetSettings: (s, ex) => _openSetSettings(
                    context,
                    ctrl,
                    s,
                    ex,
                    exercises,
                    activeEquip,
                    prefs.avoidJoints.toSet(),
                  ),
                  onOpenPlateCalculator: (s) => _openPlateCalc(context, ctrl, s, prefs),
                  onOpenExerciseHistoryInfo: (blkId, ex) =>
                      _openExerciseHistoryInfoSheet(context, ctrl, blkId, ex, prefs.weightUnit),
                  onSwapExercise: (blkId, target) async {
                    final replacement = await showSwapExerciseSheet(
                      context,
                      target: target,
                      catalog: exercises.values,
                      availableEquipment: activeEquip,
                      avoidJoints: prefs.avoidJoints.toSet(),
                    );
                    if (replacement != null) {
                      await ctrl.swapExercise(blkId, target.id, replacement);
                    }
                  },
                  onDeleteBlock: (blk, blkSets) async {
                    final messenger = ScaffoldMessenger.of(context);
                    final undo = await ctrl.deleteBlockWithUndo(blk, blkSets);
                    messenger.clearSnackBars();
                    messenger.showSnackBar(
                      SnackBar(
                        duration: const Duration(seconds: 5),
                        content: Text('Deleted "${blk.title ?? 'Block'}"'),
                        action: SnackBarAction(label: 'Undo', onPressed: undo),
                      ),
                    );
                  },
                ),
            },
          ),
          const RestTimerBar(),
        ],
      ),
    );
  }

  Widget _buildFocusBody(
    BuildContext context, {
    required LoggerController ctrl,
    required List<LoggedSet> sets,
    required Map<String, ExerciseDef> exercises,
    required LoggedSet? focusedSet,
    required ExerciseDef? focusedEx,
    required AppPreferencesState prefs,
    required Set<String> activeEquip,
  }) {
    if (focusedSet != null && focusedEx != null && _focusTab == _FocusSubTab.history) {
      return ExerciseHistoryTab(
        exerciseId: focusedEx.id,
        excludeSessionId: widget.sessionId,
        unit: prefs.weightUnit,
        onCopyLastSession: () async {
          final messenger = ScaffoldMessenger.of(context);
          final copied = await ctrl.copyLastSession(focusedSet.blockId, focusedEx.id);
          messenger.showSnackBar(
            SnackBar(
              content: Text(copied > 0 ? 'Copied $copied set(s) from last session.' : 'No prior session found.'),
            ),
          );
          if (mounted) setState(() => _focusTab = _FocusSubTab.track);
        },
      );
    }
    if (focusedEx != null && _focusTab == _FocusSubTab.info) {
      return ExerciseInfoTab(exercise: focusedEx);
    }
    return FocusModeView(
      sets: sets,
      exercises: exercises,
      focusedIndex: _focusedIndex,
      unit: prefs.weightUnit,
      onChangeFocus: (i) => setState(() => _focusedIndex = i),
      onStepWeight: (s, d) => ctrl.stepWeight(s, d, prefs.weightUnit),
      onSetWeight: (s, v) => ctrl.setWeightDirect(s, v, prefs.weightUnit),
      onStepReps: ctrl.stepReps,
      onSetReps: ctrl.setRepsDirect,
      onSetDuration: ctrl.setDurationSec,
      onToggleComplete: ctrl.toggleComplete,
      onOpenSetSettings: (s, ex) => _openSetSettings(
        context,
        ctrl,
        s,
        ex,
        exercises,
        activeEquip,
        prefs.avoidJoints.toSet(),
      ),
    );
  }

  Future<void> _openPlateCalc(
    BuildContext context,
    LoggerController ctrl,
    LoggedSet set,
    AppPreferencesState prefs,
  ) async {
    final bar = prefs.weightUnit == 'kg' ? prefs.barWeightKg : prefs.barWeightLb;
    final total = await showPlateCalculatorDialog(
      context,
      unit: prefs.weightUnit,
      initialBarWeight: bar,
    );
    if (total != null) {
      await ctrl.setWeightDirect(set, total, prefs.weightUnit);
    }
  }

  Future<void> _openExerciseHistoryInfoSheet(
    BuildContext context,
    LoggerController ctrl,
    String blockId,
    ExerciseDef ex,
    String unit,
  ) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => SizedBox(
        height: MediaQuery.of(ctx).size.height * 0.72,
        child: DefaultTabController(
          length: 2,
          child: Column(
            children: [
              const TabBar(
                tabs: [
                  Tab(text: 'History'),
                  Tab(text: 'Info & Form'),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    ExerciseHistoryTab(
                      exerciseId: ex.id,
                      excludeSessionId: widget.sessionId,
                      unit: unit,
                      onCopyLastSession: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        final copied = await ctrl.copyLastSession(blockId, ex.id);
                        if (ctx.mounted) Navigator.of(ctx).pop();
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text(
                              copied > 0
                                  ? 'Copied $copied set(s) from last session.'
                                  : 'No prior session found.',
                            ),
                          ),
                        );
                      },
                    ),
                    ExerciseInfoTab(exercise: ex),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openSetSettings(
    BuildContext context,
    LoggerController ctrl,
    LoggedSet set,
    ExerciseDef? ex,
    Map<String, ExerciseDef> exercises,
    Set<String> activeEquip,
    Set<String> avoidJoints,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final prefs = ref.read(appPreferencesProvider);
    final resolved = ex ?? resolveExerciseDisplay(set.exerciseId, exercises);
    await showExerciseSettingsSheet(
      context,
      exerciseName: resolved.name,
      currentSetType: set.setType,
      currentRestSec: set.restSec ?? prefs.defaultRestSec,
      onSetTypeChanged: (t) => ctrl.setSetType(set, t),
      onRestChanged: (sec) => ctrl.updateExerciseRestSec(set.blockId, set.exerciseId, sec),
      onAddChildSet: (mod) => ctrl.addChildSet(set, mod),
      onCopyLastSession: () async {
        final copied = await ctrl.copyLastSession(set.blockId, set.exerciseId);
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              copied > 0 ? 'Copied $copied set(s) from last session.' : 'No prior session found.',
            ),
          ),
        );
      },
      onAddWarmupSets: () async {
        await ctrl.addWarmupSets(set.blockId, set.exerciseId);
        messenger.showSnackBar(const SnackBar(content: Text('Added 3 warm-up sets.')));
      },
      onEditSetNote: () => _editSetNoteDialog(context, ctrl, set),
      onOpenPlateCalculator: () => _openPlateCalc(context, ctrl, set, prefs),
      onSwap: () async {
        final replacement = await showSwapExerciseSheet(
          context,
          target: resolved,
          catalog: exercises.values,
          availableEquipment: activeEquip,
          avoidJoints: avoidJoints,
        );
        if (replacement != null) {
          await ctrl.swapExercise(set.blockId, set.exerciseId, replacement);
        }
      },
      onDeleteSet: () async {
        final undo = await ctrl.deleteSetWithUndo(set);
        messenger.clearSnackBars();
        messenger.showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 5),
            content: const Text('Set deleted'),
            action: SnackBarAction(label: 'Undo', onPressed: undo),
          ),
        );
      },
    );
  }

  Future<void> _editSetNoteDialog(
    BuildContext context,
    LoggerController ctrl,
    LoggedSet set,
  ) async {
    final tc = TextEditingController(text: set.notes ?? '');
    final next = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Set Note'),
        content: TextField(
          controller: tc,
          autofocus: true,
          maxLines: 3,
          decoration: const InputDecoration(
            hintText: 'Tempo, cues, pain, grip…',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(tc.text), child: const Text('Save')),
        ],
      ),
    );
    if (next != null) {
      await ctrl.updateSetNotes(set, next.trim().isEmpty ? null : next.trim());
    }
  }

  Future<void> _editSessionMetaDialog(
    BuildContext context,
    LoggerController ctrl,
    WorkoutSession? session,
    String? activeGymName,
  ) async {
    final locCtrl = TextEditingController(text: session?.location ?? activeGymName ?? '');
    final notesCtrl = TextEditingController(text: session?.notes ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Workout Details'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: locCtrl,
              decoration: const InputDecoration(
                labelText: 'Location / Gym',
                prefixIcon: Icon(Icons.location_on_outlined),
                border: OutlineInputBorder(),
                isDense: true,
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: notesCtrl,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Workout Notes',
                hintText: 'Energy, sleep, tweaks, PRs…',
                border: OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Save')),
        ],
      ),
    );
    if (saved == true) {
      await ctrl.updateSessionMeta(
        location: locCtrl.text.trim(),
        notes: notesCtrl.text.trim(),
      );
    }
  }

  Future<void> _renameDialog(
    BuildContext context,
    LoggerController ctrl,
    String current,
  ) async {
    final tc = TextEditingController(text: current);
    final next = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename Workout'),
        content: TextField(controller: tc, autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(tc.text), child: const Text('Save')),
        ],
      ),
    );
    if (next != null) await ctrl.renameSession(next);
  }

  Future<void> _finish(BuildContext context, LoggerController ctrl) async {
    final summary = await ctrl.finishSession();
    if (!context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Workout Complete'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Completed sets: ${summary.completedSets}'),
            Text('Effective sets: ${summary.effectiveSets.toStringAsFixed(1)}'),
            Text('PRs hit: ${summary.prCount}'),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Done'),
          ),
        ],
      ),
    );
    if (context.mounted) {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/');
      }
    }
  }
}
