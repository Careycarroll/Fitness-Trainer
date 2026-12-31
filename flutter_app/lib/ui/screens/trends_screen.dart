import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../data/assets/exercise_def.dart';
import '../../data/db/app_database.dart';
import '../../data/repositories/data_repository.dart';
import '../../engine/adaptive_tdee_engine.dart';
import '../../engine/fatigue_budget_engine.dart';
import '../../engine/trend_models.dart';
import '../../engine/trends_analytics.dart';
import '../../engine/workout_logic.dart';
import '../../providers/app_providers.dart';
import '../../providers/coaching_provider.dart';
import '../../providers/engine_providers.dart';
import '../../providers/feature_providers.dart';
import '../../providers/progression_provider.dart';
import '../../providers/session_providers.dart';
import '../../providers/settings_provider.dart';
import '../../providers/trends_provider.dart';
import '../theme/layout_breakpoints.dart';
import '../widgets/common/action_snackbar.dart';
import '../widgets/a11y/status_glyphs.dart';
import '../widgets/anatomy/anatomical_muscle_map.dart';
import '../widgets/dashboard/goals_and_reports_sheet.dart';
import '../widgets/trends/distribution_charts.dart';
import '../widgets/trends/series_charts.dart';
import '../widgets/trends/trend_editor_sheets.dart';

const _uuid = Uuid();

class _WeeklyMuscleMapCard extends ConsumerStatefulWidget {
  const _WeeklyMuscleMapCard({
    required this.allSets,
    required this.exercises,
    required this.engineLandmarks,
  });

  final List<CompletedSetWithDate> allSets;
  final Map<String, ExerciseDef> exercises;
  final Map<String, dynamic> engineLandmarks;

  @override
  ConsumerState<_WeeklyMuscleMapCard> createState() => _WeeklyMuscleMapCardState();
}

class _WeeklyMuscleMapCardState extends ConsumerState<_WeeklyMuscleMapCard> {
  String? _selectedMuscle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final userLandmarks = ref.watch(volumeLandmarksProvider);
    final showStatusIcons = ref.watch(
      appPreferencesProvider.select((p) => p.colorblindStatusIconsEnabled),
    );
    final weeklySets = computeRolling7DayMuscleSets(widget.allSets, widget.exercises);

    ({int mev, int mav, int mrv}) landmarksFor(String m) {
      final u = userLandmarks[m];
      if (u != null) return (mev: u.mev, mav: u.mav, mrv: u.mrv);
      final e = widget.engineLandmarks[m];
      if (e != null) return (mev: e.mev as int, mav: e.mav as int, mrv: e.mrv as int);
      return (mev: 8, mav: 14, mrv: 20);
    }

    final muscleColors = <String, Color>{};
    for (final m in kCanonicalMuscleTokens) {
      final sets = weeklySets[m] ?? 0.0;
      if (sets <= 0) {
        muscleColors[m] = scheme.surfaceContainerHighest;
        continue;
      }
      final lm = landmarksFor(m);
      if (sets > lm.mrv) {
        muscleColors[m] = const Color(0xFFF85149);
      } else if (sets >= lm.mav) {
        muscleColors[m] = const Color(0xFFF4A261);
      } else if (sets >= lm.mev) {
        muscleColors[m] = const Color(0xFF3FB950);
      } else {
        muscleColors[m] = const Color(0xFF58A6FF);
      }
    }

