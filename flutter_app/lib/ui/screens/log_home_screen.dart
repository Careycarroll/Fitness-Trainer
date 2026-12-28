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
import '../../providers/session_providers.dart';
import '../../providers/settings_provider.dart';
import '../widgets/calendar/month_calendar_card.dart';
import '../widgets/calendar/session_summary_card.dart';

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
      appBar: AppBar(title: const Text('Workout Log')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          if (activeSession != null)
            Padding(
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
            ),
          MonthCalendarCard(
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
              ref.read(selectedDateProvider.notifier).state = DateTime(now.year, now.month, now.day);
            },
          ),
          const SizedBox(height: 16),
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
                  onReschedule: () => _rescheduleSession(context, ref, s),
                  onDuplicateToToday: () => _duplicateToToday(context, ref, s),
                  onDelete: () => _deleteWithUndo(context, ref, s),
                ),
              ),
        ],
      ),
    );
  }

  Future<void> _openSession(
    BuildContext context,
    WidgetRef ref,
    WorkoutSession session,
  ) async {
    if (session.status == 'planned') {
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

  Future<void> _deleteWithUndo(
    BuildContext context,
    WidgetRef ref,
    WorkoutSession session,
  ) async {
    final repo = ref.read(dataRepositoryProvider);
    final messenger = ScaffoldMessenger.of(context);
    final savedBlocks = await repo.watchBlocks(session.id).first;
    final savedSets = await repo.watchSets(session.id).first;
    await repo.deleteSession(session.id);

    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 5),
        content: Text('Deleted "${session.title}"'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () async {
            await repo.upsertSession(session.toCompanion(false));
            if (savedBlocks.isNotEmpty) {
              await repo.upsertBlocks(savedBlocks.map((b) => b.toCompanion(false)).toList());
            }
            if (savedSets.isNotEmpty) {
              await repo.upsertSets(savedSets.map((s) => s.toCompanion(false)).toList());
            }
          },
        ),
      ),
    );
  }
}
