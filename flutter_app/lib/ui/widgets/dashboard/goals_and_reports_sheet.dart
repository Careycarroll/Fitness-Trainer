import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../engine/workout_logic.dart';
import '../../../providers/app_providers.dart';
import '../../../providers/coaching_provider.dart';
import '../../../providers/session_providers.dart';
import '../../../providers/settings_provider.dart';

Future<void> showGoalsAndReportsSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    builder: (ctx) => SizedBox(
      height: (MediaQuery.sizeOf(ctx).height * 0.80).clamp(420.0, 720.0),
      child: const GoalsAndReportsSheet(),
    ),
  );
}

class GoalsAndReportsSheet extends ConsumerWidget {
  const GoalsAndReportsSheet({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return DefaultTabController(
      length: 2,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 8, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Goals & Mesocycle Reports',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
          ),
          const TabBar(
            tabs: [
              Tab(text: 'Goals'),
              Tab(text: 'Mesocycle Reports'),
            ],
          ),
          const Expanded(
            child: TabBarView(
              children: [
                _GoalsTab(),
                _ReportsTab(),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GoalsTab extends ConsumerWidget {
  const _GoalsTab();

  Future<void> _showAddGoalDialog(BuildContext context, WidgetRef ref) async {
    final titleCtrl = TextEditingController();
    final targetCtrl = TextEditingController();
    final unit = ref.read(appPreferencesProvider).weightUnit;
    final catalog = ref.read(mergedExerciseCatalogProvider).values.toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    var type = 'lift_e1rm';
    var selectedExId = catalog.isNotEmpty ? catalog.first.id : 'barbell-bench-press';

    final created = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('New Training Goal'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: type,
                  decoration: const InputDecoration(
                    labelText: 'Goal Type',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  items: const [
                    DropdownMenuItem(value: 'lift_e1rm', child: Text('Lift Est. 1RM')),
                    DropdownMenuItem(value: 'weekly_workouts', child: Text('Weekly Workouts')),
                    DropdownMenuItem(value: 'bodyweight', child: Text('Target Bodyweight')),
                    DropdownMenuItem(value: 'custom', child: Text('Custom Milestone')),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => type = v);
                  },
                ),
                const SizedBox(height: 10),
                if (type == 'lift_e1rm' && catalog.isNotEmpty) ...[
                  DropdownButtonFormField<String>(
                    value: selectedExId,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Exercise',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                    items: catalog
                        .take(80)
                        .map((e) => DropdownMenuItem(value: e.id, child: Text(e.name)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => selectedExId = v);
                    },
                  ),
                  const SizedBox(height: 10),
                ],
                TextField(
                  controller: titleCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Goal Title',
                    hintText: 'e.g. 225 lb Bench Press',
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: targetCtrl,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: type == 'weekly_workouts'
                        ? 'Workouts / Week'
                        : (type == 'custom' ? 'Target (optional)' : 'Target ($unit)'),
                    border: const OutlineInputBorder(),
                    isDense: true,
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Save')),
          ],
        ),
      ),
    );
    if (created != true) return;
    final target = double.tryParse(targetCtrl.text.trim()) ?? 1.0;
    final title = titleCtrl.text.trim().isNotEmpty
        ? titleCtrl.text.trim()
        : (type == 'lift_e1rm'
            ? '${WorkoutLogic.formatNum(target)} $unit e1RM'
            : (type == 'weekly_workouts' ? '${target.round()} workouts/wk' : 'Goal'));
    await ref.read(trainingGoalsProvider.notifier).addGoal(
          title: title,
          type: type,
          exerciseId: type == 'lift_e1rm' ? selectedExId : null,
          targetValue: target,
          unit: type == 'weekly_workouts' ? 'workouts' : (type == 'custom' ? '' : unit),
        );
    await ref.read(trainingGoalsProvider.notifier).evaluateAndMarkAchievedGoals();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goals = ref.watch(trainingGoalsProvider);
    final notifier = ref.read(trainingGoalsProvider.notifier);
    final scheme = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        FilledButton.icon(
          icon: const Icon(Icons.add),
          label: const Text('Add Goal'),
          onPressed: () => _showAddGoalDialog(context, ref),
        ),
        const SizedBox(height: 12),
        if (goals.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                'No goals yet. Track lift e1RM milestones, weekly consistency, bodyweight, or custom goals.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
            ),
          )
        else
          for (final g in goals)
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        if (g.type == 'custom')
                          Checkbox(
                            visualDensity: VisualDensity.compact,
                            value: g.isAchieved,
                            onChanged: (_) => notifier.toggleCustomAchieved(g.id),
                          )
                        else
                          Icon(
                            g.isAchieved ? Icons.verified : Icons.flag_outlined,
                            size: 20,
                            color: g.isAchieved ? const Color(0xFF3FB950) : scheme.primary,
                          ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            g.title,
                            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                        ),
                        if (g.isAchieved)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFF3FB950).withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Text(
                              'Achieved',
                              style: TextStyle(
                                color: Color(0xFF3FB950),
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.delete_outline, size: 18),
                          onPressed: () => notifier.deleteGoal(g.id),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(4),
                      child: LinearProgressIndicator(
                        value: g.progressRatio,
                        minHeight: 7,
                        color: g.isAchieved ? const Color(0xFF3FB950) : scheme.primary,
                        backgroundColor: scheme.surfaceContainerHighest,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${WorkoutLogic.formatNum(g.currentValue)} / ${WorkoutLogic.formatNum(g.targetValue)}${g.unit.isNotEmpty ? ' ${g.unit}' : ''}',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                    ),
                  ],
                ),
              ),
            ),
      ],
    );
  }
}

