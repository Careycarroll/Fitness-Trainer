import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/assets/exercise_def.dart';
import '../../../data/db/app_database.dart';
import '../../../engine/plate_inventory.dart';
import '../../../engine/workout_logic.dart';
import '../../../providers/app_providers.dart';
import '../../../providers/engine_providers.dart';
import '../../../providers/fatigue_budget_provider.dart';
import '../../../providers/progression_provider.dart';
import '../../../providers/session_providers.dart';
import '../../../providers/settings_provider.dart';
import '../../../providers/wod_timer_provider.dart';
import 'animated_complete_button.dart';
import 'fatigue_budget_strip.dart';
import 'gym_setup_pill.dart';
import 'numeric_entry_sheet.dart';
import 'plate_stack_graphic.dart';

/// Adaptive two-pane Tablet / Desktop Gym Wallboard (#216):
/// - Left pane (~58%): high-visibility Rest/WOD clock readable from across the room,
///   focused active exercise with giant steppers, inline plate loader, and form cues.
/// - Right pane (~42%): full workout exercise queue + live 7-day weekly muscle-volume summary.
class WallboardModeView extends ConsumerWidget {
  const WallboardModeView({
    super.key,
    required this.sessionId,
    required this.onOpenFatigueSheet,
    required this.blocks,
    required this.sets,
    required this.exercises,
    required this.focusedIndex,
    required this.unit,
    this.exercisePrefs = const {},
    this.plateInventory,
    this.defaultPlateIncrement,
    required this.defaultRestSec,
    required this.prepSec,
    required this.onChangeFocus,
    required this.onStepWeight,
    required this.onSetWeight,
    required this.onStepReps,
    required this.onSetReps,
    required this.onSetDuration,
    required this.onSetRir,
    required this.onToggleComplete,
    required this.onOpenSetSettings,
    required this.onOpenPlateCalculator,
    required this.onSaveWodScore,
    this.onDeleteSet,
    this.onEnterDistanceMode,
    this.onAddExercise,
  });

  final String sessionId;
  final VoidCallback onOpenFatigueSheet;
  final List<WorkoutBlock> blocks;
  final List<LoggedSet> sets;
  final Map<String, ExerciseDef> exercises;
  final int focusedIndex;
  final String unit;
  final Map<String, ExercisePref> exercisePrefs;
  final GymPlateInventory? plateInventory;
  final double? defaultPlateIncrement;
  final int defaultRestSec;
  final int prepSec;
  final ValueChanged<int> onChangeFocus;
  final void Function(LoggedSet set, double delta) onStepWeight;
  final void Function(LoggedSet set, double value) onSetWeight;
  final void Function(LoggedSet set, int delta) onStepReps;
  final void Function(LoggedSet set, int value) onSetReps;
  final void Function(LoggedSet set, int value) onSetDuration;
  final void Function(LoggedSet set, double? rir) onSetRir;
  final ValueChanged<LoggedSet> onToggleComplete;
  final void Function(LoggedSet set, ExerciseDef? ex) onOpenSetSettings;
  final ValueChanged<LoggedSet> onOpenPlateCalculator;
  final void Function(String blockId, int durationSec, int? rounds, int? extraReps) onSaveWodScore;
  final ValueChanged<LoggedSet>? onDeleteSet;
  final VoidCallback? onEnterDistanceMode;
  final VoidCallback? onAddExercise;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (sets.isEmpty) {
      return Center(
        child: FilledButton.icon(
          onPressed: onAddExercise,
          icon: const Icon(Icons.add),
          label: const Text('Add Exercise'),
        ),
      );
    }

