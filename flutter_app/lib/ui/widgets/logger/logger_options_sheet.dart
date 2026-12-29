import 'dart:math' as math;

import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/assets/exercise_def.dart';
import '../../../data/db/app_database.dart';
import '../../../engine/workout_logic.dart';
import '../../../providers/settings_provider.dart';
import '../../theme/app_theme.dart';

enum LoggerViewMode { focus, list, card, timer, distance }

/// Redesigned 3-tab Logger Options bottom sheet (`#225`, `#261`, `#222`):
/// - Tab 1: View & HUD
/// - Tab 2: Exercise
/// - Tab 3: Workout
Future<void> showLoggerOptionsSheet(
  BuildContext context, {
  required String title,
  required bool isWideScreen,
  required bool useWallboard,
  required LoggerViewMode currentMode,
  required bool isCompleted,
  required bool hasSets,
  required bool editOrder,
  required LoggedSet? focusedSet,
  required ExerciseDef? focusedEx,
  required String unit,
  required double best1RmKg,
  required String readinessLabel,
  required String fatigueLabel,
  required VoidCallback onSelectWallboard,
  required ValueChanged<LoggerViewMode> onSelectMode,
  required ValueChanged<double> onApply1RmPercentWeight,
  required VoidCallback onOpenPlateCalculator,
  required VoidCallback onOpenHistoryInfo,
  required VoidCallback onSwapExercise,
  required VoidCallback onFlagJointTwinge,
  required VoidCallback onCopyLastSession,
  required VoidCallback onAddWarmupSets,
  VoidCallback? onDeleteFocusedSet,
  required VoidCallback onAddExercise,
  required VoidCallback onToggleEditBlocks,
  required VoidCallback onRenameWorkout,
  required VoidCallback onEditSessionMeta,
  required VoidCallback onOpenReadiness,
  required VoidCallback onOpenFatigue,
  required VoidCallback onSaveAsTemplate,
  required VoidCallback onViewReplay,
  required VoidCallback onReopenWorkout,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => LoggerOptionsSheet(
      title: title,
      isWideScreen: isWideScreen,
      useWallboard: useWallboard,
      currentMode: currentMode,
      isCompleted: isCompleted,
      hasSets: hasSets,
      editOrder: editOrder,
      focusedSet: focusedSet,
      focusedEx: focusedEx,
      unit: unit,
      best1RmKg: best1RmKg,
      readinessLabel: readinessLabel,
      fatigueLabel: fatigueLabel,
      onSelectWallboard: onSelectWallboard,
      onSelectMode: onSelectMode,
      onApply1RmPercentWeight: onApply1RmPercentWeight,
      onOpenPlateCalculator: onOpenPlateCalculator,
      onOpenHistoryInfo: onOpenHistoryInfo,
      onSwapExercise: onSwapExercise,
      onFlagJointTwinge: onFlagJointTwinge,
      onCopyLastSession: onCopyLastSession,
      onAddWarmupSets: onAddWarmupSets,
      onDeleteFocusedSet: onDeleteFocusedSet,
      onAddExercise: onAddExercise,
      onToggleEditBlocks: onToggleEditBlocks,
      onRenameWorkout: onRenameWorkout,
      onEditSessionMeta: onEditSessionMeta,
      onOpenReadiness: onOpenReadiness,
      onOpenFatigue: onOpenFatigue,
      onSaveAsTemplate: onSaveAsTemplate,
      onViewReplay: onViewReplay,
      onReopenWorkout: onReopenWorkout,
    ),
  );
}

