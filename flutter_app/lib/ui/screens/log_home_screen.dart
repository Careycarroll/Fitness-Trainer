import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../data/db/app_database.dart';
import '../../engine/planner_engine.dart';
import '../../engine/session_export_engine.dart';
import '../../providers/app_providers.dart';
import '../../providers/coaching_provider.dart';
import '../../providers/engine_providers.dart';
import '../../providers/export_helpers.dart';
import '../../providers/logger_controller.dart';
import '../../providers/session_providers.dart';
import '../../providers/settings_provider.dart';
import '../../providers/weekly_digest_provider.dart';
import '../../services/audio_cue_service.dart';
import '../theme/layout_breakpoints.dart';
import '../widgets/calendar/month_calendar_card.dart';
import '../widgets/calendar/session_summary_card.dart';
import '../widgets/dashboard/goals_and_reports_sheet.dart';
import '../widgets/dashboard/today_macros_card.dart';
import '../widgets/dashboard/weekly_consistency_card.dart';
import '../widgets/dashboard/weekly_digest_card.dart';
import '../widgets/logger/post_workout_replay_dialog.dart';
import '../widgets/logger/readiness_checkin_dialog.dart';
import '../widgets/quick_log/quick_log_sheet.dart';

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
    final detraining = ref.watch(detrainingStatusProvider);
    final dismissedDate = ref.watch(dismissedWelcomeBackDateProvider);
    final todayIso = formatIsoDate(DateTime.now());
    final showWelcomeBack = detraining.shouldOfferRamp && dismissedDate != todayIso;
    final goals = ref.watch(trainingGoalsProvider);
    final activeGoals = goals.where((g) => !g.isAchieved).toList();
    final nearestGoal = activeGoals.isNotEmpty
        ? (List<TrainingGoal>.from(activeGoals)
              ..sort((a, b) => b.progressRatio.compareTo(a.progressRatio)))
            .first
        : null;
    final digest = ref.watch(latestCompletedWeekDigestProvider);
    final digestNotifsEnabled = ref.watch(
      appPreferencesProvider.select((p) => p.weeklyDigestNotificationsEnabled),
    );
    final digestRepo = ref.read(dataRepositoryProvider);
    final digestAudioCues = ref.read(audioCueServiceProvider);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!context.mounted) return;
      WeeklyDigestNotificationCoordinator.notifyIfDue(
        repo: digestRepo,
        audioCues: digestAudioCues,
        digest: digest,
        enabled: digestNotifsEnabled,
      );
    });

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: LayoutBreakpoints.appBarHeight(context),
        title: const Text('Workout Log'),
        actions: [
          IconButton(
            tooltip: 'Quick Log Workout',
            icon: const Icon(Icons.bolt_outlined),
            onPressed: () => showQuickLogSheet(
              context,
              initialMode: QuickLogMode.workout,
              targetDateIso: selectedIso,
            ),
          ),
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
          final layout = LayoutBreakpoints.of(context);
          final isShortLandscape = layout == AppLayoutClass.shortLandscape;
          final isWide = layout != AppLayoutClass.portrait;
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
            onDropSession: (session, targetDate) =>
                _handleDropReschedule(context, ref, session, targetDate),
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
                  child: () {
                    final card = SessionSummaryCard(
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
                      onExportMarkdown: s.status == 'completed'
                          ? () => _exportSingleSession(context, ref, s, 'md')
                          : null,
                      onExportCsv: s.status == 'completed'
                          ? () => _exportSingleSession(context, ref, s, 'csv')
                          : null,
                      onDelete: () => _confirmDeleteSession(context, ref, s),
                      onDeletePlan: (s.status == 'planned' && s.planId != null)
                          ? () => _confirmDeletePlan(context, ref, s)
                          : null,
                    );
                    final scheme = Theme.of(context).colorScheme;
                    return LongPressDraggable<WorkoutSession>(
                      data: s,
                      delay: const Duration(milliseconds: 250),
                      feedback: Material(
                        elevation: 6,
                        borderRadius: BorderRadius.circular(12),
                        color: scheme.surfaceContainerHighest,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 240),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(
                                  Icons.drag_indicator,
                                  size: 18,
                                  color: scheme.primary,
                                ),
                                const SizedBox(width: 6),
                                Flexible(
                                  child: Text(
                                    s.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleSmall
                                        ?.copyWith(fontWeight: FontWeight.w600),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      childWhenDragging: Opacity(opacity: 0.4, child: card),
                      child: card,
                    );
                  }(),
                ),
          ];

          final welcomeBackCard = showWelcomeBack
              ? Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Card(
                    color: const Color(0xFFD29922).withValues(alpha: 0.14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: BorderSide(
                        color: const Color(0xFFD29922).withValues(alpha: 0.5),
                      ),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.waving_hand_outlined, color: Color(0xFFD29922)),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Welcome Back · ${detraining.daysSinceLastWorkout}d break',
                                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                        fontWeight: FontWeight.bold,
                                      ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Ease back in with a deterministic −10% load & −1 set re-entry ramp on your next workout.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: [
                              FilledButton.tonal(
                                onPressed: () async {
                                  final plannedToday = daySessions
                                      .where((s) => s.status == 'planned')
                                      .firstOrNull;
                                  final messenger = ScaffoldMessenger.of(context);
                                  if (plannedToday != null) {
                                    final res = await ref
                                        .read(loggerControllerProvider(plannedToday.id))
                                        .applyReEntryRamp();
                                    ref.read(dismissedWelcomeBackDateProvider.notifier).state =
                                        todayIso;
                                    messenger.clearSnackBars();
                                    messenger.showSnackBar(
                                      SnackBar(
                                        duration: const Duration(seconds: 5),
                                        content: Text(
                                          'Applied re-entry ramp (${res.updatedSets} scaled, ${res.trimmedSets} trimmed).',
                                        ),
                                        action: SnackBarAction(
                                          label: 'Undo',
                                          onPressed: res.undo,
                                        ),
                                      ),
                                    );
                                  } else {
                                    messenger.showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Re-entry ramp will be offered when you start a planned workout.',
                                        ),
                                      ),
                                    );
                                  }
                                },
                                child: const Text('Apply −10% / −1 Set Ramp'),
                              ),
                              TextButton(
                                onPressed: () => ref
                                    .read(dismissedWelcomeBackDateProvider.notifier)
                                    .state = todayIso,
                                child: const Text('Dismiss'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                )
              : null;

          final goalsStrip = Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Card(
              child: ListTile(
                dense: true,
                leading: Icon(
                  Icons.flag_outlined,
                  color: Theme.of(context).colorScheme.primary,
                ),
                title: Text(
                  activeGoals.isEmpty
                      ? 'Goals & Mesocycle Reports'
                      : '${activeGoals.length} active goal${activeGoals.length == 1 ? '' : 's'}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                subtitle: Text(
                  nearestGoal != null
                      ? 'Nearest: ${nearestGoal.title} (${(nearestGoal.progressRatio * 100).round()}%)'
                      : 'Track lift e1RMs, weekly targets & archived blocks',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => showGoalsAndReportsSheet(context),
              ),
            ),
          );

          final consistencyCard = const WeeklyConsistencyCard();
          final digestCard = const WeeklyDigestCard();
          final macrosCard = const TodayMacrosCard();

          if (isWide) {
            return SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.all(isShortLandscape ? 10 : 16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: isShortLandscape
                          ? (constraints.maxWidth * 0.44).clamp(240.0, 400.0)
                          : 400,
                      child: ListView(
                        children: [
                          if (resumeBanner != null) resumeBanner,
                          consistencyCard,
                          const SizedBox(height: 12),
                          calendar,
                          const SizedBox(height: 12),
                          macrosCard,
                        ],
                      ),
                    ),
                    SizedBox(width: isShortLandscape ? 12 : 20),
                    Expanded(
                      child: ListView(
                        children: [
                          if (welcomeBackCard != null) welcomeBackCard,
                          digestCard,
                          goalsStrip,
                          ...dayWidgets,
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.all(14),
            children: [
              if (resumeBanner != null) resumeBanner,
              if (welcomeBackCard != null) welcomeBackCard,
              ...dayWidgets,
              const SizedBox(height: 12),
              consistencyCard,
              const SizedBox(height: 12),
              digestCard,
              macrosCard,
              const SizedBox(height: 12),
              goalsStrip,
              calendar,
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
      final detraining = ref.read(detrainingStatusProvider);
      final todayIso = formatIsoDate(DateTime.now());
      final dismissedDate = ref.read(dismissedWelcomeBackDateProvider);
      if (detraining.shouldOfferRamp && dismissedDate != todayIso && context.mounted) {
        final applyRamp = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text('Welcome Back (${detraining.daysSinceLastWorkout}d off)'),
            content: const Text(
              'Apply a −10% load and −1 set re-entry ramp to ease back into this workout?',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(false),
                child: const Text('Skip'),
              ),
              FilledButton(
                onPressed: () => Navigator.of(ctx).pop(true),
                child: const Text('Apply Ramp'),
              ),
            ],
          ),
        );
        ref.read(dismissedWelcomeBackDateProvider.notifier).state = todayIso;
        if (applyRamp == true) {
          await ref.read(loggerControllerProvider(session.id)).applyReEntryRamp();
        }
      }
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
    final activeProfileId = ref.read(activeEquipmentProfileIdProvider);
    final id = await ref.read(sessionCreationServiceProvider).createEmptySession(
          isoDate: isoDate,
          title: 'Custom Workout',
          source: 'custom',
          equipmentProfileId: activeProfileId,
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
        avoidJoints: prefs.effectiveAvoidJoints,
      );

      final sessId =
          await ref.read(sessionCreationServiceProvider).createFromGeneratedSession(
                wodSession,
                isoDate: isoDate,
                source: 'wod',
                status: 'in_progress',
                equipmentProfileId: activeProfile.id,
              );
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

  Future<void> _handleDropReschedule(
    BuildContext context,
    WidgetRef ref,
    WorkoutSession session,
    DateTime targetDate,
  ) async {
    final previousDate = session.date;
    final targetIso = formatIsoDate(targetDate);
    if (previousDate == targetIso) return;
    final messenger = ScaffoldMessenger.of(context);
    final repo = ref.read(dataRepositoryProvider);
    await repo.rescheduleSession(session.id, targetIso);
    ref.read(selectedDateProvider.notifier).state = targetDate;
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 5),
        content: Text(
          'Moved "${session.title}" to ${DateFormat('EEE, MMM d').format(targetDate)}',
        ),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () {
            repo.rescheduleSession(session.id, previousDate);
            final prevDt = DateTime.tryParse(previousDate);
            if (prevDt != null) {
              ref.read(selectedDateProvider.notifier).state = prevDt;
            }
          },
        ),
      ),
    );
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

  Future<void> _exportSingleSession(
    BuildContext context,
    WidgetRef ref,
    WorkoutSession session,
    String format,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final repo = ref.read(dataRepositoryProvider);
      final catalog = ref.read(exercisesProvider).valueOrNull ?? const {};
      final prefs = ref.read(appPreferencesProvider);
      final blocks = await repo.watchBlocks(session.id).first;
      final sets = await repo.watchSets(session.id).first;
      final dto = buildExportableSession(
        session: session,
        blocks: blocks,
        sets: sets,
        catalog: catalog,
      );
      final opts = ExportOptions(
        weightUnit: prefs.weightUnit,
        distanceUnit: prefs.distanceUnit,
      );
      final content = format == 'csv'
          ? SessionExportEngine.toCsv([dto], options: opts)
          : SessionExportEngine.toObsidianMarkdown(dto, options: opts);
      final ext = format == 'csv' ? 'csv' : 'md';
      final slug = session.title
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
          .replaceAll(RegExp(r'^-+|-+$'), '');
      final fileName = '${session.date}-${slug.isEmpty ? 'workout' : slug}.$ext';

      final path = await FilePicker.platform.saveFile(
        dialogTitle: 'Export Workout (.$ext)',
        fileName: fileName,
        type: FileType.custom,
        allowedExtensions: [ext],
        bytes: Uint8List.fromList(utf8.encode(content)),
      );
      if (path == null) return;
      if (!path.startsWith('content://')) {
        await File(path).writeAsString(content);
      }
      messenger.showSnackBar(
        SnackBar(content: Text('Exported "${session.title}" to $fileName.')),
      );
    } catch (e) {
      if (format == 'md') {
        try {
          final repo = ref.read(dataRepositoryProvider);
          final catalog = ref.read(exercisesProvider).valueOrNull ?? const {};
          final prefs = ref.read(appPreferencesProvider);
          final blocks = await repo.watchBlocks(session.id).first;
          final sets = await repo.watchSets(session.id).first;
          final md = SessionExportEngine.toObsidianMarkdown(
            buildExportableSession(
              session: session,
              blocks: blocks,
              sets: sets,
              catalog: catalog,
            ),
            options: ExportOptions(
              weightUnit: prefs.weightUnit,
              distanceUnit: prefs.distanceUnit,
            ),
          );
          await Clipboard.setData(ClipboardData(text: md));
          messenger.showSnackBar(
            const SnackBar(content: Text('Copied workout Markdown to clipboard.')),
          );
          return;
        } catch (_) {}
      }
      messenger.showSnackBar(SnackBar(content: Text('Export failed: $e')));
    }
  }

  Future<void> _duplicateToToday(
    BuildContext context,
    WidgetRef ref,
    WorkoutSession session,
  ) async {
    final activeProfileId = ref.read(activeEquipmentProfileIdProvider);
    await ref.read(sessionCreationServiceProvider).duplicateSession(
          session,
          targetIsoDate: formatIsoDate(DateTime.now()),
          status: 'planned',
          equipmentProfileId: activeProfileId,
        );
  }

  Future<void> _confirmDeleteSession(
    BuildContext context,
    WidgetRef ref,
    WorkoutSession session,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Move to Recently Deleted?'),
        content: Text(
          'Move "${session.title}" to Recently Deleted? You can restore this workout for 30 days in Settings → Data & Backup.',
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
    final repo = ref.read(dataRepositoryProvider);
    await repo.softDeleteSession(session.id);
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        duration: const Duration(seconds: 5),
        content: Text('Moved "${session.title}" to Recently Deleted.'),
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () => repo.restoreSession(session.id),
        ),
      ),
    );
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
