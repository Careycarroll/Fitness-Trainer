import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../data/db/app_database.dart';
import '../../engine/planner_engine.dart';
import '../../providers/app_providers.dart';
import '../../providers/engine_providers.dart';
import '../../providers/logger_controller.dart';
import '../../providers/session_providers.dart';
import '../../providers/settings_provider.dart';
import '../widgets/calendar/month_calendar_card.dart';
import '../widgets/calendar/session_summary_card.dart';
import '../widgets/logger/post_workout_replay_dialog.dart';
import '../widgets/logger/readiness_checkin_dialog.dart';

class LogHomeScreen extends ConsumerWidget {
  const LogHomeScreen({super.key});

  static const _uuid = Uuid();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final displayedMonth = ref.watch(displayedMonthProvider);
    final selectedDate = ref.watch(selectedDateProvider);
    final selectedIso = formatIsoDate(selectedDate);
    final monthSessionsAsync = ref.watch(monthSessionsProvider);
    final inProgressAsync = ref.watch(inProgressSessionProvider);

    final monthSessions = monthSessionsAsync.valueOrNull ?? const <WorkoutSession>[];
    final daySessions = monthSessions.where((s) => s.date == selectedIso).toList();
    final activeSession = inProgressAsync.valueOrNull;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Workout Log'),
        actions: [
          PopupMenuButton<String>(
            tooltip: 'Schedule options',
            onSelected: (val) {
              switch (val) {
                case 'clear_upcoming':
                  _confirmClearUpcomingPlanned(context, ref);
                case 'clear_all':
                  _confirmClearAllPlanned(context, ref);
              }
            },
            itemBuilder: (_) => const [
              PopupMenuItem(
                value: 'clear_upcoming',
                child: Text('Clear Upcoming Planned'),
              ),
              PopupMenuItem(
                value: 'clear_all',
                child: Text('Clear All Planned'),
              ),
            ],
          ),
        ],
      ),
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= 840;
          final resumeBanner = activeSession != null
              ? Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Card(
                    color: Theme.of(context).colorScheme.primary.withValues(alpha: 0.16),
                    child: ListTile(
                      leading: Icon(
                        Icons.play_circle_fill,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                      title: Text(
                        'Resume: ${activeSession.title}',
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      subtitle: Text(activeSession.date),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => context.push('/session/${activeSession.id}'),
                    ),
                  ),
                )
              : null;

          final calendar = MonthCalendarCard(
            displayedMonth: displayedMonth,
            selectedDate: selectedDate,
            sessions: monthSessions,
            onSelectDate: (dt) => ref.read(selectedDateProvider.notifier).state = dt,
            onChangeMonth: (delta) {
              ref.read(displayedMonthProvider.notifier).state =
                  DateTime(displayedMonth.year, displayedMonth.month + delta, 1);
            },
            onGoToday: () {
              final now = DateTime.now();
              ref.read(displayedMonthProvider.notifier).state = DateTime(now.year, now.month, 1);
              ref.read(selectedDateProvider.notifier).state =
                  DateTime(now.year, now.month, now.day);
            },
          );

          final dayWidgets = <Widget>[
            Row(
              children: [
                Expanded(
                  child: Text(
                    DateFormat('EEE, MMM d').format(selectedDate),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ),
                TextButton.icon(
                  icon: const Icon(Icons.add),
                  label: const Text('New'),
                  onPressed: () => _startEmptyWorkout(context, ref, selectedIso),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (daySessions.isEmpty)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      Text(
                        'No workouts scheduled',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        icon: const Icon(Icons.add),
                        label: const Text('+ Start Empty Workout'),
                        onPressed: () => _startEmptyWorkout(context, ref, selectedIso),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        icon: const Icon(Icons.bolt),
                        label: const Text('Quick Daily WOD'),
                        onPressed: () => _startDailyWod(context, ref, selectedIso),
                      ),
                    ],
                  ),
                ),
              )
            else
              for (final s in daySessions)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: SessionSummaryCard(
                    session: s,
                    onPrimaryAction: () => _openSession(context, ref, s),
                    onRename: () => _renameSession(context, ref, s),
                    onViewReplay: s.status == 'completed'
                        ? () async {
                            final replay = await ref
                                .read(loggerControllerProvider(s.id))
                                .buildReplayForSession(s.id);
                            if (context.mounted) {
                              await showPostWorkoutReplay(
                                context,
                                data: replay,
                                onSaveAsTemplate: () => _saveAsTemplate(context, ref, s),
                              );
                            }
                          }
                        : null,
                    onReopen: s.status == 'completed'
                        ? () => _reopenSession(context, ref, s)
                        : null,
                    onReschedule: () => _rescheduleSession(context, ref, s),
                    onDuplicateToToday: () => _duplicateToToday(context, ref, s),
                    onSaveAsTemplate: () => _saveAsTemplate(context, ref, s),
                    onDelete: () => _confirmDeleteSession(context, ref, s),
                    onDeletePlan: (s.status == 'planned' && s.planId != null)
                        ? () => _confirmDeletePlan(context, ref, s)
                        : null,
                  ),
                ),
          ];

          if (isWide) {
            return Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 400,
                    child: ListView(
                      children: [
                        if (resumeBanner != null) resumeBanner,
                        calendar,
                      ],
                    ),
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: ListView(
                      children: dayWidgets,
                    ),
                  ),
                ],
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.all(14),
            children: [
              if (resumeBanner != null) resumeBanner,
              calendar,
              const SizedBox(height: 16),
              ...dayWidgets,
            ],
          );
        },
      ),
    );
  }

  Future<void> _openSession(
    BuildContext context,
    WidgetRef ref,
    WorkoutSession session,
  ) async {
    if (session.status == 'planned') {
      final prefs = ref.read(appPreferencesProvider);
      final existingCheckIn = ref.read(readinessProvider)[session.id];
      if (prefs.promptReadinessOnStart && existingCheckIn == null && context.mounted) {
        final result = await showReadinessCheckInDialog(
          context,
          sessionId: session.id,
          date: session.date,
        );
        if (result != null) {
          await ref.read(readinessProvider.notifier).saveCheckIn(result.checkIn);
          if (result.applyScaling) {
            await ref
                .read(loggerControllerProvider(session.id))
                .applyReadinessScaling(result.plan);
          }
        }
      }
      await ref.read(dataRepositoryProvider).upsertSession(
            session.toCompanion(false).copyWith(
                  status: const Value('in_progress'),
                  startedAt: Value(DateTime.now().toUtc().toIso8601String()),
                ),
          );
    }
    if (context.mounted) {
      context.push('/session/${session.id}');
    }
  }

  Future<void> _startEmptyWorkout(
    BuildContext context,
    WidgetRef ref,
    String isoDate,
  ) async {
    final id = 'sess_${_uuid.v4().substring(0, 8)}';
    await ref.read(dataRepositoryProvider).upsertSession(
          WorkoutSessionsCompanion.insert(
            id: id,
            date: isoDate,
            startedAt: Value(DateTime.now().toUtc().toIso8601String()),
            title: 'Custom Workout',
            source: const Value('custom'),
            status: const Value('in_progress'),
          ),
        );
    if (context.mounted) {
      context.push('/session/$id');
    }
  }

  Future<void> _startDailyWod(
    BuildContext context,
    WidgetRef ref,
    String isoDate,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final defs = await ref.read(engineDefsProvider.future);
      final prefs = ref.read(appPreferencesProvider);
      final activeProfile = defs.equipmentProfiles.firstWhere(
        (p) => p.isActive,
        orElse: () => defs.equipmentProfiles.first,
      );
      final (wodSession, _) = PlannerEngine.generateDailyWod(
        track: 'hiit',
        sessionMinutes: 30,
        benchmarkId: 'daily',
        equipmentProfileId: activeProfile.id,
        skillLevel: 2,
        seed: DateTime.now().millisecondsSinceEpoch ~/ 86400000,
        defs: defs,
        avoidJoints: prefs.avoidJoints.toSet(),
      );

      final repo = ref.read(dataRepositoryProvider);
      final sessId = 'sess_${_uuid.v4().substring(0, 8)}';
      await repo.upsertSession(
        WorkoutSessionsCompanion.insert(
          id: sessId,
          date: isoDate,
          startedAt: Value(DateTime.now().toUtc().toIso8601String()),
          title: wodSession.dayLabel,
          source: const Value('wod'),
          status: const Value('in_progress'),
        ),
      );

      final blocks = <WorkoutBlocksCompanion>[];
      final sets = <LoggedSetsCompanion>[];
      var setOrder = 0;
      for (var bIdx = 0; bIdx < wodSession.blocks.length; bIdx++) {
        final blk = wodSession.blocks[bIdx];
        final blkId = 'blk_${_uuid.v4().substring(0, 8)}';
        blocks.add(WorkoutBlocksCompanion.insert(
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
            sets.add(LoggedSetsCompanion.insert(
              id: 'set_${_uuid.v4().substring(0, 8)}',
              sessionId: sessId,
              blockId: blkId,
              exerciseId: item.exerciseId,
              orderIndex: setOrder++,
              reps: Value(item.reps),
              durationSec: Value(item.durationSec),
              restSec: Value(item.restSec),
              rir: Value(item.rir.toDouble()),
            ));
          }
        }
      }
      if (blocks.isNotEmpty) await repo.upsertBlocks(blocks);
      if (sets.isNotEmpty) await repo.upsertSets(sets);
      if (context.mounted) {
        context.push('/session/$sessId');
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Failed to generate WOD: $e')));
    }
  }

  Future<void> _renameSession(
    BuildContext context,
    WidgetRef ref,
    WorkoutSession session,
  ) async {
    final tc = TextEditingController(text: session.title);
    final next = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Rename Workout'),
        content: TextField(
          controller: tc,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Workout Name',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(tc.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (next == null || next.isEmpty) return;
    await ref.read(dataRepositoryProvider).upsertSession(
          session.toCompanion(false).copyWith(title: Value(next)),
        );
  }

  Future<void> _reopenSession(
    BuildContext context,
    WidgetRef ref,
    WorkoutSession session,
  ) async {
    await ref.read(dataRepositoryProvider).upsertSession(
          session.toCompanion(false).copyWith(
            status: const Value('in_progress'),
            completedAt: const Value(null),
          ),
        );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Reopened ${session.title}.')),
      );
    }
  }

  Future<void> _rescheduleSession(
    BuildContext context,
    WidgetRef ref,
    WorkoutSession session,
  ) async {
    final initial = DateTime.tryParse(session.date) ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked == null) return;
    await ref.read(dataRepositoryProvider).rescheduleSession(session.id, formatIsoDate(picked));
  }

  Future<void> _duplicateToToday(
    BuildContext context,
    WidgetRef ref,
    WorkoutSession session,
  ) async {
    final repo = ref.read(dataRepositoryProvider);
    final oldBlocks = await repo.watchBlocks(session.id).first;
    final oldSets = await repo.watchSets(session.id).first;
    final newSessId = 'sess_${_uuid.v4().substring(0, 8)}';
    final todayIso = formatIsoDate(DateTime.now());
    await repo.upsertSession(
      WorkoutSessionsCompanion.insert(
        id: newSessId,
        date: todayIso,
        title: session.title,
        source: Value(session.source),
        status: const Value('planned'),
      ),
    );
    final blockMap = <String, String>{};
    final newBlocks = <WorkoutBlocksCompanion>[];
    for (final b in oldBlocks) {
      final newBlkId = 'blk_${_uuid.v4().substring(0, 8)}';
      blockMap[b.id] = newBlkId;
      newBlocks.add(b.toCompanion(false).copyWith(
            id: Value(newBlkId),
            sessionId: Value(newSessId),
          ));
    }
    final newSets = oldSets
        .map((s) => s.toCompanion(false).copyWith(
              id: Value('set_${_uuid.v4().substring(0, 8)}'),
              sessionId: Value(newSessId),
              blockId: Value(blockMap[s.blockId] ?? s.blockId),
              isComplete: const Value(0),
              completedAt: const Value(null),
              isPr: const Value(0),
            ))
        .toList();
    if (newBlocks.isNotEmpty) await repo.upsertBlocks(newBlocks);
    if (newSets.isNotEmpty) await repo.upsertSets(newSets);
  }

  Future<void> _confirmDeleteSession(
    BuildContext context,
    WidgetRef ref,
    WorkoutSession session,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Workout?'),
        content: Text(
          'Delete "${session.title}"? This will remove the workout and all of its logged sets.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(dataRepositoryProvider).deleteSession(session.id);
  }

  Future<void> _confirmDeletePlan(
    BuildContext context,
    WidgetRef ref,
    WorkoutSession session,
  ) async {
    final planId = session.planId;
    if (planId == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Entire Schedule?'),
        content: const Text(
          'This removes all remaining planned workouts from this scheduled program. Completed workouts will not be affected.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete Schedule'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(dataRepositoryProvider).deletePlannedSessionsByPlan(planId);
    messenger.showSnackBar(
      const SnackBar(content: Text('Deleted planned workouts for this schedule.')),
    );
  }

  Future<void> _confirmClearUpcomingPlanned(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final todayIso = formatIsoDate(DateTime.now());
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear Upcoming Planned?'),
        content: Text(
          'Remove all planned workouts from $todayIso onward? Completed and in-progress workouts will not be affected.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Clear Upcoming'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(dataRepositoryProvider).deletePlannedSessionsFrom(todayIso);
    messenger.showSnackBar(
      const SnackBar(content: Text('Cleared all upcoming planned workouts.')),
    );
  }

  Future<void> _confirmClearAllPlanned(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Clear All Planned Workouts?'),
        content: const Text(
          'Remove every planned workout across the entire calendar (past and future)? Completed workouts will not be affected.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Clear All Planned'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(dataRepositoryProvider).deleteAllPlannedSessions();
    messenger.showSnackBar(
      const SnackBar(content: Text('Cleared all planned workouts.')),
    );
  }

  Future<void> _saveAsTemplate(
    BuildContext context,
    WidgetRef ref,
    WorkoutSession session,
  ) async {
    final nameCtrl = TextEditingController(text: session.title);
    final chosenName = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Save as Template'),
        content: TextField(
          controller: nameCtrl,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Template Name',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(nameCtrl.text.trim()),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (chosenName == null || chosenName.isEmpty) return;

    final repo = ref.read(dataRepositoryProvider);
    final blocks = await repo.watchBlocks(session.id).first;
    final sets = await repo.watchSets(session.id).first;

    final exIds = <String>[];
    final seen = <String>{};
    for (final st in sets) {
      if (seen.add(st.exerciseId)) {
        exIds.add(st.exerciseId);
      }
    }

    final rawJson = jsonEncode({
      'blocks': [
        for (final blk in blocks)
          {
            'blockType': blk.blockType,
            'title': blk.title,
            'exercises': [
              for (final st in sets.where((s) => s.blockId == blk.id))
                {
                  'exerciseId': st.exerciseId,
                  'reps': st.reps,
                  'durationSec': st.durationSec,
                  'restSec': st.restSec,
                },
            ],
          },
      ],
    });

    await repo.upsertTemplate(
      WorkoutTemplatesCompanion.insert(
        id: 'tpl_${_uuid.v4().substring(0, 8)}',
        name: chosenName,
        summary: Value('${exIds.length} exercises'),
        exerciseIdsJson: Value(jsonEncode(exIds)),
        rawTemplateJson: Value(rawJson),
      ),
    );

    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Saved template "$chosenName" (${exIds.length} exercises).'),
          action: SnackBarAction(
            label: 'Templates',
            onPressed: () => context.go('/templates'),
          ),
        ),
      );
    }
  }
}
