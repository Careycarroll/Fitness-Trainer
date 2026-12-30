import 'dart:async' show StreamSubscription, unawaited;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../data/assets/exercise_def.dart';
import '../../data/db/app_database.dart';
import '../../engine/fatigue_budget_engine.dart';
import '../../engine/workout_logic.dart';
import '../../providers/app_providers.dart';
import '../../providers/busy_gym_provider.dart';
import '../../providers/coaching_provider.dart';
import '../../providers/fatigue_budget_provider.dart';
import '../../providers/logger_controller.dart';
import '../../providers/session_providers.dart';
import '../../providers/settings_provider.dart';
import '../../providers/wod_timer_provider.dart';
import '../../services/gym_hud_service.dart';
import '../theme/layout_breakpoints.dart';
import '../widgets/common/action_snackbar.dart';
import '../widgets/logger/add_exercise_sheet.dart';
import '../widgets/logger/busy_gym_sheet.dart';
import '../widgets/logger/card_mode_view.dart';
import '../widgets/logger/distance_mode_view.dart';
import '../widgets/logger/exercise_settings_sheet.dart';
import '../widgets/logger/fatigue_budget_strip.dart';
import '../widgets/logger/focus_mode_view.dart';
import '../widgets/logger/group_settings_sheet.dart';
import '../widgets/logger/gym_setup_pill.dart';
import '../widgets/logger/joint_twinge_sheet.dart';
import '../widgets/logger/list_mode_view.dart';
import '../widgets/logger/logger_dialogs.dart';
import '../widgets/logger/logger_options_sheet.dart';
import '../widgets/logger/plate_calculator_dialog.dart';
import '../widgets/logger/post_workout_replay_dialog.dart';
import '../widgets/logger/readiness_checkin_dialog.dart';
import '../widgets/logger/rest_timer_bar.dart';
import '../widgets/logger/swap_exercise_sheet.dart';
import '../widgets/logger/timer_mode_view.dart';
import '../widgets/logger/wallboard_mode_view.dart';