class LoggerOptionsSheet extends StatelessWidget {
  const LoggerOptionsSheet({
    super.key,
    required this.title,
    required this.isWideScreen,
    required this.useWallboard,
    required this.currentMode,
    required this.isCompleted,
    required this.hasSets,
    required this.editOrder,
    required this.focusedSet,
    required this.focusedEx,
    required this.unit,
    required this.best1RmKg,
    required this.readinessLabel,
    required this.fatigueLabel,
    required this.onSelectWallboard,
    required this.onSelectMode,
    required this.onApply1RmPercentWeight,
    required this.onOpenPlateCalculator,
    required this.onOpenHistoryInfo,
    required this.onSwapExercise,
    required this.onFlagJointTwinge,
    required this.onCopyLastSession,
    required this.onAddWarmupSets,
    this.onDeleteFocusedSet,
    required this.onAddExercise,
    required this.onToggleEditBlocks,
    required this.onRenameWorkout,
    required this.onEditSessionMeta,
    required this.onOpenReadiness,
    required this.onOpenFatigue,
    required this.onSaveAsTemplate,
    required this.onViewReplay,
    required this.onReopenWorkout,
  });

  final String title;
  final bool isWideScreen;
  final bool useWallboard;
  final LoggerViewMode currentMode;
  final bool isCompleted;
  final bool hasSets;
  final bool editOrder;
  final LoggedSet? focusedSet;
  final ExerciseDef? focusedEx;
  final String unit;
  final double best1RmKg;
  final String readinessLabel;
  final String fatigueLabel;
  final VoidCallback onSelectWallboard;
  final ValueChanged<LoggerViewMode> onSelectMode;
  final ValueChanged<double> onApply1RmPercentWeight;
  final VoidCallback onOpenPlateCalculator;
  final VoidCallback onOpenHistoryInfo;
  final VoidCallback onSwapExercise;
  final VoidCallback onFlagJointTwinge;
  final VoidCallback onCopyLastSession;
  final VoidCallback onAddWarmupSets;
  final VoidCallback? onDeleteFocusedSet;
  final VoidCallback onAddExercise;
  final VoidCallback onToggleEditBlocks;
  final VoidCallback onRenameWorkout;
  final VoidCallback onEditSessionMeta;
  final VoidCallback onOpenReadiness;
  final VoidCallback onOpenFatigue;
  final VoidCallback onSaveAsTemplate;
  final VoidCallback onViewReplay;
  final VoidCallback onReopenWorkout;

