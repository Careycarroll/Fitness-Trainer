import 'dart:async' show StreamSubscription, unawaited;
import 'dart:convert';
import 'dart:math' as math;

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/assets/exercise_def.dart';
import '../../data/db/app_database.dart';
import '../../engine/fatigue_budget_engine.dart';
import '../../engine/workout_logic.dart';
import '../../providers/app_providers.dart';
import '../../providers/busy_gym_provider.dart';
import '../../providers/fatigue_budget_provider.dart';
import '../../providers/logger_controller.dart';
import '../../providers/session_providers.dart';
import '../../providers/settings_provider.dart';
import '../../services/gym_hud_service.dart';
import '../theme/app_theme.dart';
import '../widgets/logger/add_exercise_sheet.dart';
import '../widgets/logger/busy_gym_sheet.dart';
import '../widgets/logger/card_mode_view.dart';
import '../widgets/logger/exercise_history_tab.dart';
import '../widgets/logger/exercise_info_tab.dart';
import '../widgets/logger/exercise_settings_sheet.dart';
import '../widgets/logger/fatigue_budget_strip.dart';
import '../widgets/logger/focus_mode_view.dart';
import '../widgets/logger/group_settings_sheet.dart';
import '../widgets/logger/gym_setup_pill.dart';
import '../widgets/logger/list_mode_view.dart';
import '../widgets/logger/plate_calculator_dialog.dart';
import '../widgets/logger/post_workout_replay_dialog.dart';
import '../widgets/logger/readiness_checkin_dialog.dart';
import '../widgets/logger/rest_timer_bar.dart';
import '../widgets/logger/swap_exercise_sheet.dart';
import '../widgets/logger/timer_mode_view.dart';
import '../widgets/logger/wallboard_mode_view.dart';

enum LoggerViewMode { focus, list, card, timer }

const double kWallboardBreakpointDp = 840.0;

class WorkoutLoggerScreen extends ConsumerStatefulWidget {
  const WorkoutLoggerScreen({super.key, required this.sessionId});

  final String sessionId;

  @override
  ConsumerState<WorkoutLoggerScreen> createState() => _WorkoutLoggerScreenState();
}

class _WorkoutLoggerScreenState extends ConsumerState<WorkoutLoggerScreen> {
  LoggerViewMode _mode = LoggerViewMode.focus;
  bool _useWallboard = true;
  int _focusedIndex = 0;

  // Block Management Edit Mode state (used in Card view)
  bool _editOrder = false;
  final Set<String> _selectedBlockIds = {};
  String _selectedGroupType = 'superset';

  late final GymHudService _gymHud;
  StreamSubscription<String>? _volumeKeySub;

  @override
  void initState() {
    super.initState();
    _gymHud = ref.read(gymHudServiceProvider);
    final prefs = ref.read(appPreferencesProvider);
    unawaited(_gymHud.setKeepScreenOn(prefs.keepScreenOn));
    unawaited(_gymHud.setVolumeKeyCapture(prefs.volumeKeyCompleteEnabled));
    _volumeKeySub = _gymHud.volumeKeyEvents.listen((key) {
      if (key == 'volume_down') {
        unawaited(_handleVolumeKeyComplete());
      }
    });
  }

  @override
  void dispose() {
    _volumeKeySub?.cancel();
    unawaited(_gymHud.setVolumeKeyCapture(false));
    unawaited(_gymHud.setKeepScreenOn(false));
    super.dispose();
  }