export '../widgets/logger/logger_options_sheet.dart' show LoggerViewMode;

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
  final Map<String, int> _lastAutoCompletedSteps = {};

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

  List<LoggedSet> _orderSets(List<WorkoutBlock> blocks, List<LoggedSet> rawSets) {
    return WorkoutLogic.orderSessionSetsForExecution<WorkoutBlock, LoggedSet>(
      blocks: blocks,
      sets: rawSets,
      blockIdOf: (b) => b.id,
      blockTypeOf: (b) => b.blockType,
      setBlockIdOf: (s) => s.blockId,
      setIdOf: (s) => s.id,
      exerciseIdOf: (s) => s.exerciseId,
      setTypeOf: (s) => s.setType,
      parentSetIdOf: (s) => s.parentSetId,
    );
  }

  void _syncWodAutoComplete(WodTimerState wodState) {
    if (!mounted) return;
    if (!ref.read(appPreferencesProvider).autoCompleteTimedSets) return;
    if (wodState.sessionId != widget.sessionId) return;
    final blkId = wodState.activeBlockId;
    if (blkId == null) return;
    if (wodState.elapsedSec == 0 && !wodState.running) {
      _lastAutoCompletedSteps[blkId] = 0;
      return;
    }
    final blocks =
        ref.read(sessionBlocksProvider(widget.sessionId)).valueOrNull ?? const <WorkoutBlock>[];
    final rawSets =
        ref.read(sessionSetsProvider(widget.sessionId)).valueOrNull ?? const <LoggedSet>[];
    final blk = blocks.where((b) => b.id == blkId).firstOrNull;
    if (blk == null) return;
    final exercises = ref.read(mergedExerciseCatalogProvider);
    final blkSets = rawSets.where((s) => s.blockId == blk.id).toList();
    final primarySets =
        blkSets.where((s) => s.setType != 'warmup' && s.parentSetId == null).toList();
    if (primarySets.isEmpty) return;
    final byExMap = <String, List<LoggedSet>>{};
    for (final s in primarySets) {
      byExMap.putIfAbsent(s.exerciseId, () => []).add(s);
    }
    final byEx = byExMap.values.toList();
    final maxLen = byEx.fold<int>(0, (acc, l) => l.length > acc ? l.length : acc);
    final roundLabels = <String>[];
    for (var r = 0; r < maxLen; r++) {
      for (final list in byEx) {
        if (r >= list.length) continue;
        final st = list[r];
        final name = resolveExerciseDisplay(st.exerciseId, exercises).name;
        final repTxt = st.reps != null
            ? '${st.reps} '
            : (st.durationSec != null ? '${st.durationSec}s ' : '');
        roundLabels.add('$repTxt$name');
      }
    }
    final movements = byEx.map((list) {
      final st = list.first;
      final name = resolveExerciseDisplay(st.exerciseId, exercises).name;
      final repTxt = st.reps != null
          ? '${st.reps} '
          : (st.durationSec != null ? '${st.durationSec}s ' : '');
      return '$repTxt$name';
    }).toList();
    final firstTimed = blkSets
        .where((s) => s.setType != 'warmup' && s.durationSec != null && s.durationSec! > 0)
        .firstOrNull;
    final wst = WorkoutLogic.computeConditioningState(
      mode: blk.blockType,
      elapsedSec: wodState.elapsedSec,
      roundsTarget: blk.roundsTarget,
      timeCapSec: blk.timeCapSec,
      movements: movements,
      roundLabels: roundLabels,
      intervalWorkSec: firstTimed?.durationSec,
      intervalRestSec: firstTimed?.restSec ?? blk.restBetweenRoundsSec ?? 0,
    );
    final prevSteps = _lastAutoCompletedSteps[blkId] ?? 0;
    if (wst.completedWorkSteps <= prevSteps) return;
    _lastAutoCompletedSteps[blkId] = wst.completedWorkSteps;

    final ctrl = ref.read(loggerControllerProvider(widget.sessionId));
    unawaited(
      ctrl.autoCompleteConditioningSteps(
        blkId,
        completedSteps: wst.completedWorkSteps,
      ),
    );

    final orderedSets = _orderSets(blocks, rawSets);
    final blkPrimaryOrdered = orderedSets
        .where((s) => s.blockId == blkId && s.setType != 'warmup' && s.parentSetId == null)
        .toList();
    if (wst.completedWorkSteps < blkPrimaryOrdered.length) {
      final nextSetId = blkPrimaryOrdered[wst.completedWorkSteps].id;
      final nextGlobalIdx = orderedSets.indexWhere((s) => s.id == nextSetId);
      if (nextGlobalIdx >= 0 && nextGlobalIdx != _focusedIndex && mounted) {
        setState(() => _focusedIndex = nextGlobalIdx);
      }
    }
  }

  void _handleWorkCountdownCompleted(String setId) {
    if (!mounted) return;
    if (!ref.read(appPreferencesProvider).autoCompleteTimedSets) return;
    final blocks =
        ref.read(sessionBlocksProvider(widget.sessionId)).valueOrNull ?? const <WorkoutBlock>[];
    final rawSets =
        ref.read(sessionSetsProvider(widget.sessionId)).valueOrNull ?? const <LoggedSet>[];
    final orderedSets = _orderSets(blocks, rawSets);
    final targetIdx = orderedSets.indexWhere((s) => s.id == setId);
    if (targetIdx < 0) return;
    final target = orderedSets[targetIdx];
    final ctrl = ref.read(loggerControllerProvider(widget.sessionId));
    unawaited(ctrl.completeTimedSet(target));
    final nextIdx = orderedSets.indexWhere(
      (s) => s.id != target.id && s.isComplete == 0,
      targetIdx + 1,
    );
    if (nextIdx >= 0 && nextIdx != _focusedIndex && mounted) {
      setState(() => _focusedIndex = nextIdx);
    }
  }

  Future<void> _handleVolumeKeyComplete() async {
    if (!mounted) return;
    final blocks =
        ref.read(sessionBlocksProvider(widget.sessionId)).valueOrNull ?? const <WorkoutBlock>[];
    final rawSets =
        ref.read(sessionSetsProvider(widget.sessionId)).valueOrNull ?? const <LoggedSet>[];
    final sets = _orderSets(blocks, rawSets);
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

  Future<void> _deleteSetWithUndo(
    BuildContext context,
    LoggerController ctrl,
    LoggedSet set,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final currentSets =
        ref.read(sessionSetsProvider(widget.sessionId)).valueOrNull ?? const <LoggedSet>[];
    final removedIdx = currentSets.indexWhere((s) => s.id == set.id);
    final undo = await ctrl.deleteSetWithUndo(set);
    if (mounted && removedIdx >= 0 && currentSets.length > 1) {
      final maxIdx = currentSets.length - 2;
      if (_focusedIndex > maxIdx) {
        setState(() => _focusedIndex = maxIdx);
      } else if (removedIdx < _focusedIndex && _focusedIndex > 0) {
        setState(() => _focusedIndex = _focusedIndex - 1);
      }
    }
    showActionSnackBar(
      messenger,
      message: 'Set removed',
      actionLabel: 'Undo',
      onAction: undo,
    );
  }

  void _setViewMode(LoggerViewMode next, {bool wallboard = false}) {
    final wasDistance = _mode == LoggerViewMode.distance && !_useWallboard;
    final isDistance = next == LoggerViewMode.distance && !wallboard;
    setState(() {
      _useWallboard = wallboard;
      _mode = next;
      if (_mode != LoggerViewMode.card) {
        _editOrder = false;
        _selectedBlockIds.clear();
      }
    });
    if (isDistance && !wasDistance) {
      unawaited(_gymHud.setKeepScreenOn(true));
    } else if (!isDistance && wasDistance) {
      unawaited(_gymHud.setKeepScreenOn(ref.read(appPreferencesProvider).keepScreenOn));
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<bool>(
      appPreferencesProvider.select((p) => p.keepScreenOn),
      (_, next) {
        if (_mode != LoggerViewMode.distance || _useWallboard) {
          unawaited(_gymHud.setKeepScreenOn(next));
        }
      },
    );
    ref.listen<bool>(
      appPreferencesProvider.select((p) => p.volumeKeyCompleteEnabled),
      (_, next) => unawaited(_gymHud.setVolumeKeyCapture(next)),
    );
    ref.listen<WodTimerState>(
      wodTimerProvider,
      (_, next) => _syncWodAutoComplete(next),
    );
    ref.listen<({int seq, String? setId})>(
      restTimerProvider.select(
        (s) => (seq: s.workCompletionSeq, setId: s.lastCompletedWorkSetId),
      ),
      (prev, next) {
        if (next.seq > (prev?.seq ?? 0) && next.setId != null) {
          _handleWorkCountdownCompleted(next.setId!);
        }
      },
    );

    final loggerPrefs = ref.watch(
      appPreferencesProvider.select(
        (p) => (
          weightUnit: p.weightUnit,
          plateIncrementKg: p.plateIncrementKg,
          plateIncrementLb: p.plateIncrementLb,
          defaultRestSec: p.defaultRestSec,
          wodPrepSec: p.wodPrepSec,
          avoidJoints: p.avoidJoints,
          timedAvoidJoints: p.timedAvoidJoints,
          colorblindStatusIconsEnabled: p.colorblindStatusIconsEnabled,
        ),
      ),
    );
    final effectiveAvoidJoints = computeEffectiveAvoidJoints(
      loggerPrefs.avoidJoints,
      loggerPrefs.timedAvoidJoints,
    );

    final blocks =
        ref.watch(sessionBlocksProvider(widget.sessionId)).valueOrNull ?? const <WorkoutBlock>[];
    final rawSets =
        ref.watch(sessionSetsProvider(widget.sessionId)).valueOrNull ?? const <LoggedSet>[];
    final sets = _orderSets(blocks, rawSets);
    final exercises = ref.watch(mergedExerciseCatalogProvider);
    final exercisePrefs = ref.watch(exercisePrefsProvider);
    final plateInventory = ref.watch(activePlateInventoryProvider);
    final fatigueSnapshot = ref.watch(liveFatigueBudgetProvider(widget.sessionId));
    final lockedEquip = ref.watch(busyGymLockoutProvider(widget.sessionId));
    final defaultPlateIncrement = loggerPrefs.weightUnit == 'kg'
        ? loggerPrefs.plateIncrementKg
        : loggerPrefs.plateIncrementLb;
    final session = ref.watch(sessionByIdProvider(widget.sessionId));
    final activeProfileBundle = ref.watch(activeEquipmentProfileProvider);
    final activeProfile = activeProfileBundle.profile;
    final activeEquip = activeProfileBundle.equipment;
    final ctrl = ref.read(loggerControllerProvider(widget.sessionId));

    final scheme = Theme.of(context).colorScheme;
    final layout = LayoutBreakpoints.of(context);
    final isShortLandscape = layout == AppLayoutClass.shortLandscape;
    final isWideScreen = layout == AppLayoutClass.wideTabletOrDesktop;
    final showWallboard = isWideScreen && _useWallboard;
    final isDistanceMode = !showWallboard && _mode == LoggerViewMode.distance;
    final focusedSet = sets.isNotEmpty ? sets[_focusedIndex.clamp(0, sets.length - 1)] : null;
    final focusedEx =
        focusedSet != null ? resolveExerciseDisplay(focusedSet.exerciseId, exercises) : null;

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: LayoutBreakpoints.appBarHeight(context),
        title: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => showRenameWorkoutDialog(context, ctrl, session?.title ?? 'Workout'),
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
                Icon(Icons.edit_outlined, size: 16, color: scheme.onSurfaceVariant),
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
              effectiveAvoidJoints,
            ),
          ),
          if (isWideScreen || isDistanceMode)
            IconButton(
              tooltip: isDistanceMode ? 'Exit Distance Mode' : 'Distance Mode (10ft)',
              icon: Icon(
                isDistanceMode ? Icons.fullscreen_exit : Icons.fullscreen,
                color: isDistanceMode ? scheme.primary : null,
              ),
              onPressed: () {
                if (isDistanceMode) {
                  _setViewMode(LoggerViewMode.focus, wallboard: isWideScreen);
                } else {
                  _setViewMode(LoggerViewMode.distance, wallboard: false);
                }
              },
            ),
          if (isWideScreen)
            IconButton(
              tooltip: showWallboard ? 'Exit Wallboard' : 'Gym Wallboard',
              icon: Icon(
                showWallboard ? Icons.view_sidebar : Icons.view_sidebar_outlined,
                color: showWallboard ? scheme.primary : null,
              ),
              onPressed: () => _setViewMode(
                _mode == LoggerViewMode.distance ? LoggerViewMode.focus : _mode,
                wallboard: !_useWallboard,
              ),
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
            onPressed: () => _openOptions(
              context,
              ctrl: ctrl,
              session: session,
              blocks: blocks,
              sets: sets,
              exercises: exercises,
              focusedSet: focusedSet,
              focusedEx: focusedEx,
              isWideScreen: isWideScreen,
              unit: loggerPrefs.weightUnit,
              avoidJoints: effectiveAvoidJoints,
              activeEquip: activeEquip,
              activeGymName: activeProfile?.name,
              fatigueSnapshot: fatigueSnapshot,
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          if (lockedEquip.isNotEmpty)
            _StatusStrip(
              icon: Icons.alt_route,
              color: const Color(0xFFD29922),
              message: 'Busy Gym: ${lockedEquip.join(', ')} locked',
              primaryLabel: 'Edit',
              onPrimary: () => _openBusyGymSheet(
                context,
                ctrl,
                blocks,
                sets,
                exercises,
                activeEquip,
                lockedEquip,
                effectiveAvoidJoints,
              ),
              onClear: () =>
                  ref.read(busyGymLockoutProvider(widget.sessionId).notifier).clear(),
            ),
          if (loggerPrefs.timedAvoidJoints.isNotEmpty)
            _StatusStrip(
              icon: Icons.healing_outlined,
              color: const Color(0xFFD29922),
              message: 'Protecting: ${loggerPrefs.timedAvoidJoints.keys.map((j) => j.replaceAll('_', ' ')).join(', ')}',
              primaryLabel: 'Flag',
              onPrimary: () => _openJointTwingeSheet(
                context,
                ctrl,
                focusedSet,
                focusedEx,
                exercises,
                activeEquip,
                effectiveAvoidJoints,
              ),
              onClear: () async {
                final notifier = ref.read(appPreferencesProvider.notifier);
                for (final joint in loggerPrefs.timedAvoidJoints.keys.toList()) {
                  await notifier.clearJointTwinge(joint);
                }
              },
            ),
          if (!showWallboard &&
              _mode != LoggerViewMode.timer &&
              !isDistanceMode &&
              sets.isNotEmpty)
            FatigueBudgetStrip(
              snapshot: fatigueSnapshot,
              showStatusIcons: loggerPrefs.colorblindStatusIconsEnabled,
              compact: isShortLandscape,
              onTap: () => _openFatigueSheet(
                context,
                ctrl,
                fatigueSnapshot,
                showStatusIcons: loggerPrefs.colorblindStatusIconsEnabled,
              ),
            ),
          () {
            final pendingAuto =
                ref.watch(pendingAutoregulationProvider(widget.sessionId));
            if (pendingAuto == null) return const SizedBox.shrink();
            final scheme = Theme.of(context).colorScheme;
            return Material(
              color: scheme.secondaryContainer,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  children: [
                    Icon(
                      pendingAuto.direction.name == 'increase'
                          ? Icons.trending_up
                          : Icons.trending_down,
                      size: 18,
                      color: scheme.onSecondaryContainer,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        pendingAuto.reason,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: scheme.onSecondaryContainer,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ),
                    TextButton(
                      onPressed: () => ref
                          .read(pendingAutoregulationProvider(widget.sessionId)
                              .notifier)
                          .state = null,
                      child: const Text('Dismiss'),
                    ),
                    FilledButton.tonal(
                      onPressed: () async {
                        final messenger = ScaffoldMessenger.of(context);
                        final undo = await ctrl
                            .applyAutoregulationSuggestion(pendingAuto);
                        showActionSnackBar(
                          messenger,
                          message:
                              'Updated ${pendingAuto.affectedSetCount} '
                              '${pendingAuto.exerciseName} set(s).',
                          actionLabel: 'Undo',
                          onAction: undo,
                        );
                      },
                      child: const Text('Apply'),
                    ),
                  ],
                ),
              ),
            );
          }(),
          if (_mode == LoggerViewMode.card && _editOrder)
            _EditOrderToolbar(
              selectedCount: _selectedBlockIds.length,
              groupType: _selectedGroupType,
              onGroupTypeChanged: (v) => setState(() => _selectedGroupType = v),
              onGroup: () async {
                await ctrl.groupSelectedBlocks(
                  _selectedBlockIds.toList(),
                  _selectedGroupType,
                );
                if (mounted) setState(() => _selectedBlockIds.clear());
              },
              onClear: () => setState(() => _selectedBlockIds.clear()),
            ),
          Expanded(
            child: showWallboard
                ? WallboardModeView(
                    sessionId: widget.sessionId,
                    onOpenFatigueSheet: () => _openFatigueSheet(
                      context,
                      ctrl,
                      fatigueSnapshot,
                      showStatusIcons: loggerPrefs.colorblindStatusIconsEnabled,
                    ),
                    blocks: blocks,
                    sets: sets,
                    exercises: exercises,
                    focusedIndex: _focusedIndex,
                    unit: loggerPrefs.weightUnit,
                    exercisePrefs: exercisePrefs,
                    plateInventory: plateInventory,
                    defaultPlateIncrement: defaultPlateIncrement,
                    defaultRestSec: loggerPrefs.defaultRestSec,
                    prepSec: loggerPrefs.wodPrepSec,
                    onChangeFocus: (i) => setState(() => _focusedIndex = i),
                    onStepWeight: (s, d) => ctrl.stepWeight(s, d, loggerPrefs.weightUnit),
                    onSetWeight: (s, v) => ctrl.setWeightDirect(s, v, loggerPrefs.weightUnit),
                    onStepReps: ctrl.stepReps,
                    onSetReps: ctrl.setRepsDirect,
                    onSetDuration: ctrl.setDurationSec,
                    onSetRir: ctrl.setRir,
                    onToggleComplete: ctrl.toggleComplete,
                    onDeleteSet: (s) => _deleteSetWithUndo(context, ctrl, s),
                    onEnterDistanceMode: () =>
                        _setViewMode(LoggerViewMode.distance, wallboard: false),
                    onOpenSetSettings: (s, ex) => _openSetSettings(
                      context,
                      ctrl,
                      s,
                      ex,
                      exercises,
                      activeEquip,
                      effectiveAvoidJoints,
                    ),
                    onOpenPlateCalculator: (s) =>
                        _openPlateCalc(context, ctrl, s, loggerPrefs.weightUnit),
                    onSaveWodScore: (blkId, dur, rounds, extra) => ctrl.saveWodScore(
                      blkId,
                      durationSec: dur,
                      roundsCompleted: rounds,
                      extraReps: extra,
                    ),
                    onAddExercise: () =>
                        _openAddExercise(context, ctrl, blocks, sets, exercises),
                  )
                : switch (_mode) {
                    LoggerViewMode.focus => FocusModeView(
                        blocks: blocks,
                        sets: sets,
                        exercises: exercises,
                        focusedIndex: _focusedIndex,
                        unit: loggerPrefs.weightUnit,
                        exercisePrefs: exercisePrefs,
                        plateInventory: plateInventory,
                        defaultPlateIncrement: defaultPlateIncrement,
                        onChangeFocus: (i) => setState(() => _focusedIndex = i),
                        onStepWeight: (s, d) => ctrl.stepWeight(s, d, loggerPrefs.weightUnit),
                        onSetWeight: (s, v) => ctrl.setWeightDirect(s, v, loggerPrefs.weightUnit),
                        onStepReps: ctrl.stepReps,
                        onSetReps: ctrl.setRepsDirect,
                        onSetDuration: ctrl.setDurationSec,
                        onSetRir: ctrl.setRir,
                        onToggleComplete: ctrl.toggleComplete,
                        onDeleteSet: (s) => _deleteSetWithUndo(context, ctrl, s),
                        onOpenSetSettings: (s, ex) => _openSetSettings(
                          context,
                          ctrl,
                          s,
                          ex,
                          exercises,
                          activeEquip,
                          effectiveAvoidJoints,
                        ),
                        onOpenPlateCalculator: (s) =>
                            _openPlateCalc(context, ctrl, s, loggerPrefs.weightUnit),
                        onAddExercise: () =>
                            _openAddExercise(context, ctrl, blocks, sets, exercises),
                      ),
                    LoggerViewMode.list => SafeArea(
                        top: false,
                        child: ListModeView(
                        blocks: blocks,
                        sets: sets,
                        exercises: exercises,
                        unit: loggerPrefs.weightUnit,
                        exercisePrefs: exercisePrefs,
                        plateInventory: plateInventory,
                        defaultPlateIncrement: defaultPlateIncrement,
                        focusedSetId: focusedSet?.id,
                        onSelectSet: (s) {
                          final idx = sets.indexWhere((x) => x.id == s.id);
                          if (idx >= 0) setState(() => _focusedIndex = idx);
                        },
                        onStepWeight: (s, d) => ctrl.stepWeight(s, d, loggerPrefs.weightUnit),
                        onSetWeight: (s, v) => ctrl.setWeightDirect(s, v, loggerPrefs.weightUnit),
                        onStepReps: ctrl.stepReps,
                        onSetReps: ctrl.setRepsDirect,
                        onSetDuration: ctrl.setDurationSec,
                        onToggleComplete: ctrl.toggleComplete,
                        onDeleteSet: (s) => _deleteSetWithUndo(context, ctrl, s),
                        onAddSet: ctrl.addSet,
                        onOpenSetSettings: (s, ex) => _openSetSettings(
                          context,
                          ctrl,
                          s,
                          ex,
                          exercises,
                          activeEquip,
                          effectiveAvoidJoints,
                        ),
                        onOpenPlateCalculator: (s) =>
                            _openPlateCalc(context, ctrl, s, loggerPrefs.weightUnit),
                        onSaveWodScore: (blkId, dur, rounds, extra) => ctrl.saveWodScore(
                          blkId,
                          durationSec: dur,
                          roundsCompleted: rounds,
                          extraReps: extra,
                        ),
                        onAddExercise: () =>
                            _openAddExercise(context, ctrl, blocks, sets, exercises),
                        ),
                      ),
                    LoggerViewMode.card => SafeArea(
                        top: false,
                        child: CardModeView(
                        blocks: blocks,
                        sets: sets,
                        exercises: exercises,
                        unit: loggerPrefs.weightUnit,
                        exercisePrefs: exercisePrefs,
                        plateInventory: plateInventory,
                        defaultPlateIncrement: defaultPlateIncrement,
                        editOrder: _editOrder,
                        selectedBlockIds: _selectedBlockIds,
                        onToggleBlockSelection: (id) {
                          setState(() {
                            if (!_selectedBlockIds.remove(id)) {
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
                        onStepWeight: (s, d) => ctrl.stepWeight(s, d, loggerPrefs.weightUnit),
                        onSetWeight: (s, v) => ctrl.setWeightDirect(s, v, loggerPrefs.weightUnit),
                        onStepReps: ctrl.stepReps,
                        onSetReps: ctrl.setRepsDirect,
                        onToggleComplete: ctrl.toggleComplete,
                        onDeleteSet: (s) => _deleteSetWithUndo(context, ctrl, s),
                        onAddSet: ctrl.addSet,
                        onOpenSetSettings: (s, ex) => _openSetSettings(
                          context,
                          ctrl,
                          s,
                          ex,
                          exercises,
                          activeEquip,
                          effectiveAvoidJoints,
                        ),
                        onOpenPlateCalculator: (s) =>
                            _openPlateCalc(context, ctrl, s, loggerPrefs.weightUnit),
                        onOpenExerciseHistoryInfo: (blkId, ex) =>
                            showExerciseHistoryInfoSheet(
                          context,
                          ctrl: ctrl,
                          sessionId: widget.sessionId,
                          blockId: blkId,
                          ex: ex,
                          unit: loggerPrefs.weightUnit,
                        ),
                        onSwapExercise: (blkId, target) async {
                          final currentWt = sets
                              .where((s) =>
                                  s.blockId == blkId &&
                                  s.exerciseId == target.id &&
                                  s.isComplete == 0 &&
                                  s.setType != 'warmup' &&
                                  (s.weightKg ?? 0) > 0)
                              .map((s) => s.weightKg)
                              .firstOrNull;
                          final replacement = await showSwapExerciseSheet(
                            context,
                            target: target,
                            catalog: exercises.values,
                            availableEquipment: activeEquip,
                            avoidJoints: effectiveAvoidJoints,
                            currentWeightKg: currentWt,
                            unit: loggerPrefs.weightUnit,
                          );
                          if (replacement != null) {
                            await ctrl.swapExercise(blkId, target.id, replacement);
                          }
                        },
                        onDeleteBlock: (blk, blkSets) async {
                          final messenger = ScaffoldMessenger.of(context);
                          final undo = await ctrl.deleteBlockWithUndo(blk, blkSets);
                          showActionSnackBar(
                            messenger,
                            message: 'Deleted "${blk.title ?? 'Block'}"',
                            actionLabel: 'Undo',
                            onAction: undo,
                          );
                        },
                        onAddExercise: () =>
                            _openAddExercise(context, ctrl, blocks, sets, exercises),
                        ),
                      ),
                    LoggerViewMode.timer => TimerModeView(
                        blocks: blocks,
                        sets: sets,
                        exercises: exercises,
                        focusedIndex: _focusedIndex,
                        unit: loggerPrefs.weightUnit,
                        defaultRestSec: loggerPrefs.defaultRestSec,
                        prepSec: loggerPrefs.wodPrepSec,
                        onChangeFocus: (i) => setState(() => _focusedIndex = i),
                        onToggleComplete: ctrl.toggleComplete,
                        onSaveWodScore: (blkId, dur, rounds, extra) => ctrl.saveWodScore(
                          blkId,
                          durationSec: dur,
                          roundsCompleted: rounds,
                          extraReps: extra,
                        ),
                        onAddExercise: () =>
                            _openAddExercise(context, ctrl, blocks, sets, exercises),
                      ),
                    LoggerViewMode.distance => DistanceModeView(
                        sessionId: widget.sessionId,
                        blocks: blocks,
                        sets: sets,
                        exercises: exercises,
                        focusedIndex: _focusedIndex,
                        unit: loggerPrefs.weightUnit,
                        exercisePrefs: exercisePrefs,
                        plateInventory: plateInventory,
                        defaultRestSec: loggerPrefs.defaultRestSec,
                        prepSec: loggerPrefs.wodPrepSec,
                        onChangeFocus: (i) => setState(() => _focusedIndex = i),
                        onToggleComplete: ctrl.toggleComplete,
                        onExit: () => _setViewMode(
                          LoggerViewMode.focus,
                          wallboard: isWideScreen,
                        ),
                        onAddExercise: () =>
                            _openAddExercise(context, ctrl, blocks, sets, exercises),
                      ),
                  },
          ),
          if (!showWallboard &&
              _mode != LoggerViewMode.timer &&
              !isDistanceMode &&
              !(isShortLandscape && _mode == LoggerViewMode.focus))
            const RestTimerBar(),
        ],
      ),
    );
  }

  Future<void> _openOptions(
    BuildContext context, {
    required LoggerController ctrl,
    required WorkoutSession? session,
    required List<WorkoutBlock> blocks,
    required List<LoggedSet> sets,
    required Map<String, ExerciseDef> exercises,
    required LoggedSet? focusedSet,
    required ExerciseDef? focusedEx,
    required bool isWideScreen,
    required String unit,
    required Set<String> avoidJoints,
    required Set<String> activeEquip,
    required String? activeGymName,
    required LiveFatigueSnapshot fatigueSnapshot,
  }) async {
    double best1RmKg = 0.0;
    if (focusedSet != null) {
      for (final s in sets.where((x) => x.exerciseId == focusedSet.exerciseId)) {
        final est =
            WorkoutLogic.estimate1RmKg(s.weightKg ?? 0.0, s.reps ?? 0, rir: s.rir);
        if (est > best1RmKg) best1RmKg = est;
      }
    }

    final checkIn = ref.read(readinessProvider)[widget.sessionId];
    final readinessLabel = checkIn != null
        ? 'Readiness: ${checkIn.score} (${checkIn.tier.name[0].toUpperCase()}${checkIn.tier.name.substring(1)})'
        : 'Readiness Check-In';
    final usedStr = fatigueSnapshot.completedFatigue % 1 == 0
        ? fatigueSnapshot.completedFatigue.toInt().toString()
        : fatigueSnapshot.completedFatigue.toStringAsFixed(1);
    final budStr = fatigueSnapshot.effectiveBudget % 1 == 0
        ? fatigueSnapshot.effectiveBudget.toInt().toString()
        : fatigueSnapshot.effectiveBudget.toStringAsFixed(1);
    final mrvTag = fatigueSnapshot.overMrvCount > 0
        ? '${fatigueSnapshot.overMrvCount} over MRV'
        : (fatigueSnapshot.willExceedMrvCount > 0
            ? '${fatigueSnapshot.willExceedMrvCount} → MRV'
            : 'MRV OK');

    await showLoggerOptionsSheet(
      context,
      title: focusedEx?.name ?? session?.title ?? 'Workout Options',
      isWideScreen: isWideScreen,
      useWallboard: _useWallboard,
      currentMode: _mode,
      isCompleted: session?.status == 'completed',
      hasSets: sets.isNotEmpty,
      editOrder: _editOrder,
      focusedSet: focusedSet,
      focusedEx: focusedEx,
      unit: unit,
      best1RmKg: best1RmKg,
      readinessLabel: readinessLabel,
      fatigueLabel: 'Fatigue: $usedStr / $budStr · $mrvTag',
      onSelectWallboard: () => _setViewMode(LoggerViewMode.focus, wallboard: true),
      onSelectMode: (next) => _setViewMode(next, wallboard: false),
      onApply1RmPercentWeight: (w) {
        if (focusedSet != null) ctrl.setWeightDirect(focusedSet, w, unit);
      },
      onOpenPlateCalculator: () {
        if (focusedSet != null) _openPlateCalc(context, ctrl, focusedSet, unit);
      },
      onOpenHistoryInfo: () {
        if (focusedSet != null && focusedEx != null) {
          showExerciseHistoryInfoSheet(
            context,
            ctrl: ctrl,
            sessionId: widget.sessionId,
            blockId: focusedSet.blockId,
            ex: focusedEx,
            unit: unit,
          );
        }
      },
      onSwapExercise: () async {
        if (focusedSet == null || focusedEx == null) return;
        final replacement = await showSwapExerciseSheet(
          context,
          target: focusedEx,
          catalog: exercises.values,
          availableEquipment: activeEquip,
          avoidJoints: avoidJoints,
          currentWeightKg: focusedSet.weightKg,
          unit: unit,
        );
        if (replacement != null) {
          await ctrl.swapExercise(focusedSet.blockId, focusedEx.id, replacement);
        }
      },
      onFlagJointTwinge: () => _openJointTwingeSheet(
        context,
        ctrl,
        focusedSet,
        focusedEx,
        exercises,
        activeEquip,
        avoidJoints,
      ),
      onCopyLastSession: () async {
        if (focusedSet == null || focusedEx == null) return;
        final messenger = ScaffoldMessenger.of(context);
        final copied = await ctrl.copyLastSession(focusedSet.blockId, focusedEx.id);
        messenger.showSnackBar(
          SnackBar(
            content: Text(
              copied > 0 ? 'Copied $copied set(s) from last session.' : 'No prior session found.',
            ),
          ),
        );
      },
      onAddWarmupSets: () async {
        if (focusedSet == null || focusedEx == null) return;
        final messenger = ScaffoldMessenger.of(context);
        await ctrl.addWarmupSets(focusedSet.blockId, focusedEx.id);
        messenger.showSnackBar(const SnackBar(content: Text('Added 3 warm-up sets.')));
      },
      onDeleteFocusedSet: focusedSet != null
          ? () => _deleteSetWithUndo(context, ctrl, focusedSet)
          : null,
      onAddExercise: () => _openAddExercise(context, ctrl, blocks, sets, exercises),
      onToggleEditBlocks: () => setState(() {
        _editOrder = !_editOrder;
        if (_editOrder) {
          _useWallboard = false;
          _mode = LoggerViewMode.card;
        } else {
          _selectedBlockIds.clear();
        }
      }),
      onRenameWorkout: () => showRenameWorkoutDialog(context, ctrl, session?.title ?? 'Workout'),
      onEditSessionMeta: () => showSessionMetaDialog(context, ctrl, session, activeGymName),
      onOpenReadiness: () async {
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
          showActionSnackBar(
            messenger,
            message:
                'Applied ${result.plan.label}: ${scaled.updatedSets} scaled'
                '${scaled.trimmedSets > 0 ? ', ${scaled.trimmedSets} trimmed' : ''}',
            actionLabel: 'Undo',
            onAction: scaled.undo,
          );
        }
      },
      onOpenFatigue: () => _openFatigueSheet(context, ctrl, fatigueSnapshot),
      onSaveAsTemplate: () => showSaveAsTemplateDialog(context, ref, session, sets),
      onViewReplay: () async {
        final replay = await ctrl.buildReplayForSession(widget.sessionId);
        if (context.mounted) {
          await showPostWorkoutReplay(
            context,
            data: replay,
            onSaveAsTemplate: sets.isNotEmpty
                ? () => showSaveAsTemplateDialog(context, ref, session, sets)
                : null,
          );
        }
      },
      onReopenWorkout: () async {
        final messenger = ScaffoldMessenger.of(context);
        await ctrl.reopenSession();
        messenger.showSnackBar(const SnackBar(content: Text('Workout reopened.')));
      },
    );
  }

  Future<void> _openJointTwingeSheet(
    BuildContext context,
    LoggerController ctrl,
    LoggedSet? focusedSet,
    ExerciseDef? focusedEx,
    Map<String, ExerciseDef> exercises,
    Set<String> activeEquip,
    Set<String> avoidJoints,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final result = await showJointTwingeSheet(
      context,
      focusedExercise: focusedEx,
      catalog: exercises.values,
      availableEquipment: activeEquip,
      existingAvoidJoints: avoidJoints,
    );
    if (result == null || result.joints.isEmpty) return;

    final notifier = ref.read(appPreferencesProvider.notifier);
    for (final joint in result.joints) {
      await notifier.flagJointTwinge(joint, days: result.days);
    }

    final swapTo = result.swapTo;
    if (swapTo != null && focusedSet != null && focusedEx != null) {
      final prevEx = focusedEx;
      await ctrl.swapExercise(focusedSet.blockId, focusedEx.id, swapTo);
      showActionSnackBar(
        messenger,
        message:
            'Flagged ${result.joints.join(', ').replaceAll('_', ' ')} & swapped to ${swapTo.name}',
        actionLabel: 'Undo Swap',
        onAction: () => ctrl.swapExercise(focusedSet.blockId, swapTo.id, prevEx),
      );
    } else {
      final durLabel = result.days == null ? 'until cleared' : 'for ${result.days}d';
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            'Protecting ${result.joints.join(', ').replaceAll('_', ' ')} $durLabel.',
          ),
        ),
      );
    }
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
      unit: ref.read(appPreferencesProvider).weightUnit,
      onLockedChanged: (next) {
        ref.read(busyGymLockoutProvider(widget.sessionId).notifier)
          ..clear()
          ..lockAll(next);
      },
      onApply: (actions) async {
        final res = await ctrl.applyBusyGymReroute(actions);
        if (context.mounted) {
          showActionSnackBar(
            ScaffoldMessenger.of(context),
            message:
                'Re-routed ${res.swappedExercises + res.deferredBlocks} '
                '(${res.swappedExercises} swapped, ${res.deferredBlocks} deferred)',
            actionLabel: 'Undo',
            onAction: res.undo,
          );
        }
      },
    );
  }

  Future<void> _openFatigueSheet(
    BuildContext context,
    LoggerController ctrl,
    LiveFatigueSnapshot snapshot, {
    bool showStatusIcons = false,
  }) async {
    await showFatigueBudgetSheet(
      context,
      snapshot: snapshot,
      showStatusIcons: showStatusIcons,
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
                final messenger = ScaffoldMessenger.of(context);
                if (result.trimmedSets > 0) {
                  showActionSnackBar(
                    messenger,
                    message:
                        'Trimmed ${result.trimmedSets} set${result.trimmedSets == 1 ? '' : 's'} from over-limit lifts.',
                    actionLabel: 'Undo',
                    onAction: result.undo,
                  );
                } else {
                  messenger.showSnackBar(
                    const SnackBar(content: Text('No trimmable working sets remain.')),
                  );
                }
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
      await ctrl.addExercise(picked.exercise, targetBlockId: picked.targetBlockId);
    }
  }

  Future<void> _openPlateCalc(
    BuildContext context,
    LoggerController ctrl,
    LoggedSet set,
    String unit,
  ) async {
    final inv = ref.read(activePlateInventoryProvider);
    final ex = ref.read(mergedExerciseCatalogProvider)[set.exerciseId];
    final bar = ex != null
        ? inv.barWeightFor(ex.equipment, unit)
        : (unit == 'kg' ? inv.barWeightKg : inv.barWeightLb);
    final curDisp = WorkoutLogic.kgToDisplay(set.weightKg, unit);
    final total = await showPlateCalculatorDialog(
      context,
      unit: unit,
      initialBarWeight: bar,
      inventory: inv,
      initialTargetWeight: curDisp > 0 ? curDisp : null,
    );
    if (total != null) {
      await ctrl.setWeightDirect(set, total, unit);
    }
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
      onEditSetNote: () => showSetNoteDialog(context, ctrl, set),
      onEditGymSetup: () => showGymSetupNoteDialog(
        context,
        ref,
        exerciseId: set.exerciseId,
        exerciseName: resolved.name,
      ),
      onOpenPlateCalculator: () => _openPlateCalc(context, ctrl, set, unit),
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
      onFlagJointTwinge: () => _openJointTwingeSheet(
        context,
        ctrl,
        set,
        resolved,
        exercises,
        activeEquip,
        avoidJoints,
      ),
      onDeleteSet: () => _deleteSetWithUndo(context, ctrl, set),
    );
  }

  Future<void> _finish(BuildContext context, LoggerController ctrl) async {
    final summary = await ctrl.finishSession();
    final achievedGoals =
        await ref.read(trainingGoalsProvider.notifier).evaluateAndMarkAchievedGoals();
    if (!context.mounted) return;
    final replay = summary.replay;
    if (replay != null) {
      final session = ref.read(sessionByIdProvider(widget.sessionId));
      final sets =
          ref.read(sessionSetsProvider(widget.sessionId)).valueOrNull ?? const <LoggedSet>[];
      await showPostWorkoutReplay(
        context,
        data: replay,
        achievedGoals: achievedGoals,
        onSaveAsTemplate: sets.isNotEmpty
            ? () => showSaveAsTemplateDialog(context, ref, session, sets)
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

class _StatusStrip extends StatelessWidget {
  const _StatusStrip({
    required this.icon,
    required this.color,
    required this.message,
    required this.primaryLabel,
    required this.onPrimary,
    required this.onClear,
  });

  final IconData icon;
  final Color color;
  final String message;
  final String primaryLabel;
  final VoidCallback onPrimary;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        border: Border(bottom: BorderSide(color: color.withValues(alpha: 0.45))),
      ),
      child: Row(
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              message,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: color,
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
          TextButton(
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            onPressed: onPrimary,
            child: Text(primaryLabel),
          ),
          TextButton(
            style: TextButton.styleFrom(
              visualDensity: VisualDensity.compact,
              padding: const EdgeInsets.symmetric(horizontal: 8),
            ),
            onPressed: onClear,
            child: const Text('Clear'),
          ),
        ],
      ),
    );
  }
}

class _EditOrderToolbar extends StatelessWidget {
  const _EditOrderToolbar({
    required this.selectedCount,
    required this.groupType,
    required this.onGroupTypeChanged,
    required this.onGroup,
    required this.onClear,
  });

  final int selectedCount;
  final String groupType;
  final ValueChanged<String> onGroupTypeChanged;
  final VoidCallback onGroup;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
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
            '$selectedCount selected',
            style: Theme.of(context).textTheme.labelLarge?.copyWith(fontWeight: FontWeight.bold),
          ),
          DropdownButton<String>(
            value: groupType,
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
              if (v != null) onGroupTypeChanged(v);
            },
          ),
          FilledButton.icon(
            icon: const Icon(Icons.link, size: 16),
            label: const Text('Group'),
            onPressed: selectedCount >= 2 ? onGroup : null,
          ),
          if (selectedCount > 0)
            TextButton(onPressed: onClear, child: const Text('Clear')),
        ],
      ),
    );
  }
}