    final sel = _selectedMuscle;
    final selSets = sel != null ? (weeklySets[sel] ?? 0.0) : 0.0;
    final selLm = sel != null ? landmarksFor(sel) : null;
    final selExercises = sel == null
        ? const <String>[]
        : widget.allSets
            .where((item) {
              final ex = widget.exercises[item.set.exerciseId];
              return ex != null &&
                  (ex.primaryMuscles.contains(sel) ||
                      ex.secondaryMuscles.contains(sel));
            })
            .map((item) => widget.exercises[item.set.exerciseId]!.name)
            .toSet()
            .take(4)
            .toList();

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '7-Day Muscle Volume Map (tap a muscle)',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const SizedBox(height: 10),
            Center(
              child: AnatomicalMuscleMap(
                muscleColors: muscleColors,
                selectedMuscle: _selectedMuscle,
                onSelectMuscle: (m) => setState(() => _selectedMuscle = m),
                height: 230,
              ),
            ),
            if (sel != null && selLm != null) ...[
              const SizedBox(height: 10),
              () {
                final LiveMrvZone zone;
                final Color zoneColor;
                final String zoneLabel;
                if (selSets > selLm.mrv) {
                  zone = LiveMrvZone.overMrv;
                  zoneColor = const Color(0xFFF85149);
                  zoneLabel = 'Over MRV';
                } else if (selSets >= selLm.mav) {
                  zone = LiveMrvZone.nearMrv;
                  zoneColor = const Color(0xFFF4A261);
                  zoneLabel = 'MAV–MRV';
                } else if (selSets >= selLm.mev) {
                  zone = LiveMrvZone.productive;
                  zoneColor = const Color(0xFF3FB950);
                  zoneLabel = 'Productive';
                } else {
                  zone = LiveMrvZone.belowMev;
                  zoneColor = const Color(0xFF58A6FF);
                  zoneLabel = 'Below MEV';
                }
                return Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (showStatusIcons) ...[
                            Icon(mrvZoneIcon(zone), size: 15, color: zoneColor),
                            const SizedBox(width: 5),
                          ],
                          Expanded(
                            child: Text(
                              '${sel.replaceAll('_', ' ').toUpperCase()} · '
                              '${selSets.toStringAsFixed(1)} effective sets '
                              '(MEV ${selLm.mev} / MAV ${selLm.mav} / MRV ${selLm.mrv})',
                              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                    fontWeight: FontWeight.bold,
                                  ),
                            ),
                          ),
                          if (showStatusIcons)
                            Text(
                              zoneLabel,
                              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: zoneColor,
                                    fontWeight: FontWeight.w700,
                                  ),
                            ),
                        ],
                      ),
                      if (selExercises.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Recent: ${selExercises.join(', ')}',
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                        ),
                      ],
                    ],
                  ),
                );
              }(),
            ],
          ],
        ),
      ),
    );
  }
}

class TrendsScreen extends ConsumerWidget {
  const TrendsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final layout = ref.watch(trendsLayoutProvider);
    final layoutNotifier = ref.read(trendsLayoutProvider.notifier);
    final allSets = ref.watch(completedSetsWithDateProvider).valueOrNull ?? const <CompletedSetWithDate>[];
    final exercises = ref.watch(exercisesProvider).valueOrNull ?? const {};
    final defs = ref.watch(engineDefsProvider).valueOrNull;
    final bodyMetrics = ref.watch(bodyMetricsProvider).valueOrNull ?? const <BodyMetric>[];
    final recentMeals = ref.watch(recentMealsProvider).valueOrNull ?? const <MealLog>[];
    final prefs = ref.watch(appPreferencesProvider);
    final unit = prefs.weightUnit;
    final scheme = Theme.of(context).colorScheme;

    final filtered = TrendsAnalytics.filterByDays(allSets, days: layout.timeframe.days);
    final weeks = layout.timeframe.days != null ? layout.timeframe.days! / 7.0 : 8.0;
    final rings = TrendsAnalytics.computeMuscleRings(
      sets: filtered,
      exercises: exercises,
      landmarks: defs?.landmarks ?? const {},
      weeks: weeks,
    );
    final weekDots = TrendsAnalytics.currentWeekActivity(allSets);

    final known1Rm = <String, double>{};
    for (final e in allSets) {
      final w = e.set.weightKg ?? 0;
      final r = e.set.reps ?? 0;
      if (w > 0 && r > 0) {
        final est = WorkoutLogic.estimate1RmKg(w, r, rir: e.set.rir);
        if (est > (known1Rm[e.set.exerciseId] ?? 0)) known1Rm[e.set.exerciseId] = est;
      }
    }