    final idx = focusedIndex.clamp(0, sets.length - 1);
    final activeSet = sets[idx];
    final activeBlock = blocks.where((b) => b.id == activeSet.blockId).firstOrNull;
    final activeEx = resolveExerciseDisplay(activeSet.exerciseId, exercises);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // LEFT PANE: High-visibility Clock + Giant Active Exercise HUD
          Expanded(
            flex: 58,
            child: _buildLeftPane(context, ref, activeBlock, activeSet, activeEx, idx),
          ),
          const SizedBox(width: 16),
          // RIGHT PANE: Full Workout Queue + Live Weekly Muscle Volume
          Expanded(
            flex: 42,
            child: _buildRightPane(context, ref, activeSet.id),
          ),
        ],
      ),
    );
  }

  Widget _buildLeftPane(
    BuildContext context,
    WidgetRef ref,
    WorkoutBlock? blk,
    LoggedSet activeSet,
    ExerciseDef ex,
    int idx,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final isCond = blk != null && WorkoutLogic.condBlockTypes.contains(blk.blockType);
    final isTime = ex.trackingType == 'time' ||
        (activeSet.durationSec != null && activeSet.reps == null);
    final wtDisp = WorkoutLogic.kgToDisplay(activeSet.weightKg, unit);
    final wtStr = WorkoutLogic.formatNum(wtDisp).isEmpty ? '0' : WorkoutLogic.formatNum(wtDisp);
    final pref = exercisePrefs[ex.id];
    final step = WorkoutLogic.weightStepFor(
      ex,
      unit,
      customStep: pref?.stepForUnit(unit),
      defaultPlateIncrement: defaultPlateIncrement,
    );
    final header = WorkoutLogic.weightHeaderLabel(
      ex,
      unit,
      countBothOverride: pref?.countBoth,
    );
    final mult = WorkoutLogic.volumeLoadMultiplier(
      ex,
      countBothOverride: pref?.countBoth,
    );
    final loadLabel = mult == 2.0
        ? 'LOAD (${header.toUpperCase()}) · ×2'
        : 'LOAD (${header.toUpperCase()})';
    final plates = !isTime
        ? WorkoutLogic.formatInlinePlates(
            wtDisp,
            unit,
            equipment: ex.equipment,
            inventory: plateInventory,
          )
        : null;
    final badge = WorkoutLogic.setTypeBadge(activeSet.setType, activeSet.dropIndex, idx + 1);
    final instructions = ref.watch(instructionsProvider).valueOrNull ?? const {};
    final cues = instructions[ex.id]?.steps.take(2).toList() ?? const <String>[];
    final gesturePrefs = ref.watch(
      appPreferencesProvider.select(
        (p) => (
          gestureShortcutsEnabled: p.gestureShortcutsEnabled,
          hapticsEnabled: p.hapticsEnabled,
          showCoachNotes: p.showCoachNotes,
        ),
      ),
    );

    final activeCard = Card(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: scheme.primary.withValues(alpha: 0.6), width: 1.5),
          ),
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    ActionChip(
                      label: Text(
                        activeSet.parentSetId != null ? '↳ $badge' : badge,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                      onPressed: () => onOpenSetSettings(activeSet, ex),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            ex.name,
                            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                                  fontWeight: FontWeight.w800,
                                ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            'Set ${idx + 1} of ${sets.length}${activeSet.isPr == 1 ? ' · ★ PR!' : ''}',
                            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                  color: scheme.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ],
                      ),
                    ),
                    if (onEnterDistanceMode != null)
                      IconButton(
                        tooltip: 'Distance Mode (10ft)',
                        icon: const Icon(Icons.fullscreen),
                        onPressed: onEnterDistanceMode,
                      ),
                    if (activeSet.isComplete == 0 && onDeleteSet != null)
                      IconButton(
                        tooltip: 'Remove set',
                        icon: Icon(Icons.delete_outline, color: scheme.error),
                        onPressed: () => onDeleteSet!(activeSet),
                      ),
                    IconButton(
                      tooltip: 'Set Options',
                      icon: const Icon(Icons.more_vert),
                      onPressed: () => onOpenSetSettings(activeSet, ex),
                    ),
                  ],
                ),
                if (plates != null) ...[
                  const SizedBox(height: 10),
                  InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: () => onOpenPlateCalculator(activeSet),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          PlateStackGraphic.fromLoad(
                            totalWeightDisplay: wtDisp,
                            unit: unit,
                            equipment: ex.equipment,
                            inventory: plateInventory,
                            maxHeight: 26,
                            showLabels: false,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              plates,
                              style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ),
                          Text(
                            'Plates',
                            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                  color: scheme.primary,
                                ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                if (activeSet.notes != null && activeSet.notes!.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    '📝 ${activeSet.notes!.trim()}',
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: scheme.primary,
                        ),
                  ),
                ],
                GymSetupNotePill(
                  exerciseId: ex.id,
                  exerciseName: ex.name,
                  padding: const EdgeInsets.only(top: 8),
                ),
                if (gesturePrefs.showCoachNotes)
                  Builder(
                    builder: (ctx) {
                      final note = ref.watch(
                        exerciseCoachNoteProvider((exerciseId: ex.id, unit: unit)),
                      );
                      if (note == null) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () => onOpenSetSettings(activeSet, ex),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: scheme.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.auto_awesome_outlined,
                                  size: 14,
                                  color: scheme.primary,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    note,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(ctx).textTheme.labelMedium?.copyWith(
                                          color: scheme.primary,
                                          fontWeight: FontWeight.w600,
                                        ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                const SizedBox(height: 18),

                // Giant Side-by-Side Steppers
                if (!isTime)
                  Row(
                    children: [
                      Expanded(
                        child: _GiantWallboardStepper(
                          label: loadLabel,
                          value: wtStr,
                          onDec: () => onStepWeight(activeSet, -step),
                          onInc: () => onStepWeight(activeSet, step),
                          onTapValue: () async {
                            final entered = await showNumericEntrySheet(
                              context,
                              title: 'Enter Load ($header)',
                              initialValue: wtStr,
                              allowDecimal: true,
                              suffix: header,
                            );
                            if (entered != null) onSetWeight(activeSet, entered);
                          },
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: _GiantWallboardStepper(
                          label: 'REPS',
                          value: '${activeSet.reps ?? 0}',
                          onDec: () => onStepReps(activeSet, -1),
                          onInc: () => onStepReps(activeSet, 1),
                          onTapValue: () async {
                            final entered = await showNumericEntrySheet(
                              context,
                              title: 'Enter Reps',
                              initialValue: '${activeSet.reps ?? 0}',
                              allowDecimal: false,
                            );
                            if (entered != null) onSetReps(activeSet, entered.round());
                          },
                        ),
                      ),
                    ],
                  )
                else
                  _GiantWallboardStepper(
                    label: 'DURATION (SEC)',
                    value: '${activeSet.durationSec ?? 45}s',
                    onDec: () => onSetDuration(
                      activeSet,
                      ((activeSet.durationSec ?? 45) - 5).clamp(0, 7200),
                    ),
                    onInc: () => onSetDuration(
                      activeSet,
                      ((activeSet.durationSec ?? 45) + 5).clamp(0, 7200),
                    ),
                    onTapValue: () async {
                      final entered = await showNumericEntrySheet(
                        context,
                        title: 'Enter Duration (sec)',
                        initialValue: '${activeSet.durationSec ?? 45}',
                        allowDecimal: false,
                        suffix: 's',
                      );
                      if (entered != null) onSetDuration(activeSet, entered.round());
                    },
                  ),

                if (ref.watch(
                      appPreferencesProvider.select((p) => p.showWallboardRirStrip),
                    ) &&
                    !isTime &&
                    !isCond) ...[
                  const SizedBox(height: 16),
                  _buildRirPillStrip(context, ref, activeSet),
                ],

                const SizedBox(height: 18),
                Row(
                  children: [
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(100, 54),
                      ),
                      onPressed: idx > 0 ? () => onChangeFocus(idx - 1) : null,
                      icon: const Icon(Icons.chevron_left),
                      label: const Text('Prev'),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: AnimatedCompleteButton(
                        isComplete: activeSet.isComplete == 1,
                        isPr: activeSet.isPr == 1,
                        minHeight: 54,
                        fontSize: 17,
                        onPressed: () => onToggleComplete(activeSet),
                      ),
                    ),
                    const SizedBox(width: 12),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(100, 54),
                      ),
                      onPressed: idx < sets.length - 1 ? () => onChangeFocus(idx + 1) : null,
                      iconAlignment: IconAlignment.end,
                      icon: const Icon(Icons.chevron_right),
                      label: const Text('Next'),
                    ),
                  ],
                ),

                // Form Cues Strip
                if (cues.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'FORM CUES',
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1.0,
                              ),
                        ),
                        const SizedBox(height: 6),
                        for (var i = 0; i < cues.length; i++)
                          Padding(
                            padding: EdgeInsets.only(bottom: i == cues.length - 1 ? 0 : 4),
                            child: Text(
                              '• ${cues[i]}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
                if (gesturePrefs.gestureShortcutsEnabled) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Swipe ◀▶ sets · Double-tap card to complete',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                ],
              ],
            ),
          ),
        );

    final wrappedCard = gesturePrefs.gestureShortcutsEnabled
        ? GestureDetector(
            behavior: HitTestBehavior.translucent,
            onHorizontalDragEnd: (details) {
              final vel = details.primaryVelocity;
              if (vel == null || vel.abs() < 350.0) return;
              if (vel < -350.0 && idx < sets.length - 1) {
                if (gesturePrefs.hapticsEnabled) {
                  try {
                    HapticFeedback.lightImpact();
                  } catch (_) {}
                }
                onChangeFocus(idx + 1);
              } else if (vel > 350.0 && idx > 0) {
                if (gesturePrefs.hapticsEnabled) {
                  try {
                    HapticFeedback.lightImpact();
                  } catch (_) {}
                }
                onChangeFocus(idx - 1);
              }
            },
            onDoubleTap: () {
              if (gesturePrefs.hapticsEnabled) {
                try {
                  HapticFeedback.mediumImpact();
                } catch (_) {}
              }
              onToggleComplete(activeSet);
            },
            child: activeCard,
          )
        : activeCard;

    return ListView(
      children: [
        if (isCond)
          _buildCondClockBanner(context, ref, blk)
        else
          _buildRestClockBanner(context, ref, activeSet, ex, idx),
        const SizedBox(height: 12),
        wrappedCard,
      ],
    );
  }

  Widget _buildRirPillStrip(
    BuildContext context,
    WidgetRef ref,
    LoggedSet activeSet,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final rirPrefs = ref.watch(
      appPreferencesProvider.select(
        (p) => (defaultRir: p.defaultRir, hapticsEnabled: p.hapticsEnabled),
      ),
    );
    final currentRir = activeSet.rir;
    final badgeText = currentRir != null
        ? 'RIR ${currentRir >= 4.0 ? '4+' : WorkoutLogic.formatNum(currentRir)}'
        : 'Target ${WorkoutLogic.formatNum(rirPrefs.defaultRir)}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Text(
              'RIR (REPS IN RESERVE)',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 0.9,
                  ),
            ),
            const Spacer(),
            Text(
              badgeText,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: currentRir != null
                        ? scheme.primary
                        : scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            for (final (label, val) in const [
              ('0', 0.0),
              ('1', 1.0),
              ('2', 2.0),
              ('3', 3.0),
              ('4+', 4.0),
            ]) ...[
              if (val > 0.0) const SizedBox(width: 8),
              Expanded(
                child: Builder(
                  builder: (ctx) {
                    final isSelected = val == 4.0
                        ? (currentRir != null && currentRir >= 4.0)
                        : (currentRir != null && (currentRir - val).abs() < 0.5);
                    final isFailure = val == 0.0;
                    final bgColor = isSelected
                        ? (isFailure ? scheme.errorContainer : scheme.primaryContainer)
                        : scheme.surfaceContainerHighest;
                    final fgColor = isSelected
                        ? (isFailure ? scheme.onErrorContainer : scheme.onPrimaryContainer)
                        : scheme.onSurface;
                    final borderColor = isSelected
                        ? (isFailure ? scheme.error : scheme.primary)
                        : scheme.outlineVariant;
                    return Material(
                      color: bgColor,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                        side: BorderSide(
                          color: borderColor,
                          width: isSelected ? 1.5 : 1.0,
                        ),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () {
                          if (rirPrefs.hapticsEnabled) {
                            try {
                              HapticFeedback.selectionClick();
                            } catch (_) {}
                          }
                          onSetRir(activeSet, isSelected ? null : val);
                        },
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(minHeight: 48),
                          child: Center(
                            child: Text(
                              label,
                              style: Theme.of(ctx).textTheme.titleSmall?.copyWith(
                                    color: fgColor,
                                    fontWeight: FontWeight.bold,
                                  ),
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  Widget _buildCondClockBanner(
    BuildContext context,
    WidgetRef ref,
    WorkoutBlock blk,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final wodState = ref.watch(wodTimerProvider);
    final wodNotifier = ref.read(wodTimerProvider.notifier);
    final voiceEnabled = ref.watch(
      appPreferencesProvider.select((p) => p.timerVoiceEnabled),
    );
    final prefsNotifier = ref.read(appPreferencesProvider.notifier);

    final blkSets = sets.where((s) => s.blockId == blk.id).toList();
    final primarySets =
        blkSets.where((s) => s.setType != 'warmup' && s.parentSetId == null).toList();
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
    final workSec = firstTimed?.durationSec;
    final restSec = firstTimed?.restSec ?? blk.restBetweenRoundsSec ?? 0;

    final isActive = wodState.activeBlockId == blk.id;
    final isPrep = isActive && wodState.prepRemainingSec > 0;
    final elapsed = isActive ? wodState.elapsedSec : (blk.durationSec ?? 0);
    final running = isActive && wodState.running;

    final cueContext = WodCueContext(
      blockTitle: blk.title?.trim().isNotEmpty == true
          ? blk.title!
          : WorkoutLogic.blockLabel(blk.blockType),
      blockType: blk.blockType,
      roundsTarget: blk.roundsTarget,
      timeCapSec: blk.timeCapSec,
      movements: movements,
      roundLabels: roundLabels,
      intervalWorkSec: workSec,
      intervalRestSec: restSec,
    );

    final wst = WorkoutLogic.computeConditioningState(
      mode: blk.blockType,
      elapsedSec: elapsed,
      roundsTarget: blk.roundsTarget,
      timeCapSec: blk.timeCapSec,
      movements: movements,
      roundLabels: roundLabels,
      intervalWorkSec: workSec,
      intervalRestSec: restSec,
    );

    final clockColor = isPrep
        ? const Color(0xFFD29922)
        : (wst.completed ? const Color(0xFF3FB950) : scheme.primary);

    return Card(
      color: scheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: clockColor.withValues(alpha: 0.6), width: 1.5),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    isPrep
                        ? 'GET READY'
                        : (wst.totalRounds != null
                            ? '${WorkoutLogic.blockLabel(blk.blockType).toUpperCase()} · Round ${wst.currentRound}/${wst.totalRounds}'
                            : WorkoutLogic.blockLabel(blk.blockType).toUpperCase()),
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                          color: clockColor,
                        ),
                  ),
                ),
                Text(
                  'Total ${wst.totalClock}',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(width: 4),
                IconButton(
                  visualDensity: VisualDensity.compact,
                  tooltip: voiceEnabled ? 'Mute Voiceover' : 'Unmute Voiceover',
                  icon: Icon(
                    voiceEnabled ? Icons.volume_up_outlined : Icons.volume_off_outlined,
                    color: voiceEnabled ? scheme.primary : scheme.onSurfaceVariant,
                  ),
                  onPressed: () => prefsNotifier.setTimerVoiceEnabled(!voiceEnabled),
                ),
              ],
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Text(
                  isPrep ? '${wodState.prepRemainingSec}' : wst.displayClock,
                  style: TextStyle(
                    fontSize: 64,
                    fontWeight: FontWeight.w800,
                    height: 1.0,
                    color: clockColor,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 20),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'NOW: ${wst.currentMovement}',
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'NEXT: ${wst.nextMovement}',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    onPressed: () => wodNotifier.toggleStartPause(
                      blk.id,
                      sessionId: blk.sessionId,
                      prepSec: prepSec,
                      cueContext: cueContext,
                    ),
                    child: Text(
                      running ? '⏸ Pause' : (elapsed > 0 ? '▶ Resume' : '▶ Start WOD'),
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton(
                  onPressed: wodNotifier.reset,
                  child: const Text('Reset'),
                ),
                if (elapsed > 0 && !running) ...[
                  const SizedBox(width: 10),
                  OutlinedButton.icon(
                    onPressed: () => onSaveWodScore(
                      blk.id,
                      elapsed,
                      blk.blockType == 'amrap' ? wodState.amrapRounds : wst.currentRound,
                      blk.blockType == 'amrap' ? wodState.extraReps : null,
                    ),
                    icon: const Icon(Icons.save_outlined, size: 16),
                    label: const Text('Save'),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRestClockBanner(
    BuildContext context,
    WidgetRef ref,
    LoggedSet activeSet,
    ExerciseDef ex,
    int idx,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final restState = ref.watch(restTimerProvider);
    final restNotifier = ref.read(restTimerProvider.notifier);
    final voiceEnabled = ref.watch(
      appPreferencesProvider.select((p) => p.timerVoiceEnabled),
    );
    final prefsNotifier = ref.read(appPreferencesProvider.notifier);
    final restSec = activeSet.restSec ?? defaultRestSec;

    final nextSet = idx + 1 < sets.length ? sets[idx + 1] : null;
    final nextLabel = nextSet != null
        ? resolveExerciseDisplay(nextSet.exerciseId, exercises).name
        : ex.name;

    final clockText = restState.isVisible
        ? WorkoutLogic.formatClock(restState.remainingSec)
        : WorkoutLogic.formatClock(restSec);

    return Card(
      color: scheme.surfaceContainerHigh,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: (restState.isVisible ? scheme.primary : scheme.outlineVariant),
          width: restState.isVisible ? 1.5 : 1.0,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        child: Row(
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      restState.isVisible
                          ? (restState.isWorkTimer
                              ? (restState.isRunning ? 'WORK TIMER' : 'WORK PAUSED')
                              : (restState.isRunning ? 'REST TIMER' : 'REST PAUSED'))
                          : 'REST READY',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: restState.isVisible ? scheme.primary : scheme.onSurfaceVariant,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1.0,
                          ),
                    ),
                    if (restState.isVisible &&
                        !restState.isWorkTimer &&
                        restState.adaptiveDeltaSec > 0) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: scheme.tertiaryContainer,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          '+${restState.adaptiveDeltaSec}s RIR',
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                color: scheme.onTertiaryContainer,
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                      ),
                    ],
                  ],
                ),
                Text(
                  clockText,
                  style: TextStyle(
                    fontSize: 52,
                    fontWeight: FontWeight.w800,
                    height: 1.05,
                    color: restState.isVisible ? scheme.primary : scheme.onSurface,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                alignment: WrapAlignment.end,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (restState.isVisible) ...[
                    OutlinedButton(
                      onPressed: () => restNotifier.adjust(-15),
                      child: const Text('-15s'),
                    ),
                    FilledButton.tonal(
                      onPressed: restNotifier.togglePause,
                      child: Text(restState.isRunning ? 'Pause' : 'Resume'),
                    ),
                    OutlinedButton(
                      onPressed: () => restNotifier.adjust(15),
                      child: const Text('+15s'),
                    ),
                    TextButton(
                      onPressed: restNotifier.skip,
                      child: const Text('Skip'),
                    ),
                  ] else
                    FilledButton.tonalIcon(
                      onPressed: () => restNotifier.start(
                        restSec,
                        nextLabel: nextLabel,
                        sessionId: sessionId,
                      ),
                      icon: const Icon(Icons.timer_outlined, size: 18),
                      label: Text('Start ${restSec}s Rest'),
                    ),
                  IconButton(
                    tooltip: voiceEnabled ? 'Mute Voiceover' : 'Unmute Voiceover',
                    icon: Icon(
                      voiceEnabled ? Icons.volume_up_outlined : Icons.volume_off_outlined,
                      color: voiceEnabled ? scheme.primary : scheme.onSurfaceVariant,
                    ),
                    onPressed: () => prefsNotifier.setTimerVoiceEnabled(!voiceEnabled),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRightPane(
    BuildContext context,
    WidgetRef ref,
    String focusedSetId,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final completedSetsCount = sets.where((s) => s.isComplete == 1).length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 1. Workout Exercise Queue (scrollable)
        Expanded(
          flex: 65,
          child: Card(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: scheme.outlineVariant),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          'WORKOUT QUEUE',
                          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                                letterSpacing: 1.0,
                                color: scheme.onSurfaceVariant,
                              ),
                        ),
                      ),
                      Text(
                        '$completedSetsCount / ${sets.length} sets',
                        style: Theme.of(context).textTheme.labelMedium?.copyWith(
                              color: scheme.primary,
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(10),
                    children: [
                      for (final blk in blocks) ...[
                        _buildQueueBlock(context, blk, focusedSetId),
                        const SizedBox(height: 8),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // 2. Live Weekly Muscle-Volume & Fatigue Budget Summary
        Expanded(
          flex: 35,
          child: _WeeklyVolumeSummaryCard(
            sessionId: sessionId,
            onTapHeader: onOpenFatigueSheet,
          ),
        ),
      ],
    );
  }

  Widget _buildQueueBlock(
    BuildContext context,
    WorkoutBlock blk,
    String focusedSetId,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final blkSets = sets.where((s) => s.blockId == blk.id).toList();
    if (blkSets.isEmpty) return const SizedBox.shrink();
    final isGroup = WorkoutLogic.isGroupedBlockType(blk.blockType);
    final header = isGroup
        ? '${WorkoutLogic.blockLabel(blk.blockType).toUpperCase()}${blk.title?.trim().isNotEmpty == true ? ' · ${blk.title}' : ''}'
        : resolveExerciseDisplay(blkSets.first.exerciseId, exercises).name;

    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: isGroup
            ? scheme.primary.withValues(alpha: 0.06)
            : scheme.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: isGroup
              ? scheme.primary.withValues(alpha: 0.35)
              : scheme.outlineVariant.withValues(alpha: 0.7),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 4, bottom: 6),
            child: Text(
              header,
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                    color: isGroup ? scheme.primary : scheme.onSurface,
                  ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          for (var i = 0; i < blkSets.length; i++) ...[
            _buildQueueSetRow(context, blkSets[i], i + 1, isGroup, focusedSetId),
          ],
        ],
      ),
    );
  }

  Widget _buildQueueSetRow(
    BuildContext context,
    LoggedSet st,
    int localIndex,
    bool showExerciseName,
    String focusedSetId,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final globalIdx = sets.indexWhere((x) => x.id == st.id);
    final isFocused = st.id == focusedSetId;
    final isDone = st.isComplete == 1;
    final ex = resolveExerciseDisplay(st.exerciseId, exercises);
    final badge = WorkoutLogic.setTypeBadge(st.setType, st.dropIndex, localIndex);
    final wtDisp = WorkoutLogic.kgToDisplay(st.weightKg, unit);
    final wtStr = WorkoutLogic.formatNum(wtDisp);
    final summary = st.durationSec != null && st.reps == null
        ? '${st.durationSec}s'
        : '${wtStr.isEmpty ? '0' : wtStr} $unit × ${st.reps ?? 0}';

    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () {
        if (globalIdx >= 0) onChangeFocus(globalIdx);
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 4),
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: isFocused
              ? scheme.primary.withValues(alpha: 0.16)
              : (isDone ? scheme.surfaceContainerHighest.withValues(alpha: 0.4) : null),
          borderRadius: BorderRadius.circular(8),
          border: isFocused
              ? Border.all(color: scheme.primary, width: 1.2)
              : null,
        ),
        child: Row(
          children: [
            SizedBox(
              width: 30,
              child: Text(
                badge,
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: isFocused ? scheme.primary : scheme.onSurfaceVariant,
                    ),
              ),
            ),
            Expanded(
              child: Text(
                showExerciseName ? '${ex.name} · $summary' : summary,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: isFocused ? FontWeight.bold : FontWeight.w500,
                      decoration: isDone ? TextDecoration.lineThrough : null,
                      color: isDone ? scheme.onSurfaceVariant : scheme.onSurface,
                    ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => onToggleComplete(st),
              child: Padding(
                padding: const EdgeInsets.all(2),
                child: AnimatedCompleteIcon(
                  isComplete: isDone,
                  size: 20,
                  incompleteIcon: Icons.radio_button_unchecked,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GiantWallboardStepper extends StatelessWidget {
  const _GiantWallboardStepper({
    required this.label,
    required this.value,
    required this.onDec,
    required this.onInc,
    required this.onTapValue,
  });

  final String label;
  final String value;
  final VoidCallback onDec;
  final VoidCallback onInc;
  final VoidCallback onTapValue;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
                fontWeight: FontWeight.bold,
                letterSpacing: 0.8,
              ),
        ),
        const SizedBox(height: 6),
        Container(
          height: 62,
          decoration: BoxDecoration(
            color: scheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(14),
          ),
          child: Row(
            children: [
              SizedBox(
                width: 56,
                height: 62,
                child: IconButton(
                  iconSize: 28,
                  icon: const Icon(Icons.remove),
                  onPressed: onDec,
                ),
              ),
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: onTapValue,
                  child: Center(
                    child: Text(
                      value,
                      style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                            fontWeight: FontWeight.w800,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                    ),
                  ),
                ),
              ),
              SizedBox(
                width: 56,
                height: 62,
                child: IconButton(
                  iconSize: 28,
                  icon: const Icon(Icons.add),
                  onPressed: onInc,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _WeeklyVolumeSummaryCard extends ConsumerWidget {
  const _WeeklyVolumeSummaryCard({
    required this.sessionId,
    required this.onTapHeader,
  });

  final String sessionId;
  final VoidCallback onTapHeader;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final snapshot = ref.watch(liveFatigueBudgetProvider(sessionId));
    final zoneColor = fatigueZoneColor(snapshot.currentZone, scheme);
    final usedStr = snapshot.completedFatigue % 1 == 0
        ? snapshot.completedFatigue.toInt().toString()
        : snapshot.completedFatigue.toStringAsFixed(1);
    final budgetStr = snapshot.effectiveBudget % 1 == 0
        ? snapshot.effectiveBudget.toInt().toString()
        : snapshot.effectiveBudget.toStringAsFixed(1);

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: onTapHeader,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(14)),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 12, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(Icons.speed, size: 15, color: zoneColor),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'FATIGUE $usedStr / $budgetStr',
                          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                                letterSpacing: 0.7,
                                color: zoneColor,
                              ),
                        ),
                      ),
                      Text(
                        fatigueZoneLabel(snapshot.currentZone),
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: zoneColor,
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.open_in_new,
                        size: 14,
                        color: scheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: snapshot.usedRatio.clamp(0.0, 1.0),
                      minHeight: 5,
                      color: zoneColor,
                      backgroundColor: scheme.surfaceContainerHighest,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: snapshot.muscles.isEmpty
                ? Center(
                    child: Text(
                      'Complete sets to see weekly volume.',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    itemCount: snapshot.muscles.length,
                    itemBuilder: (ctx, i) {
                      final m = snapshot.muscles[i];
                      final ratio = m.mrv > 0 ? (m.currentTotal / m.mrv).clamp(0.0, 1.0) : 0.0;
                      final barColor = mrvZoneColor(m.currentZone, scheme);
                      final label = m.muscle
                          .split('_')
                          .map((p) => p.isEmpty ? p : '${p[0].toUpperCase()}${p.substring(1)}')
                          .join(' ');
                      final curStr = m.currentTotal % 1 == 0
                          ? m.currentTotal.toInt().toString()
                          : m.currentTotal.toStringAsFixed(1);
                      final remStr = m.sessionRemainingSets % 1 == 0
                          ? m.sessionRemainingSets.toInt().toString()
                          : m.sessionRemainingSets.toStringAsFixed(1);
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    label,
                                    style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                                          fontWeight: FontWeight.w600,
                                        ),
                                  ),
                                ),
                                Text(
                                  '$curStr / ${m.mrv}${m.sessionRemainingSets > 0 ? ' (+$remStr)' : ''}',
                                  style: Theme.of(ctx).textTheme.labelSmall?.copyWith(
                                        color: barColor,
                                        fontWeight: FontWeight.bold,
                                      ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: ratio,
                                minHeight: 6,
                                color: barColor,
                                backgroundColor: scheme.surfaceContainerHighest,
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
