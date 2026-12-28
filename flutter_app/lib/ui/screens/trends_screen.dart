import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../data/db/app_database.dart';
import '../../engine/trends_analytics.dart';
import '../../engine/workout_logic.dart';
import '../../providers/app_providers.dart';
import '../../providers/engine_providers.dart';
import '../../providers/feature_providers.dart';
import '../../providers/session_providers.dart';
import '../../providers/settings_provider.dart';

const _uuid = Uuid();

class TrendsScreen extends ConsumerStatefulWidget {
  const TrendsScreen({super.key});

  @override
  ConsumerState<TrendsScreen> createState() => _TrendsScreenState();
}

class _TrendsScreenState extends ConsumerState<TrendsScreen> {
  int? _timeframeDays = 56; // 8w default
  String? _selectedExerciseId;

  @override
  Widget build(BuildContext context) {
    final allSets = ref.watch(completedSetsWithDateProvider).valueOrNull ?? const [];
    final exercises = ref.watch(exercisesProvider).valueOrNull ?? const {};
    final defs = ref.watch(engineDefsProvider).valueOrNull;
    final bodyMetrics = ref.watch(bodyMetricsProvider).valueOrNull ?? const <BodyMetric>[];
    final prefs = ref.watch(appPreferencesProvider);
    final unit = prefs.weightUnit;
    final scheme = Theme.of(context).colorScheme;

    final filtered = TrendsAnalytics.filterByDays(allSets, days: _timeframeDays);
    final weeks = _timeframeDays != null ? _timeframeDays! / 7.0 : 8.0;
    final rings = TrendsAnalytics.computeMuscleRings(
      sets: filtered,
      exercises: exercises,
      landmarks: defs?.landmarks ?? const {},
      weeks: weeks,
    );
    final weekDots = TrendsAnalytics.currentWeekActivity(allSets);
    final recentPrs = TrendsAnalytics.computeWeeklyPrs(
      TrendsAnalytics.filterByDays(allSets, days: 7),
    );

    final loggedExCounts = <String, int>{};
    for (final e in allSets) {
      if ((e.set.weightKg ?? 0) > 0 && (e.set.reps ?? 0) > 0) {
        loggedExCounts[e.set.exerciseId] = (loggedExCounts[e.set.exerciseId] ?? 0) + 1;
      }
    }
    final rankedExIds = loggedExCounts.keys.toList()
      ..sort((a, b) => loggedExCounts[b]!.compareTo(loggedExCounts[a]!));
    final activeExId = (_selectedExerciseId != null && rankedExIds.contains(_selectedExerciseId))
        ? _selectedExerciseId
        : (rankedExIds.isNotEmpty ? rankedExIds.first : null);
    final e1rmSeries = activeExId != null
        ? TrendsAnalytics.computeE1rmSeries(sets: filtered, exerciseId: activeExId)
        : const <E1rmPoint>[];

    final filteredMetrics = _timeframeDays == null
        ? bodyMetrics
        : bodyMetrics.where((m) {
            final dt = DateTime.tryParse(m.date);
            final cutoff = DateTime.now().subtract(Duration(days: _timeframeDays!));
            return dt != null && !dt.isBefore(cutoff);
          }).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Trends')),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          SegmentedButton<int?>(
            segments: const [
              ButtonSegment(value: 28, label: Text('4w')),
              ButtonSegment(value: 56, label: Text('8w')),
              ButtonSegment(value: 84, label: Text('12w')),
              ButtonSegment(value: null, label: Text('All')),
            ],
            selected: {_timeframeDays},
            onSelectionChanged: (s) => setState(() => _timeframeDays = s.first),
          ),
          const SizedBox(height: 12),
          // 1. Weekly Activity Strip
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('This Week', style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      for (var i = 0; i < 7; i++)
                        Column(
                          children: [
                            Text(
                              const ['M', 'T', 'W', 'T', 'F', 'S', 'S'][i],
                              style: Theme.of(context).textTheme.labelSmall,
                            ),
                            const SizedBox(height: 4),
                            CircleAvatar(
                              radius: 10,
                              backgroundColor: weekDots[i]
                                  ? const Color(0xFF3FB950)
                                  : scheme.surfaceContainerHighest,
                            ),
                          ],
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          // 2. 15-Muscle MEV/MRV Ring Grid
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Weekly Volume (MEV / MRV)',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 10),
                  LayoutBuilder(
                    builder: (_, constraints) {
                      final cols = constraints.maxWidth > 600 ? 5 : 3;
                      return GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: rings.length,
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: cols,
                          childAspectRatio: 1.0,
                        ),
                        itemBuilder: (_, i) {
                          final r = rings[i];
                          final color = switch (r.status) {
                            MuscleVolumeStatus.belowMev => scheme.onSurfaceVariant,
                            MuscleVolumeStatus.productive => const Color(0xFF3FB950),
                            MuscleVolumeStatus.aboveMav => const Color(0xFFF0B429),
                            MuscleVolumeStatus.overMrv => const Color(0xFFEF4444),
                          };
                          final pct = r.mrv > 0 ? (r.weeklySets / r.mrv).clamp(0.0, 1.0) : 0.0;
                          return InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () {
                              showDialog<void>(
                                context: context,
                                builder: (ctx) => AlertDialog(
                                  title: Text(r.muscle.replaceAll('_', ' ')),
                                  content: Text(
                                    'Avg: ${r.weeklySets.toStringAsFixed(1)} sets/wk\n'
                                    'MEV: ${r.mev} · MAV: ${r.mav} · MRV: ${r.mrv}',
                                  ),
                                  actions: [
                                    TextButton(
                                      onPressed: () => Navigator.of(ctx).pop(),
                                      child: const Text('OK'),
                                    ),
                                  ],
                                ),
                              );
                            },
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                SizedBox(
                                  width: 44,
                                  height: 44,
                                  child: Stack(
                                    alignment: Alignment.center,
                                    children: [
                                      CircularProgressIndicator(
                                        value: pct,
                                        strokeWidth: 5,
                                        backgroundColor: scheme.surfaceContainerHighest,
                                        color: color,
                                      ),
                                      Text(
                                        r.weeklySets.toStringAsFixed(0),
                                        style: Theme.of(context).textTheme.labelSmall,
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  r.muscle.replaceAll('_', ' '),
                                  style: Theme.of(context).textTheme.labelSmall,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          );
                        },
                      );
                    },
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          // 3. Weekly PRs Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Weekly PRs (7d)', style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 6),
                  if (recentPrs.isEmpty)
                    const Text('Complete weighted sets this week to see PRs.')
                  else
                    for (final pr in recentPrs.take(6))
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(exercises[pr.exerciseId]?.name ?? pr.exerciseId),
                        subtitle: Text(pr.date),
                        trailing: Text(
                          '${WorkoutLogic.formatNum(WorkoutLogic.kgToDisplay(pr.weightKg, unit))} $unit × ${pr.reps}',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          // 4. Exercise e1RM Progression Chart
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('e1RM Progression', style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 8),
                  if (rankedExIds.isEmpty)
                    const Text('No completed weighted sets yet.')
                  else ...[
                    DropdownButtonFormField<String>(
                      value: activeExId,
                      decoration: const InputDecoration(
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      items: rankedExIds
                          .map((id) => DropdownMenuItem(
                                value: id,
                                child: Text(exercises[id]?.name ?? id),
                              ))
                          .toList(),
                      onChanged: (v) => setState(() => _selectedExerciseId = v),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      height: 180,
                      child: e1rmSeries.length < 2
                          ? const Center(child: Text('Log at least 2 sessions for a chart.'))
                          : LineChart(
                              LineChartData(
                                gridData: const FlGridData(show: true),
                                titlesData: const FlTitlesData(show: false),
                                borderData: FlBorderData(show: false),
                                lineBarsData: [
                                  LineChartBarData(
                                    isCurved: true,
                                    color: scheme.primary,
                                    barWidth: 3,
                                    spots: [
                                      for (var i = 0; i < e1rmSeries.length; i++)
                                        FlSpot(
                                          i.toDouble(),
                                          WorkoutLogic.kgToDisplay(e1rmSeries[i].e1rmKg, unit),
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          // 5. Bodyweight Tracker
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Bodyweight', style: Theme.of(context).textTheme.titleSmall),
                      FilledButton.tonalIcon(
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Log Weight'),
                        onPressed: () => _logBodyweight(context, unit),
                      ),
                    ],
                  ),
                  if (bodyMetrics.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      'Latest: ${WorkoutLogic.formatNum(WorkoutLogic.kgToDisplay(bodyMetrics.last.weightKg, unit))} $unit (${bodyMetrics.last.date})',
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  if (filteredMetrics.length >= 2)
                    SizedBox(
                      height: 150,
                      child: LineChart(
                        LineChartData(
                          gridData: const FlGridData(show: true),
                          titlesData: const FlTitlesData(show: false),
                          borderData: FlBorderData(show: false),
                          lineBarsData: [
                            LineChartBarData(
                              isCurved: true,
                              color: const Color(0xFF3FB950),
                              barWidth: 3,
                              spots: [
                                for (var i = 0; i < filteredMetrics.length; i++)
                                  FlSpot(
                                    i.toDouble(),
                                    WorkoutLogic.kgToDisplay(filteredMetrics[i].weightKg, unit),
                                  ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  for (final m in bodyMetrics.reversed.take(5))
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        '${WorkoutLogic.formatNum(WorkoutLogic.kgToDisplay(m.weightKg, unit))} $unit',
                      ),
                      subtitle: Text(m.date),
                      trailing: IconButton(
                        icon: const Icon(Icons.delete_outline, size: 18),
                        onPressed: () async {
                          final repo = ref.read(dataRepositoryProvider);
                          final messenger = ScaffoldMessenger.of(context);
                          await repo.deleteBodyMetric(m.id);
                          messenger.showSnackBar(
                            SnackBar(
                              content: const Text('Entry deleted'),
                              action: SnackBarAction(
                                label: 'Undo',
                                onPressed: () => repo.upsertBodyMetric(m.toCompanion(false)),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _logBodyweight(BuildContext context, String unit) async {
    final tc = TextEditingController();
    final val = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Log Bodyweight ($unit)'),
        content: TextField(
          controller: tc,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(suffixText: unit),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(double.tryParse(tc.text.trim())),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (val == null || val <= 0) return;
    final kg = WorkoutLogic.displayToKg(val, unit);
    if (kg == null) return;
    await ref.read(dataRepositoryProvider).upsertBodyMetric(
          BodyMetricsCompanion.insert(
            id: 'bw_${_uuid.v4().substring(0, 8)}',
            date: formatIsoDate(DateTime.now()),
            weightKg: kg,
          ),
        );
  }
}