  @override
  Widget build(BuildContext context) {
    final screenH = MediaQuery.sizeOf(context).height;
    return SizedBox(
      height: (screenH * 0.72).clamp(380.0, 620.0),
      child: DefaultTabController(
        length: 3,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 8, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
            const TabBar(
              tabs: [
                Tab(text: 'View & HUD'),
                Tab(text: 'Exercise'),
                Tab(text: 'Workout'),
              ],
            ),
            Expanded(
              child: TabBarView(
                children: [
                  _buildViewHudTab(context),
                  _buildExerciseTab(context),
                  _buildWorkoutTab(context),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildViewHudTab(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'View Layout',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (isWideScreen)
                ChoiceChip(
                  avatar: const Icon(Icons.view_sidebar_outlined, size: 16),
                  label: const Text('Wallboard'),
                  selected: useWallboard,
                  onSelected: (_) {
                    Navigator.of(context).pop();
                    onSelectWallboard();
                  },
                ),
              for (final entry in const [
                (LoggerViewMode.focus, 'Focus', Icons.center_focus_strong_outlined),
                (LoggerViewMode.list, 'List', Icons.view_list_outlined),
                (LoggerViewMode.card, 'Card', Icons.view_agenda_outlined),
                (LoggerViewMode.timer, 'Timer', Icons.timer_outlined),
                (LoggerViewMode.distance, 'Distance (10ft)', Icons.tv_outlined),
              ])
                ChoiceChip(
                  avatar: Icon(entry.$3, size: 16),
                  label: Text(entry.$2),
                  selected: !useWallboard && currentMode == entry.$1,
                  onSelected: (_) {
                    Navigator.of(context).pop();
                    onSelectMode(entry.$1);
                  },
                ),
            ],
          ),
          const SizedBox(height: 20),
          Text(
            'Gym HUD',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: scheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 8),
          Consumer(
            builder: (hudCtx, modalRef, _) {
              final hud = modalRef.watch(
                appPreferencesProvider.select((p) => (
                      keepScreenOn: p.keepScreenOn,
                      isOled: p.colorTheme == AppColorTheme.blackout,
                      hapticsEnabled: p.hapticsEnabled,
                      volumeKeyCompleteEnabled: p.volumeKeyCompleteEnabled,
                      showWallboardRirStrip: p.showWallboardRirStrip,
                      gestureShortcutsEnabled: p.gestureShortcutsEnabled,
                    )),
              );
              final notifier = modalRef.read(appPreferencesProvider.notifier);
              return Column(
                children: [
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(Icons.visibility_outlined),
                    title: const Text('Keep Awake'),
                    value: hud.keepScreenOn,
                    onChanged: notifier.setKeepScreenOn,
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(Icons.contrast),
                    title: const Text('OLED Black'),
                    value: hud.isOled,
                    onChanged: (enabled) async {
                      if (enabled) {
                        await notifier.setColorTheme(AppColorTheme.blackout);
                        await notifier.setThemeMode(AppThemeMode.dark);
                      } else {
                        await notifier.setColorTheme(AppColorTheme.slateBlue);
                      }
                    },
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(Icons.vibration),
                    title: const Text('Haptics'),
                    value: hud.hapticsEnabled,
                    onChanged: notifier.setHapticsEnabled,
                  ),
                  if (defaultTargetPlatform == TargetPlatform.android)
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      secondary: const Icon(Icons.volume_down_outlined),
                      title: const Text('Vol-Down Complete'),
                      value: hud.volumeKeyCompleteEnabled,
                      onChanged: notifier.setVolumeKeyCompleteEnabled,
                    ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(Icons.speed_outlined),
                    title: const Text('Show RIR Strip (Wallboard)'),
                    value: hud.showWallboardRirStrip,
                    onChanged: notifier.setShowWallboardRirStrip,
                  ),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    secondary: const Icon(Icons.swipe_outlined),
                    title: const Text('Gesture Shortcuts'),
                    subtitle: const Text('Swipe ◀▶ sets, double-tap to complete'),
                    value: hud.gestureShortcutsEnabled,
                    onChanged: notifier.setGestureShortcutsEnabled,
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildExerciseTab(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (focusedSet == null || focusedEx == null) {
      return Center(
        child: Text(
          'Select an exercise set to access exercise tools.',
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
        ),
      );
    }

    final ref1RmDisp = WorkoutLogic.kgToDisplay(best1RmKg, unit);
    final inc = unit == 'kg' ? 2.5 : 5.0;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (ref1RmDisp > 0) ...[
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
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 6),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (final pct in const [65, 70, 75, 80, 85, 90])
                          Padding(
                            padding: const EdgeInsets.only(right: 6),
                            child: OutlinedButton(
                              style: OutlinedButton.styleFrom(
                                visualDensity: VisualDensity.compact,
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                              ),
                              onPressed: () {
                                final w = math.max(
                                  inc,
                                  ((ref1RmDisp * (pct / 100.0)) / inc).round() * inc,
                                );
                                Navigator.of(context).pop();
                                onApply1RmPercentWeight(w);
                              },
                              child: Text(
                                '$pct% · ${WorkoutLogic.formatNum(math.max(inc, ((ref1RmDisp * (pct / 100.0)) / inc).round() * inc))}',
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 8,
            crossAxisSpacing: 8,
            childAspectRatio: 2.8,
            children: [
              _ActionGridButton(
                icon: Icons.calculate_outlined,
                label: 'Plate Calculator',
                onTap: () {
                  Navigator.of(context).pop();
                  onOpenPlateCalculator();
                },
              ),
              _ActionGridButton(
                icon: Icons.info_outline,
                label: 'History & Info',
                onTap: () {
                  Navigator.of(context).pop();
                  onOpenHistoryInfo();
                },
              ),
              _ActionGridButton(
                icon: Icons.swap_horiz,
                label: 'Swap Exercise',
                onTap: () {
                  Navigator.of(context).pop();
                  onSwapExercise();
                },
              ),
              _ActionGridButton(
                icon: Icons.healing_outlined,
                label: 'Flag Joint Twinge',
                accentColor: const Color(0xFFD29922),
                onTap: () {
                  Navigator.of(context).pop();
                  onFlagJointTwinge();
                },
              ),
              _ActionGridButton(
                icon: Icons.history,
                label: 'Copy Last Session',
                onTap: () {
                  Navigator.of(context).pop();
                  onCopyLastSession();
                },
              ),
              _ActionGridButton(
                icon: Icons.whatshot_outlined,
                label: '+ Warm-up Sets',
                onTap: () {
                  Navigator.of(context).pop();
                  onAddWarmupSets();
                },
              ),
            ],
          ),
          if (onDeleteFocusedSet != null) ...[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: scheme.error,
                side: BorderSide(color: scheme.error.withValues(alpha: 0.5)),
              ),
              icon: const Icon(Icons.delete_outline, size: 18),
              label: const Text('Remove Current Set'),
              onPressed: () {
                Navigator.of(context).pop();
                onDeleteFocusedSet!();
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildWorkoutTab(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        OutlinedButton.icon(
          icon: const Icon(Icons.add, size: 18),
          label: const Text('Add Exercise'),
          onPressed: () {
            Navigator.of(context).pop();
            onAddExercise();
          },
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          icon: Icon(editOrder ? Icons.check : Icons.edit_outlined, size: 18),
          label: Text(editOrder ? 'Done Editing Blocks' : 'Edit / Group Blocks'),
          onPressed: () {
            Navigator.of(context).pop();
            onToggleEditBlocks();
          },
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          icon: const Icon(Icons.drive_file_rename_outline, size: 18),
          label: const Text('Rename Workout'),
          onPressed: () {
            Navigator.of(context).pop();
            onRenameWorkout();
          },
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          icon: const Icon(Icons.note_alt_outlined, size: 18),
          label: const Text('Location & Workout Notes'),
          onPressed: () {
            Navigator.of(context).pop();
            onEditSessionMeta();
          },
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          icon: const Icon(Icons.bolt_outlined, size: 18),
          label: Text(readinessLabel),
          onPressed: () {
            Navigator.of(context).pop();
            onOpenReadiness();
          },
        ),
        const SizedBox(height: 8),
        OutlinedButton.icon(
          icon: const Icon(Icons.speed, size: 18),
          label: Text(fatigueLabel),
          onPressed: () {
            Navigator.of(context).pop();
            onOpenFatigue();
          },
        ),
        if (hasSets) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.bookmark_add_outlined, size: 18),
            label: const Text('Save as Template'),
            onPressed: () {
              Navigator.of(context).pop();
              onSaveAsTemplate();
            },
          ),
        ],
        if (isCompleted) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.emoji_events_outlined, size: 18),
            label: const Text('View Workout Replay'),
            onPressed: () {
              Navigator.of(context).pop();
              onViewReplay();
            },
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            icon: const Icon(Icons.replay, size: 18),
            label: const Text('Reopen Workout'),
            onPressed: () {
              Navigator.of(context).pop();
              onReopenWorkout();
            },
          ),
        ],
      ],
    );
  }
}

class _ActionGridButton extends StatelessWidget {
  const _ActionGridButton({
    required this.icon,
    required this.label,
    required this.onTap,
    this.accentColor,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? accentColor;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      style: OutlinedButton.styleFrom(
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        foregroundColor: accentColor,
        side: accentColor != null
            ? BorderSide(color: accentColor!.withValues(alpha: 0.6))
            : null,
      ),
      icon: Icon(icon, size: 18),
      label: Text(
        label,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
      ),
      onPressed: onTap,
    );
  }
}