    final width = MediaQuery.sizeOf(context).width;
    final isWide = width >= 840;
    final isExtraWide = width >= 1120;

    final presetCard = Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: Row(
          children: [
            IconButton(
              tooltip: 'Previous Dashboard',
              icon: const Icon(Icons.chevron_left),
              onPressed: () => layoutNotifier.cyclePreset(-1),
            ),
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => showTrendPresetsSheet(
                  context,
                  customPresets: layout.customPresets,
                  onApplyPreset: layoutNotifier.applyPreset,
                  onSaveCustomPreset: layoutNotifier.saveCustomPreset,
                  onDeleteCustomPreset: layoutNotifier.deleteCustomPreset,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        layout.activePresetName,
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        layout.activePresetIndex >= 0
                            ? '${layout.activePresetIndex + 1} / ${layout.allPresets.length}'
                            : 'Custom · ${layout.cards.length} cards',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            IconButton(
              tooltip: 'Next Dashboard',
              icon: const Icon(Icons.chevron_right),
              onPressed: () => layoutNotifier.cyclePreset(1),
            ),
          ],
        ),
      ),
    );

    final timeframeBar = SegmentedButton<TrendTimeframe>(
      segments: [
        for (final tf in TrendTimeframe.values)
          ButtonSegment(value: tf, label: Text(tf.label)),
      ],
      selected: {layout.timeframe},
      onSelectionChanged: (s) => layoutNotifier.setTimeframe(s.first),
    );

    final weekActivityCard = Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            for (var i = 0; i < 7; i++)
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    const ['M', 'T', 'W', 'T', 'F', 'S', 'S'][i],
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                  const SizedBox(height: 4),
                  CircleAvatar(
                    radius: 9,
                    backgroundColor: weekDots[i]
                        ? const Color(0xFF3FB950)
                        : scheme.surfaceContainerHighest,
                  ),
                ],
              ),
          ],
        ),
      ),
    );

    Widget buildTrendCard(TrendCardConfig card) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _cardTitle(card, exercises),
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (card.type == TrendCardType.measurement)
                    TextButton.icon(
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('Log Weight'),
                      onPressed: () => _logBodyweight(context, ref, unit),
                    ),
                  IconButton(
                    tooltip: 'Edit',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.edit_outlined, size: 18),
                    onPressed: () async {
                      final updated = await showEditTrendCardSheet(
                        context,
                        existing: card,
                        exercises: exercises,
                      );
                      if (updated != null) await layoutNotifier.updateCard(updated);
                    },
                  ),
                  IconButton(
                    tooltip: 'Remove',
                    visualDensity: VisualDensity.compact,
                    icon: const Icon(Icons.delete_outline, size: 18),
                    onPressed: () async {
                      final messenger = ScaffoldMessenger.of(context);
                      final removed = await layoutNotifier.removeCard(card.id);
                      if (removed != null) {
                        showActionSnackBar(
                          messenger,
                          message: 'Card removed',
                          actionLabel: 'Undo',
                          onAction: () => layoutNotifier.addCard(removed),
                        );
                      }
                    },
                  ),
                ],
              ),
              const SizedBox(height: 8),
              _buildChartBody(
                card,
                filtered,
                rings,
                bodyMetrics,
                recentMeals,
                exercises,
                known1Rm,
                unit,
                showStatusIcons: prefs.colorblindStatusIconsEnabled,
                showLabels: card.showLabels ?? layout.showChartLabels,
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: LayoutBreakpoints.appBarHeight(context),
        title: const Text('Trends'),
        actions: [
          IconButton(
            tooltip: 'Show/Hide Chart Labels',
            icon: Icon(layout.showChartLabels ? Icons.label : Icons.label_outline),
            onPressed: layoutNotifier.toggleShowChartLabels,
          ),
          IconButton(
            tooltip: 'Presets',
            icon: const Icon(Icons.dashboard_customize_outlined),
            onPressed: () => showTrendPresetsSheet(
              context,
              customPresets: layout.customPresets,
              onApplyPreset: layoutNotifier.applyPreset,
              onSaveCustomPreset: layoutNotifier.saveCustomPreset,
              onDeleteCustomPreset: layoutNotifier.deleteCustomPreset,
            ),
          ),
          IconButton(
            tooltip: 'Add Card',
            icon: const Icon(Icons.add_chart),
            onPressed: () async {
              final card = await showAddTrendCardSheet(context, exercises: exercises);
              if (card != null) await layoutNotifier.addCard(card);
            },
          ),
        ],
      ),
      body: ListView(
        padding: EdgeInsets.all(isWide ? 16 : 14),
        children: [
          if (isExtraWide)
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(flex: 4, child: presetCard),
                const SizedBox(width: 12),
                timeframeBar,
                const SizedBox(width: 12),
                Expanded(flex: 4, child: weekActivityCard),
              ],
            )
          else if (isWide) ...[
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(child: presetCard),
                const SizedBox(width: 12),
                Expanded(child: weekActivityCard),
              ],
            ),
            const SizedBox(height: 10),
            Align(alignment: Alignment.centerLeft, child: timeframeBar),
          ] else ...[
            presetCard,
            const SizedBox(height: 10),
            timeframeBar,
            const SizedBox(height: 12),
            weekActivityCard,
          ],
          const SizedBox(height: 12),
          Consumer(
            builder: (ctx, ref, _) {
              final goals = ref.watch(trainingGoalsProvider);
              final reports = ref.watch(mesocycleReportsProvider);
              final activeGoals = goals.where((g) => !g.isAchieved).length;
              return Card(
                child: ListTile(
                  leading: Icon(Icons.flag_outlined, color: scheme.primary),
                  title: const Text('Goals & Mesocycle Reports'),
                  subtitle: Text(
                    '$activeGoals active goal${activeGoals == 1 ? '' : 's'} · '
                    '${reports.length} archived report${reports.length == 1 ? '' : 's'}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => showGoalsAndReportsSheet(ctx),
                ),
              );
            },
          ),
          const SizedBox(height: 12),
          _WeeklyMuscleMapCard(
            allSets: allSets,
            exercises: exercises,
            engineLandmarks: defs?.landmarks ?? const {},
          ),
          const SizedBox(height: 12),
          if (isWide)
            for (var i = 0; i < layout.cards.length; i += 2)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: buildTrendCard(layout.cards[i])),
                    const SizedBox(width: 12),
                    Expanded(
                      child: i + 1 < layout.cards.length
                          ? buildTrendCard(layout.cards[i + 1])
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              )
          else
            for (final card in layout.cards)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: buildTrendCard(card),
              ),
        ],
      ),
    );
  }

  String _cardTitle(TrendCardConfig card, Map<String, dynamic> exercises) {
    final style = card.resolvedStyle.replaceAll('_', ' ');
    if (card.type == TrendCardType.exercise) {
      if (card.resolvedStyle == 'sparklines') {
        return 'Top Lifts · e1RM (sparklines)';
      }
      if (card.resolvedStyle == 'dumbbell') {
        return 'Top Lifts · e1RM Progress';
      }
      return '${exercises[card.exerciseId]?.name ?? card.exerciseId} · ${card.metric} ($style)';
    }
    return switch (card.type) {
      TrendCardType.muscle => 'Muscles · $style',
      TrendCardType.measurement => 'Bodyweight · $style',
      TrendCardType.nutrition => 'Nutrition · ${card.metric.replaceAll('_', ' ')} ($style)',
      TrendCardType.training => 'Training · ${card.metric.replaceAll('_', ' ')} ($style)',
      TrendCardType.exercise => '',
    };
  }

  Widget _buildChartBody(
    TrendCardConfig card,
    List<CompletedSetWithDate> sets,
    List<MuscleRingData> rings,
    List<BodyMetric> bodyMetrics,
    List<MealLog> recentMeals,
    Map<String, dynamic> exercises,
    Map<String, double> known1Rm,
    String unit, {
    bool showStatusIcons = false,
    bool showLabels = false,
  }) {
    final style = card.resolvedStyle;

    if (card.type == TrendCardType.muscle) {
      return switch (style) {
        'bars' => MuscleHorizontalBarsChart(rings: rings),
        'radar' => MuscleRadarChart(rings: rings),
        'bullet' => MuscleBulletChart(rings: rings),
        'rose' => NightingaleRoseChart(rings: rings, showLabels: showLabels),
        'pareto' => ParetoChart(rings: rings, showLabels: showLabels),
        'donut' => TrendDonutChart(
            data: {for (final r in rings) r.muscle: r.weeklySets},
            showLabels: showLabels,
          ),
        _ => MuscleRingsGridChart(rings: rings, showStatusIcons: showStatusIcons),
      };
    }

    if (card.type == TrendCardType.measurement) {
      final pts = bodyMetrics
          .map((m) => TrendPoint(m.date, WorkoutLogic.kgToDisplay(m.weightKg, unit)))
          .toList();
      return switch (style) {
        'area' => TrendLineChart(
            points: pts,
            fillArea: true,
            color: const Color(0xFF3FB950),
            unit: unit,
            showLabels: showLabels,
          ),
        'bar' => TrendBarChart(
            points: pts,
            color: const Color(0xFF3FB950),
            unit: unit,
            showLabels: showLabels,
          ),
        _ => TrendLineChart(
            points: pts,
            color: const Color(0xFF3FB950),
            unit: unit,
            showLabels: showLabels,
          ),
      };
    }

    if (card.type == TrendCardType.nutrition) {
      final byDate = <String, ({int cal, int p, int c, int f})>{};
      for (final m in recentMeals) {
        final prev = byDate[m.date] ?? (cal: 0, p: 0, c: 0, f: 0);
        byDate[m.date] = (
          cal: prev.cal + m.calories,
          p: prev.p + m.proteinG,
          c: prev.c + m.carbsG,
          f: prev.f + m.fatG,
        );
      }
      final days = byDate.entries
          .map(
            (e) => DailyNutritionEntry(
              date: e.key,
              calories: e.value.cal,
              proteinG: e.value.p,
              carbsG: e.value.c,
              fatG: e.value.f,
            ),
          )
          .toList();
      final weighIns = bodyMetrics
          .map((b) => WeighInEntry(date: b.date, weightKg: b.weightKg))
          .toList();
      final pts = TrendsAnalytics.computeDailyNutritionSeries(
        days: days,
        weighIns: weighIns,
        metric: card.metric,
      );
      final nutUnit = switch (card.metric) {
        'protein' => 'g',
        'macro_adherence' => '%',
        _ => 'kcal',
      };
      const color = Color(0xFFF0B429);
      return switch (style) {
        'area' => TrendLineChart(
            points: pts,
            fillArea: true,
            color: color,
            unit: nutUnit,
            showLabels: showLabels,
          ),
        'bar' => TrendBarChart(
            points: pts,
            color: color,
            unit: nutUnit,
            showLabels: showLabels,
          ),
        _ => TrendLineChart(
            points: pts,
            color: color,
            unit: nutUnit,
            showLabels: showLabels,
          ),
      };
    }

    if (card.type == TrendCardType.training) {
      if (style == 'heatmap') {
        return ConsistencyHeatmapChart(counts: TrendsAnalytics.computeHeatmapCounts(sets));
      }
      if (style == 'histogram') {
        return TrendIntensityHistogram(
          buckets: TrendsAnalytics.computeIntensityHistogram(sets, known1Rm),
          showLabels: showLabels,
        );
      }
      if (style == 'stacked') {
        return TrendStackedBarChart(
          buckets: TrendsAnalytics.computeWeeklyRirStacked(sets),
          showLabels: showLabels,
        );
      }
      if (style == 'waffle') {
        return TrendWaffleChart(
          data: TrendsAnalytics.computeRepRangeDistribution(sets),
          showLabels: showLabels,
        );
      }
      if (style == 'donut') {
        final data = card.metric == 'rir_zones'
            ? TrendsAnalytics.computeRirZoneDistribution(sets)
            : TrendsAnalytics.computeRepRangeDistribution(sets);
        return TrendDonutChart(data: data, showLabels: showLabels);
      }
      final isTonnage = card.metric == 'tonnage';
      final pts = isTonnage
          ? TrendsAnalytics.computeWeeklyTonnage(sets, unit, catalog: exercises.cast<String, ExerciseDef>())
          : TrendsAnalytics.computeWeeklyWorkouts(sets);
      final trainUnit = isTonnage ? unit : 'wk';
      return switch (style) {
        'line' => TrendLineChart(points: pts, unit: trainUnit, showLabels: showLabels),
        'area' => TrendLineChart(points: pts, fillArea: true, unit: trainUnit, showLabels: showLabels),
        'lollipop' => TrendLollipopChart(points: pts, unit: trainUnit, showLabels: showLabels),
        _ => TrendBarChart(points: pts, unit: trainUnit, showLabels: showLabels),
      };
    }

    // Exercise cards
    final pts = TrendsAnalytics.computeExerciseSeries(
      sets,
      card.exerciseId,
      card.metric,
      unit,
      catalog: exercises.cast<String, ExerciseDef>(),
    );
    final typedEx = exercises.cast<String, dynamic>();
    final exUnit = switch (card.metric) {
      'reps' => 'reps',
      'rir' => 'RIR',
      _ => unit,
    };
    return switch (style) {
      'area' => TrendLineChart(points: pts, fillArea: true, unit: exUnit, showLabels: showLabels),
      'bar' => TrendBarChart(points: pts, unit: exUnit, showLabels: showLabels),
      'lollipop' => TrendLollipopChart(points: pts, unit: exUnit, showLabels: showLabels),
      'waterfall' => TrendWaterfallChart(points: pts, unit: exUnit, showLabels: showLabels),
      'combo' => TrendComboChart(
          primary: pts,
          overlay: TrendsAnalytics.computeExerciseSeries(
            sets,
            card.exerciseId,
            card.overlayMetric ?? 'volume',
            unit,
            catalog: exercises.cast<String, ExerciseDef>(),
          ),
          unit: exUnit,
          showLabels: showLabels,
        ),
      'scatter' => TrendScatterChart(points: pts, unit: exUnit, showLabels: showLabels),
      'box' => TrendBoxRangeChart(
          points: TrendsAnalytics.computeBoxRangeBySession(sets, card.exerciseId, unit),
          unit: exUnit,
          showLabels: showLabels,
        ),
      'bubble' => TrendBubbleChart(
          points: TrendsAnalytics.computeBubblePoints(sets, card.exerciseId, unit),
          unit: exUnit,
          showLabels: showLabels,
        ),
      'corr_matrix' => CorrelationMatrixChart(
          matrix: TrendsAnalytics.computeCorrelationMatrix(sets, card.exerciseId, unit),
        ),
      'sparklines' => SparklineTableChart(
          entries: TrendsAnalytics.computeTopLiftSparklines(sets, Map.from(typedEx), unit),
          unit: unit,
        ),
      'dumbbell' => DumbbellSlopeChart(
          entries: TrendsAnalytics.computeDumbbellSlopes(sets, Map.from(typedEx), unit),
          unit: unit,
          showLabels: showLabels,
        ),
      _ => TrendLineChart(points: pts, unit: exUnit, showLabels: showLabels),
    };
  }

  Future<void> _logBodyweight(BuildContext context, WidgetRef ref, String unit) async {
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
