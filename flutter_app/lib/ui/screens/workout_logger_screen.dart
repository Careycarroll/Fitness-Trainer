import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/assets/exercise_def.dart';
import '../../data/db/app_database.dart';
import '../../providers/app_providers.dart';
import '../../providers/logger_controller.dart';
import '../../providers/session_providers.dart';
import '../../providers/settings_provider.dart';
import '../widgets/logger/add_exercise_sheet.dart';
import '../widgets/logger/card_mode_view.dart';
import '../widgets/logger/exercise_settings_sheet.dart';
import '../widgets/logger/focus_mode_view.dart';
import '../widgets/logger/list_mode_view.dart';
import '../widgets/logger/rest_timer_bar.dart';
import '../widgets/logger/swap_exercise_sheet.dart';

enum LoggerViewMode { focus, list, card }

class WorkoutLoggerScreen extends ConsumerStatefulWidget {
  const WorkoutLoggerScreen({super.key, required this.sessionId});

  final String sessionId;

  @override
  ConsumerState<WorkoutLoggerScreen> createState() => _WorkoutLoggerScreenState();
}

class _WorkoutLoggerScreenState extends ConsumerState<WorkoutLoggerScreen> {
  LoggerViewMode _mode = LoggerViewMode.focus;
  int _focusedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final blocks = ref.watch(sessionBlocksProvider(widget.sessionId)).valueOrNull ?? const <WorkoutBlock>[];
    final sets = ref.watch(sessionSetsProvider(widget.sessionId)).valueOrNull ?? const <LoggedSet>[];
    final exercises = ref.watch(exercisesProvider).valueOrNull ?? const <String, ExerciseDef>{};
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

    return Scaffold(
      appBar: AppBar(
        title: GestureDetector(
          onTap: () => _renameDialog(context, ctrl, session?.title ?? 'Workout'),
          child: Text(session?.title ?? 'Workout'),
        ),
        actions: [
          TextButton.icon(
            icon: const Icon(Icons.add),
            label: const Text('Exercise'),
            onPressed: () async {
              final picked = await showAddExerciseSheet(context, catalog: exercises.values);
              if (picked != null) await ctrl.addExercise(picked);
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
            child: SegmentedButton<LoggerViewMode>(
              segments: const [
                ButtonSegment(value: LoggerViewMode.focus, label: Text('Focus')),
                ButtonSegment(value: LoggerViewMode.list, label: Text('List')),
                ButtonSegment(value: LoggerViewMode.card, label: Text('Card')),
              ],
              selected: {_mode},
              onSelectionChanged: (s) => setState(() => _mode = s.first),
            ),
          ),
          Expanded(
            child: switch (_mode) {
              LoggerViewMode.focus => FocusModeView(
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
    await showExerciseSettingsSheet(
      context,
      exerciseName: ex?.name ?? set.exerciseId,
      currentSetType: set.setType,
      currentRestSec: set.restSec ?? ref.read(appPreferencesProvider).defaultRestSec,
      onSetTypeChanged: (t) => ctrl.setSetType(set, t),
      onRestChanged: (sec) => ctrl.updateExerciseRestSec(set.blockId, set.exerciseId, sec),
      onSwap: ex == null
          ? null
          : () async {
              final replacement = await showSwapExerciseSheet(
                context,
                target: ex,
                catalog: exercises.values,
                availableEquipment: activeEquip,
                avoidJoints: avoidJoints,
              );
              if (replacement != null) {
                await ctrl.swapExercise(set.blockId, ex.id, replacement);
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