class _ReportsTab extends ConsumerWidget {
  const _ReportsTab();

  Future<void> _archiveCurrent(BuildContext context, WidgetRef ref) async {
    final titleCtrl = TextEditingController(text: '4-Week Block');
    var weeks = 4;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: const Text('Archive Current Mesocycle'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: titleCtrl,
                decoration: const InputDecoration(
                  labelText: 'Block Title',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 10),
              SegmentedButton<int>(
                segments: const [
                  ButtonSegment(value: 4, label: Text('4 wk')),
                  ButtonSegment(value: 6, label: Text('6 wk')),
                  ButtonSegment(value: 8, label: Text('8 wk')),
                ],
                selected: {weeks},
                onSelectionChanged: (s) => setState(() => weeks = s.first),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Archive')),
          ],
        ),
      ),
    );
    if (confirmed != true) return;
    final now = DateTime.now();
    final start = now.subtract(Duration(days: weeks * 7 - 1));
    await ref.read(mesocycleReportsProvider.notifier).archiveBlock(
          title: titleCtrl.text.trim(),
          weeks: weeks,
          startDate: formatIsoDate(start),
          endDate: formatIsoDate(now),
        );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final reports = ref.watch(mesocycleReportsProvider);
    final unit = ref.watch(appPreferencesProvider.select((p) => p.weightUnit));
    final scheme = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                icon: const Icon(Icons.archive_outlined, size: 18),
                label: const Text('Archive Current Block'),
                onPressed: () => _archiveCurrent(context, ref),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton.icon(
              icon: const Icon(Icons.calendar_month_outlined, size: 18),
              label: const Text('Next Block'),
              onPressed: () {
                Navigator.of(context).pop();
                context.go('/plan');
              },
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (reports.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Text(
                'No archived mesocycle reports yet. Archive your current block to capture tonnage, PRs, adherence, and top lift gains.',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
            ),
          )
        else
          for (final r in reports)
            Card(
              margin: const EdgeInsets.only(bottom: 10),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            r.title,
                            style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          icon: const Icon(Icons.delete_outline, size: 18),
                          onPressed: () =>
                              ref.read(mesocycleReportsProvider.notifier).deleteReport(r.id),
                        ),
                      ],
                    ),
                    Text(
                      '${r.startDate} → ${r.endDate} · ${r.weeks}w',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        Chip(label: Text('${r.completedWorkouts} workouts (${r.adherencePct}%)')),
                        Chip(
                          label: Text(
                            '${WorkoutLogic.formatNum(WorkoutLogic.kgToDisplay(r.totalTonnageKg, unit))} $unit vol',
                          ),
                        ),
                        Chip(label: Text('${r.prsHit} PRs')),
                      ],
                    ),
                    if (r.topLiftDeltas.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      for (final d in r.topLiftDeltas)
                        Text(
                          '↑ ${d.exerciseName}: +${WorkoutLogic.formatNum(WorkoutLogic.kgToDisplay(d.deltaKg, unit))} $unit e1RM',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: const Color(0xFF3FB950),
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                    ],
                  ],
                ),
              ),
            ),
      ],
    );
  }
}