  Future<void> _handleVolumeKeyComplete() async {
    if (!mounted) return;
    final sets = ref.read(sessionSetsProvider(widget.sessionId)).valueOrNull ?? const <LoggedSet>[];
    if (sets.isEmpty) return;
    final currentIdx = _focusedIndex.clamp(0, sets.length - 1);
    var targetIdx = currentIdx;
    if (sets[targetIdx].isComplete == 1) {
      final nextIncomplete = sets.indexWhere((s) => s.isComplete == 0, currentIdx + 1);
      if (nextIncomplete >= 0) {
        targetIdx = nextIncomplete;
      } else {
        final firstIncomplete = sets.indexWhere((s) => s.isComplete == 0);
        if (firstIncomplete >= 0) targetIdx = firstIncomplete;
      }
    }
    final target = sets[targetIdx];
    final wasIncomplete = target.isComplete == 0;
    await ref.read(loggerControllerProvider(widget.sessionId)).toggleComplete(target);
    if (!mounted || !wasIncomplete) return;
    final nextIdx = sets.indexWhere((s) => s.id != target.id && s.isComplete == 0, targetIdx + 1);
    if (nextIdx >= 0) {
      setState(() => _focusedIndex = nextIdx);
    } else if (targetIdx != currentIdx) {
      setState(() => _focusedIndex = targetIdx);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AppPreferencesState>(appPreferencesProvider, (prev, next) {
      if (prev?.keepScreenOn != next.keepScreenOn) {
        unawaited(_gymHud.setKeepScreenOn(next.keepScreenOn));
      }
      if (prev?.volumeKeyCompleteEnabled != next.volumeKeyCompleteEnabled) {
        unawaited(_gymHud.setVolumeKeyCapture(next.volumeKeyCompleteEnabled));
      }
    });
    final blocks =
        ref.watch(sessionBlocksProvider(widget.sessionId)).valueOrNull ?? const <WorkoutBlock>[];
    final sets =
        ref.watch(sessionSetsProvider(widget.sessionId)).valueOrNull ?? const <LoggedSet>[];
    final exercises = ref.watch(mergedExerciseCatalogProvider);
    final prefs = ref.watch(appPreferencesProvider);
    final exercisePrefs = ref.watch(exercisePrefsProvider);
    final plateInventory = ref.watch(activePlateInventoryProvider);
    final fatigueSnapshot = ref.watch(liveFatigueBudgetProvider(widget.sessionId));
    final lockedEquip = ref.watch(busyGymLockoutProvider(widget.sessionId));
    final defaultPlateIncrement =
        prefs.weightUnit == 'kg' ? prefs.plateIncrementKg : prefs.plateIncrementLb;
    final sessions = ref.watch(recentSessionsProvider).valueOrNull ?? const <WorkoutSession>[];
    final session = sessions.where((s) => s.id == widget.sessionId).firstOrNull;
    final ctrl = ref.read(loggerControllerProvider(widget.sessionId));

    final profiles =
        ref.watch(equipmentProfilesProvider).valueOrNull ?? const <EquipmentProfile>[];
    final activeProfile = profiles.isEmpty
        ? null
        : profiles.firstWhere((p) => p.isActive, orElse: () => profiles.first);
    final activeEquip = activeProfile == null
        ? <String>{}
        : (jsonDecode(activeProfile.availableJson) as List<dynamic>)
            .map((e) => e.toString())
            .toSet();

    final scheme = Theme.of(context).colorScheme;
    final isWideScreen = MediaQuery.sizeOf(context).width >= kWallboardBreakpointDp;
    final showWallboard = isWideScreen && _useWallboard;
    final focusedSet = sets.isNotEmpty ? sets[_focusedIndex.clamp(0, sets.length - 1)] : null;
    final focusedEx =
        focusedSet != null ? resolveExerciseDisplay(focusedSet.exerciseId, exercises) : null;

    return Scaffold(
      appBar: AppBar(
        title: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => _renameDialog(context, ctrl, session?.title ?? 'Workout'),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    session?.title ?? 'Workout',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  Icons.edit_outlined,
                  size: 16,
                  color: scheme.onSurfaceVariant,
                ),
              ],
            ),
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Busy Gym Re-Router',
            icon: Badge(
              isLabelVisible: lockedEquip.isNotEmpty,
              label: Text('${lockedEquip.length}'),
              child: const Icon(Icons.alt_route),
            ),
            onPressed: () => _openBusyGymSheet(
              context,
              ctrl,
              blocks,
              sets,
              exercises,
              activeEquip,
              lockedEquip,
              prefs.avoidJoints.toSet(),
            ),
          ),
          if (isWideScreen)
            IconButton(
              tooltip: showWallboard ? 'Exit Wallboard' : 'Gym Wallboard',
              icon: Icon(
                showWallboard ? Icons.view_sidebar : Icons.view_sidebar_outlined,
                color: showWallboard ? scheme.primary : null,
              ),
              onPressed: () => setState(() => _useWallboard = !_useWallboard),
            ),
          if (_editOrder)
            TextButton(
              onPressed: () => setState(() {
                _editOrder = false;
                _selectedBlockIds.clear();
              }),
              child: const Text('Done'),
            ),
          if (session?.status == 'completed')
            FilledButton.tonal(
              onPressed: () async {
                await ctrl.reopenSession();
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Workout reopened.')),
                  );
                }
              },
              child: const Text('Reopen'),
            )
          else
            FilledButton(
              onPressed: () => _finish(context, ctrl),
              child: const Text('Finish'),
            ),
          IconButton(
            tooltip: 'View & Workout Options',
            icon: const Icon(Icons.more_vert),
            onPressed: () => _openLoggerMoreModal(
              context,
              ctrl: ctrl,
              session: session,
              blocks: blocks,
              sets: sets,
              exercises: exercises,
              focusedSet: focusedSet,
              focusedEx: focusedEx,
              prefs: prefs,
              activeEquip: activeEquip,
              activeGymName: activeProfile?.name,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          if (lockedEquip.isNotEmpty)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFD29922).withValues(alpha: 0.14),
                border: Border(
                  bottom: BorderSide(
                    color: const Color(0xFFD29922).withValues(alpha: 0.45),
                  ),
                ),
              ),
              child: Row(
                children: [
                  const Icon(Icons.alt_route, size: 15, color: Color(0xFFD29922)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'Busy Gym: ${lockedEquip.join(', ')} locked',
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: const Color(0xFFD29922),
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    onPressed: () => _openBusyGymSheet(
                      context,
                      ctrl,
                      blocks,
                      sets,
                      exercises,
                      activeEquip,
                      lockedEquip,
                      prefs.avoidJoints.toSet(),
                    ),
                    child: const Text('Edit'),
                  ),
                  TextButton(
                    style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    onPressed: () => ref
                        .read(busyGymLockoutProvider(widget.sessionId).notifier)
                        .clear(),
                    child: const Text('Clear'),
                  ),
                ],
              ),
            ),
          if (!showWallboard && _mode != LoggerViewMode.timer && sets.isNotEmpty)
            FatigueBudgetStrip(
              snapshot: fatigueSnapshot,
              onTap: () => _openFatigueSheet(context, ctrl, fatigueSnapshot),
            ),
          if (_mode == LoggerViewMode.card && _editOrder)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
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
                    style: Theme.of(context)
                        .textTheme
                        .labelLarge
                        ?.copyWith(fontWeight: FontWeight.bold),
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
          Expanded(
            child: showWallboard
                ? WallboardModeView(
                    sessionId: widget.sessionId,
                    onOpenFatigueSheet: () =>
                        _openFatigueSheet(context, ctrl, fatigueSnapshot),
                    blocks: blocks,
                    sets: sets,
                    exercises: exercises,
                    focusedIndex: _focusedIndex,
                    unit: prefs.weightUnit,
                    exercisePrefs: exercisePrefs,
                    plateInventory: plateInventory,
                    defaultPlateIncrement: defaultPlateIncrement,
                    defaultRestSec: prefs.defaultRestSec,
                    prepSec: prefs.wodPrepSec,
                    onChangeFocus: (i) => setState(() => _focusedIndex = i),
                    onStepWeight: (s, d) => ctrl.stepWeight(s, d, prefs.weightUnit),
                    onSetWeight: (s, v) => ctrl.setWeightDirect(s, v, prefs.weightUnit),
                    onStepReps: ctrl.stepReps,
                    onSetReps: ctrl.setRepsDirect,
                    onSetDuration: ctrl.setDurationSec,
                    onSetRir: ctrl.setRir,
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
                    onOpenPlateCalculator: (s) => _openPlateCalc(context, ctrl, s, prefs),
                    onSaveWodScore: (blkId, dur, rounds, extra) => ctrl.saveWodScore(
                      blkId,
                      durationSec: dur,
                      roundsCompleted: rounds,
                      extraReps: extra,
                    ),
                  )
                : switch (_mode) {
              LoggerViewMode.focus => FocusModeView(
                  blocks: blocks,
                  sets: sets,
                  exercises: exercises,
                  focusedIndex: _focusedIndex,
                  unit: prefs.weightUnit,
                  exercisePrefs: exercisePrefs,
                  plateInventory: plateInventory,
                  defaultPlateIncrement: defaultPlateIncrement,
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
                  onOpenPlateCalculator: (s) => _openPlateCalc(context, ctrl, s, prefs),
                ),
              LoggerViewMode.list => ListModeView(
                  blocks: blocks,
                  sets: sets,
                  exercises: exercises,
                  unit: prefs.weightUnit,
                  exercisePrefs: exercisePrefs,
                  plateInventory: plateInventory,
                  defaultPlateIncrement: defaultPlateIncrement,
                  focusedSetId: focusedSet?.id,
                  onSelectSet: (s) {
                    final idx = sets.indexWhere((x) => x.id == s.id);
                    if (idx >= 0) setState(() => _focusedIndex = idx);
                  },
                  onStepWeight: (s, d) => ctrl.stepWeight(s, d, prefs.weightUnit),
                  onSetWeight: (s, v) => ctrl.setWeightDirect(s, v, prefs.weightUnit),
                  onStepReps: ctrl.stepReps,
                  onSetReps: ctrl.setRepsDirect,
                  onSetDuration: ctrl.setDurationSec,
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
                  onSaveWodScore: (blkId, dur, rounds, extra) => ctrl.saveWodScore(
                    blkId,
                    durationSec: dur,
                    roundsCompleted: rounds,
                    extraReps: extra,
                  ),
                ),
              LoggerViewMode.card => CardModeView(
                  blocks: blocks,
                  sets: sets,
                  exercises: exercises,
                  unit: prefs.weightUnit,
                  exercisePrefs: exercisePrefs,
                  plateInventory: plateInventory,
                  defaultPlateIncrement: defaultPlateIncrement,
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
              LoggerViewMode.timer => TimerModeView(
                  blocks: blocks,
                  sets: sets,
                  exercises: exercises,
                  focusedIndex: _focusedIndex,
                  unit: prefs.weightUnit,
                  defaultRestSec: prefs.defaultRestSec,
                  prepSec: prefs.wodPrepSec,
                  onChangeFocus: (i) => setState(() => _focusedIndex = i),
                  onToggleComplete: ctrl.toggleComplete,
                  onSaveWodScore: (blkId, dur, rounds, extra) => ctrl.saveWodScore(
                    blkId,
                    durationSec: dur,
                    roundsCompleted: rounds,
                    extraReps: extra,
                  ),
                ),
            },
          ),
          if (!showWallboard && _mode != LoggerViewMode.timer) const RestTimerBar(),
        ],
      ),
    );
  }

  Future<void> _openLoggerMoreModal(
    BuildContext context, {
    required LoggerController ctrl,
    required WorkoutSession? session,
    required List<WorkoutBlock> blocks,
    required List<LoggedSet> sets,
    required Map<String, ExerciseDef> exercises,
    required LoggedSet? focusedSet,
    required ExerciseDef? focusedEx,
    required AppPreferencesState prefs,
    required Set<String> activeEquip,
    required String? activeGymName,
  }) async {
    final unit = prefs.weightUnit;
    final inc = unit == 'kg' ? 2.5 : 5.0;

    // Compute live best estimated 1RM for the currently active exercise
    double best1RmKg = 0.0;
    if (focusedSet != null) {
      for (final s in sets.where((x) => x.exerciseId == focusedSet.exerciseId)) {
        final est =
            WorkoutLogic.estimate1RmKg(s.weightKg ?? 0.0, s.reps ?? 0, rir: s.rir);
        if (est > best1RmKg) best1RmKg = est;
      }
    }
    final ref1RmDisp = WorkoutLogic.kgToDisplay(best1RmKg, unit);

    await showDialog<void>(
      context: context,
      builder: (ctx) {
        final scheme = Theme.of(ctx).colorScheme;
        return Dialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: 420,
              maxHeight: MediaQuery.of(ctx).size.height * 0.85,
            ),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          focusedEx?.name ?? session?.title ?? 'Workout Options',
                          style: Theme.of(ctx)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      IconButton(
                        visualDensity: VisualDensity.compact,
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.of(ctx).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'View Layout',
                    style: Theme.of(ctx)
                        .textTheme
                        .labelMedium
                        ?.copyWith(fontWeight: FontWeight.w600, color: scheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      if (MediaQuery.sizeOf(context).width >= kWallboardBreakpointDp)
                        ChoiceChip(
                          avatar: const Icon(Icons.view_sidebar_outlined, size: 16),
                          label: const Text('Wallboard'),
                          selected: _useWallboard,
                          onSelected: (_) {
                            Navigator.of(ctx).pop();
                            setState(() {
                              _useWallboard = true;
                              _editOrder = false;
                              _selectedBlockIds.clear();
                            });
                          },
                        ),
                      for (final entry in const [
                        (LoggerViewMode.focus, 'Focus', Icons.center_focus_strong_outlined),
                        (LoggerViewMode.list, 'List', Icons.view_list_outlined),
                        (LoggerViewMode.card, 'Card', Icons.view_agenda_outlined),
                        (LoggerViewMode.timer, 'Timer', Icons.timer_outlined),
                      ])
                        ChoiceChip(
                          avatar: Icon(entry.$3, size: 16),
                          label: Text(entry.$2),
                          selected: !_useWallboard && _mode == entry.$1,
                          onSelected: (_) {
                            Navigator.of(ctx).pop();
                            setState(() {
                              _useWallboard = false;
                              _mode = entry.$1;
                              if (_mode != LoggerViewMode.card) {
                                _editOrder = false;
                                _selectedBlockIds.clear();
                              }
                            });
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Gym HUD',
                    style: Theme.of(ctx)
                        .textTheme
                        .labelMedium
                        ?.copyWith(fontWeight: FontWeight.w600, color: scheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 8),
                  Consumer(
                    builder: (hudCtx, modalRef, _) {
                      final livePrefs = modalRef.watch(appPreferencesProvider);
                      final prefsNotifier = modalRef.read(appPreferencesProvider.notifier);
                      final isOled = livePrefs.colorTheme == AppColorTheme.blackout;
                      return Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: [
                          FilterChip(
                            avatar: const Icon(Icons.visibility_outlined, size: 16),
                            label: const Text('Keep Awake'),
                            selected: livePrefs.keepScreenOn,
                            onSelected: prefsNotifier.setKeepScreenOn,
                          ),
                          FilterChip(
                            avatar: const Icon(Icons.contrast, size: 16),
                            label: const Text('OLED Black'),
                            selected: isOled,
                            onSelected: (enabled) async {
                              if (enabled) {
                                await prefsNotifier.setColorTheme(AppColorTheme.blackout);
                                await prefsNotifier.setThemeMode(AppThemeMode.dark);
                              } else {
                                await prefsNotifier.setColorTheme(AppColorTheme.slateBlue);
                              }
                            },
                          ),
                          FilterChip(
                            avatar: const Icon(Icons.vibration, size: 16),
                            label: const Text('Haptics'),
                            selected: livePrefs.hapticsEnabled,
                            onSelected: prefsNotifier.setHapticsEnabled,
                          ),
                          if (defaultTargetPlatform == TargetPlatform.android)
                            FilterChip(
                              avatar: const Icon(Icons.volume_down_outlined, size: 16),
                              label: const Text('Vol-Down Complete'),
                              selected: livePrefs.volumeKeyCompleteEnabled,
                              onSelected: prefsNotifier.setVolumeKeyCompleteEnabled,
                            ),
                        ],
                      );
                    },
                  ),
                  if (ref1RmDisp > 0 && focusedSet != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: scheme.outlineVariant),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Est. 1RM: ~${WorkoutLogic.formatNum(ref1RmDisp)} $unit',
                            style: Theme.of(ctx)
                                .textTheme
                                .bodySmall
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 6),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                for (final pct in const [65, 70, 75, 80, 85, 90]) ...[
                                  Padding(
                                    padding: const EdgeInsets.only(right: 6),
                                    child: OutlinedButton(
                                      style: OutlinedButton.styleFrom(
                                        visualDensity: VisualDensity.compact,
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 4,
                                        ),
                                      ),
                                      onPressed: () {
                                        final w = math.max(
                                          inc,
                                          ((ref1RmDisp * (pct / 100.0)) / inc).round() * inc,
                                        );
                                        Navigator.of(ctx).pop();
                                        ctrl.setWeightDirect(focusedSet, w, unit);
                                      },
                                      child: Text(
                                        '$pct% · ${WorkoutLogic.formatNum(math.max(inc, ((ref1RmDisp * (pct / 100.0)) / inc).round() * inc))}',
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  if (focusedSet != null && focusedEx != null) ...[
                    const SizedBox(height: 12),
                    Text(
                      'Exercise Tools',
                      style: Theme.of(ctx)
                          .textTheme
                          .labelMedium
                          ?.copyWith(fontWeight: FontWeight.w600, color: scheme.onSurfaceVariant),
                    ),
                    const SizedBox(height: 6),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.calculate_outlined, size: 18),
                      label: const Text('Plate Calculator'),
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _openPlateCalc(context, ctrl, focusedSet, prefs);
                      },
                    ),
                    const SizedBox(height: 6),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.info_outline, size: 18),
                      label: const Text('History & Info'),
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _openExerciseHistoryInfoSheet(
                          context,
                          ctrl,
                          focusedSet.blockId,
                          focusedEx,
                          unit,
                        );
                      },
                    ),
                    const SizedBox(height: 6),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.history, size: 18),
                      label: const Text('Copy Last Session'),
                      onPressed: () async {
                        Navigator.of(ctx).pop();
                        final messenger = ScaffoldMessenger.of(context);
                        final copied =
                            await ctrl.copyLastSession(focusedSet.blockId, focusedEx.id);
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
                    const SizedBox(height: 6),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.whatshot_outlined, size: 18),
                      label: const Text('+ Warm-up Sets'),
                      onPressed: () async {
                        Navigator.of(ctx).pop();
                        await ctrl.addWarmupSets(focusedSet.blockId, focusedEx.id);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Added 3 warm-up sets.')),
                          );
                        }
                      },
                    ),
                    const SizedBox(height: 6),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.swap_horiz, size: 18),
                      label: const Text('Swap Exercise'),
                      onPressed: () async {
                        Navigator.of(ctx).pop();
                        final replacement = await showSwapExerciseSheet(
                          context,
                          target: focusedEx,
                          catalog: exercises.values,
                          availableEquipment: activeEquip,
                          avoidJoints: prefs.avoidJoints.toSet(),
                        );
                        if (replacement != null) {
                          await ctrl.swapExercise(focusedSet.blockId, focusedEx.id, replacement);
                        }
                      },
                    ),
                  ],
                  const SizedBox(height: 12),
                  Text(
                    'Workout',
                    style: Theme.of(ctx)
                        .textTheme
                        .labelMedium
                        ?.copyWith(fontWeight: FontWeight.w600, color: scheme.onSurfaceVariant),
                  ),
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('Add Exercise'),
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      _openAddExercise(context, ctrl, blocks, sets, exercises);
                    },
                  ),
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    icon: Icon(_editOrder ? Icons.check : Icons.edit_outlined, size: 18),
                    label: Text(_editOrder ? 'Done Editing Blocks' : 'Edit / Group Blocks'),
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      setState(() {
                        _editOrder = !_editOrder;
                        if (_editOrder) {
                          _useWallboard = false;
                          _mode = LoggerViewMode.card;
                        } else {
                          _selectedBlockIds.clear();
                        }
                      });
                    },
                  ),
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.drive_file_rename_outline, size: 18),
                    label: const Text('Rename Workout'),
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      _renameDialog(context, ctrl, session?.title ?? 'Workout');
                    },
                  ),
                  const SizedBox(height: 6),
                  OutlinedButton.icon(
                    icon: const Icon(Icons.note_alt_outlined, size: 18),
                    label: const Text('Location & Workout Notes'),
                    onPressed: () {
                      Navigator.of(ctx).pop();
                      _editSessionMetaDialog(context, ctrl, session, activeGymName);
                    },
                  ),
                  const SizedBox(height: 6),
                  Builder(
                    builder: (_) {
                      final checkIn = ref.read(readinessProvider)[widget.sessionId];
                      final label = checkIn != null
                          ? 'Readiness: ${checkIn.score} (${checkIn.tier.name[0].toUpperCase()}${checkIn.tier.name.substring(1)})'
                          : 'Readiness Check-In';
                      return OutlinedButton.icon(
                        icon: const Icon(Icons.bolt_outlined, size: 18),
                        label: Text(label),
                        onPressed: () async {
                          Navigator.of(ctx).pop();
                          final messenger = ScaffoldMessenger.of(context);
                          final result = await showReadinessCheckInDialog(
                            context,
                            sessionId: widget.sessionId,
                            date: session?.date ?? DateTime.now().toIso8601String().substring(0, 10),
                            initial: checkIn,
                          );
                          if (result == null) return;
                          await ref.read(readinessProvider.notifier).saveCheckIn(result.checkIn);
                          if (result.applyScaling) {
                            final scaled = await ctrl.applyReadinessScaling(result.plan);
                            messenger.clearSnackBars();
                            messenger.showSnackBar(
                              SnackBar(
                                duration: const Duration(seconds: 5),
                                content: Text(
                                  'Applied ${result.plan.label}: ${scaled.updatedSets} scaled'
                                  '${scaled.trimmedSets > 0 ? ', ${scaled.trimmedSets} trimmed' : ''}',
                                ),
                                action: SnackBarAction(
                                  label: 'Undo',
                                  onPressed: scaled.undo,
                                ),
                              ),
                            );
                          }
                        },
                      );
                    },
                  ),
                  const SizedBox(height: 6),
                  Builder(
                    builder: (_) {
                      final snap = ref.read(liveFatigueBudgetProvider(widget.sessionId));
                      final usedStr = snap.completedFatigue % 1 == 0
                          ? snap.completedFatigue.toInt().toString()
                          : snap.completedFatigue.toStringAsFixed(1);
                      final budStr = snap.effectiveBudget % 1 == 0
                          ? snap.effectiveBudget.toInt().toString()
                          : snap.effectiveBudget.toStringAsFixed(1);
                      final mrvTag = snap.overMrvCount > 0
                          ? '${snap.overMrvCount} over MRV'
                          : (snap.willExceedMrvCount > 0
                              ? '${snap.willExceedMrvCount} → MRV'
                              : 'MRV OK');
                      return OutlinedButton.icon(
                        icon: const Icon(Icons.speed, size: 18),
                        label: Text('Fatigue: $usedStr / $budStr · $mrvTag'),
                        onPressed: () {
                          Navigator.of(ctx).pop();
                          _openFatigueSheet(context, ctrl, snap);
                        },
                      );
                    },
                  ),
                  if (session?.status == 'completed') ...[
                    const SizedBox(height: 6),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.emoji_events_outlined, size: 18),
                      label: const Text('View Workout Replay'),
                      onPressed: () async {
                        Navigator.of(ctx).pop();
                        final replay = await ctrl.buildReplayForSession(widget.sessionId);
                        if (context.mounted) {
                          await showPostWorkoutReplay(
                            context,
                            data: replay,
                            onSaveAsTemplate: sets.isNotEmpty
                                ? () => _saveAsTemplateDialog(context, session, sets)
                                : null,
                          );
                        }
                      },
                    ),
                    const SizedBox(height: 6),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.replay, size: 18),
                      label: const Text('Reopen Workout'),
                      onPressed: () async {
                        Navigator.of(ctx).pop();
                        await ctrl.reopenSession();
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Workout reopened.')),
                          );
                        }
                      },
                    ),
                  ],
                  if (sets.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.bookmark_add_outlined, size: 18),
                      label: const Text('Save as Template'),
                      onPressed: () {
                        Navigator.of(ctx).pop();
                        _saveAsTemplateDialog(context, session, sets);
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _openBusyGymSheet(
    BuildContext context,
    LoggerController ctrl,
    List<WorkoutBlock> blocks,
    List<LoggedSet> sets,
    Map<String, ExerciseDef> exercises,
    Set<String> activeEquip,
    Set<String> lockedEquip,
    Set<String> avoidJoints,
  ) async {
    await showBusyGymSheet(
      context,
      blocks: blocks,
      sets: sets,
      catalog: exercises,
      availableEquipment: activeEquip,
      initialLocked: lockedEquip,
      avoidJoints: avoidJoints,
      onLockedChanged: (next) {
        final notifier =
            ref.read(busyGymLockoutProvider(widget.sessionId).notifier);
        notifier
          ..clear()
          ..lockAll(next);
      },
      onApply: (actions) async {
        final res = await ctrl.applyBusyGymReroute(actions);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              duration: const Duration(seconds: 5),
              content: Text(
                'Re-routed ${res.swappedExercises + res.deferredBlocks} '
                '(${res.swappedExercises} swapped, ${res.deferredBlocks} deferred)',
              ),
              action: SnackBarAction(
                label: 'Undo',
                onPressed: res.undo,
              ),
            ),
          );
        }
      },
    );
  }

  Future<void> _openFatigueSheet(
    BuildContext context,
    LoggerController ctrl,
    LiveFatigueSnapshot snapshot,
  ) async {
    await showFatigueBudgetSheet(
      context,
      snapshot: snapshot,
      onTrimExcessSets: snapshot.hasTrimRecommendation
          ? () async {
              final overMuscles = snapshot.muscles
                  .where((m) =>
                      m.currentZone == LiveMrvZone.overMrv || m.willExceedMrv)
                  .map((m) => m.muscle)
                  .toSet();
              final result = await ctrl.trimExcessFatigueSets(
                overMrvMuscles: overMuscles,
                overFatigueBudget:
                    snapshot.currentZone == FatigueZone.overBudget ||
                        snapshot.projectedZone == FatigueZone.overBudget,
              );
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    duration: const Duration(seconds: 5),
                    content: Text(
                      result.trimmedSets > 0
                          ? 'Trimmed ${result.trimmedSets} set${result.trimmedSets == 1 ? '' : 's'} from over-limit lifts.'
                          : 'No trimmable working sets remain.',
                    ),
                    action: result.trimmedSets > 0
                        ? SnackBarAction(
                            label: 'Undo',
                            onPressed: result.undo,
                          )
                        : null,
                  ),
                );
              }
            }
          : null,
    );
  }

  Future<void> _openAddExercise(
    BuildContext context,
    LoggerController ctrl,
    List<WorkoutBlock> blocks,
    List<LoggedSet> sets,
    Map<String, ExerciseDef> exercises,
  ) async {
    final opts = <TargetBlockOption>[
      const TargetBlockOption(blockId: null, label: 'New standalone exercise'),
      for (final blk in blocks)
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
  }

  Future<void> _saveAsTemplateDialog(
    BuildContext context,
    WorkoutSession? session,
    List<LoggedSet> sets,
  ) async {
    final exIds = <String>[];
    for (final s in sets) {
      if (!exIds.contains(s.exerciseId)) exIds.add(s.exerciseId);
    }
    final tc = TextEditingController(text: session?.title ?? 'My Template');
    final name = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Save as Template'),
        content: TextField(
          controller: tc,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Template Name',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(tc.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (name == null || name.isEmpty) return;
    await ref.read(dataRepositoryProvider).upsertTemplate(
          WorkoutTemplatesCompanion(
            id: Value('tpl_${DateTime.now().millisecondsSinceEpoch}'),
            name: Value(name),
            summary: Value('${exIds.length} exercises'),
            exerciseIdsJson: Value(jsonEncode(exIds)),
          ),
        );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saved template "$name"')),
      );
    }
  }

  Future<void> _openPlateCalc(
    BuildContext context,
    LoggerController ctrl,
    LoggedSet set,
    AppPreferencesState prefs,
  ) async {
    final inv = ref.read(activePlateInventoryProvider);
    final ex = ref.read(mergedExerciseCatalogProvider)[set.exerciseId];
    final bar = ex != null
        ? inv.barWeightFor(ex.equipment, prefs.weightUnit)
        : (prefs.weightUnit == 'kg' ? inv.barWeightKg : inv.barWeightLb);
    final curDisp = WorkoutLogic.kgToDisplay(set.weightKg, prefs.weightUnit);
    final total = await showPlateCalculatorDialog(
      context,
      unit: prefs.weightUnit,
      initialBarWeight: bar,
      inventory: inv,
      initialTargetWeight: curDisp > 0 ? curDisp : null,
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
    final exercisePrefs = ref.read(exercisePrefsProvider);
    final resolved = ex ?? resolveExerciseDisplay(set.exerciseId, exercises);
    final unit = prefs.weightUnit;
    final defaultPlateIncrement =
        unit == 'kg' ? prefs.plateIncrementKg : prefs.plateIncrementLb;
    final exPref = exercisePrefs[resolved.id];
    final resolvedAutoStep = WorkoutLogic.weightStepFor(
      resolved,
      unit,
      defaultPlateIncrement: defaultPlateIncrement,
    );
    final showCountBoth = WorkoutLogic.isDumbbellExercise(resolved) ||
        WorkoutLogic.isKettlebellExercise(resolved);
    final currentCountBoth =
        exPref?.countBoth ?? WorkoutLogic.defaultCountBoth(resolved);
    await showExerciseSettingsSheet(
      context,
      exerciseName: resolved.name,
      currentSetType: set.setType,
      currentRestSec: set.restSec ?? prefs.defaultRestSec,
      unit: unit,
      currentWeightStep: exPref?.stepForUnit(unit),
      resolvedAutoStep: resolvedAutoStep,
      onWeightStepChanged: (step) => ref
          .read(exercisePrefsProvider.notifier)
          .setWeightStep(resolved.id, unit, step),
      showCountBothToggle: showCountBoth,
      currentCountBoth: currentCountBoth,
      onCountBothChanged: (val) => ref
          .read(exercisePrefsProvider.notifier)
          .setCountBoth(resolved.id, val),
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
      onEditGymSetup: () => showGymSetupNoteDialog(
        context,
        ref,
        exerciseId: set.exerciseId,
        exerciseName: resolved.name,
      ),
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
    final replay = summary.replay;
    if (replay != null) {
      final sessions = ref.read(recentSessionsProvider).valueOrNull ?? const <WorkoutSession>[];
      final session = sessions.where((s) => s.id == widget.sessionId).firstOrNull;
      final sets = ref.read(sessionSetsProvider(widget.sessionId)).valueOrNull ?? const <LoggedSet>[];
      await showPostWorkoutReplay(
        context,
        data: replay,
        onSaveAsTemplate: sets.isNotEmpty
            ? () => _saveAsTemplateDialog(context, session, sets)
            : null,
      );
    } else {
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
    }
    if (context.mounted) {
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/');
      }
    }
  }
}
