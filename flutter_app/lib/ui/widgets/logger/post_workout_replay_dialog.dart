import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../engine/workout_logic.dart';
import '../../../engine/workout_replay.dart';
import '../../../providers/coaching_provider.dart';

Future<void> showPostWorkoutReplay(
  BuildContext context, {
  required WorkoutReplayData data,
  List<TrainingGoal> achievedGoals = const [],
  VoidCallback? onSaveAsTemplate,
}) {
  final isWide = MediaQuery.sizeOf(context).width >= 700;
  if (isWide) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        insetPadding: const EdgeInsets.all(24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760, maxHeight: 740),
          child: _PostWorkoutReplayContent(
            data: data,
            achievedGoals: achievedGoals,
            onSaveAsTemplate: onSaveAsTemplate,
          ),
        ),
      ),
    );
  }
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
    ),
    builder: (ctx) => ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.92),
      child: _PostWorkoutReplayContent(
        data: data,
        achievedGoals: achievedGoals,
        onSaveAsTemplate: onSaveAsTemplate,
      ),
    ),
  );
}

class _PostWorkoutReplayContent extends StatelessWidget {
  const _PostWorkoutReplayContent({
    required this.data,
    this.achievedGoals = const [],
    this.onSaveAsTemplate,
  });

  final WorkoutReplayData data;
  final List<TrainingGoal> achievedGoals;
  final VoidCallback? onSaveAsTemplate;

  String _formatTonnage(double val) {
    final rounded = val.round().toString();
    final buf = StringBuffer();
    for (var i = 0; i < rounded.length; i++) {
      final posFromEnd = rounded.length - i;
      buf.write(rounded[i]);
      if (posFromEnd > 1 && posFromEnd % 3 == 1) buf.write(',');
    }
    return '$buf ${data.unit}';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hasPrs = data.prs.isNotEmpty;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 1. Hero Header
          Row(
            children: [
              CircleAvatar(
                radius: 22,
                backgroundColor: (hasPrs ? const Color(0xFFF5A623) : const Color(0xFF3FB950))
                    .withValues(alpha: 0.18),
                child: Icon(
                  hasPrs ? Icons.emoji_events : Icons.check_circle,
                  color: hasPrs ? const Color(0xFFF5A623) : const Color(0xFF3FB950),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      data.title,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    Text(
                      [
                        data.date,
                        if (data.location != null && data.location!.trim().isNotEmpty)
                          data.location!.trim(),
                      ].join(' · '),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: scheme.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '🔥 ${data.weeklyCompletedCount} this wk · ${data.currentStreakWeeks}w',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: scheme.onPrimaryContainer,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          if (hasPrs || achievedGoals.isNotEmpty) ...[
            _MilestoneCelebrationCard(
              prCount: data.prs.length,
              achievedGoals: achievedGoals,
              topPr: data.prs.isNotEmpty ? data.prs.first : null,
            ),
            const SizedBox(height: 12),
          ],

          // 2. 4-Tile KPI Strip
          Row(
            children: [
              Expanded(
                child: _KpiTile(
                  label: 'Duration',
                  value: data.durationMinutes != null ? '${data.durationMinutes} min' : '—',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _KpiTile(
                  label: 'Tonnage',
                  value: _formatTonnage(data.totalTonnageDisplay),
                  badge: data.tonnageDeltaPct != null
                      ? '${data.tonnageDeltaPct! >= 0 ? '+' : ''}${data.tonnageDeltaPct!.round()}% vs last'
                      : null,
                  badgePositive: (data.tonnageDeltaPct ?? 0) >= 0,
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _KpiTile(
                  label: 'Effective Sets',
                  value: data.effectiveSets.toStringAsFixed(1),
                  subtitle: '${data.completedSets} total',
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _KpiTile(
                  label: 'PRs',
                  value: hasPrs ? '${data.prs.length} ★' : '0',
                  highlight: hasPrs,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),

          // 3. Body (two-column on wide screens, stacked on compact phones)
          Flexible(
            child: SingleChildScrollView(
              child: LayoutBuilder(
                builder: (ctx, constraints) {
                  final leftCol = Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (hasPrs) ...[
                        _SectionHeader(title: 'Personal Records Hit'),
                        const SizedBox(height: 6),
                        for (final pr in data.prs)
                          Container(
                            margin: const EdgeInsets.only(bottom: 6),
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF5A623).withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: const Color(0xFFF5A623).withValues(alpha: 0.5),
                              ),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.star, size: 16, color: Color(0xFFF5A623)),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    pr.exerciseName,
                                    style: const TextStyle(fontWeight: FontWeight.w600),
                                  ),
                                ),
                                Text(
                                  '${WorkoutLogic.formatNum(pr.weightDisplay)} ${pr.headerLabel} × ${pr.reps}',
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 10),
                      ],
                      if (data.conditioningBlocks.isNotEmpty) ...[
                        _SectionHeader(title: 'Conditioning & Benchmarks'),
                        const SizedBox(height: 6),
                        for (final cb in data.conditioningBlocks)
                          Container(
                            margin: const EdgeInsets.only(bottom: 6),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: (cb.isBenchmarkPr
                                      ? const Color(0xFF3FB950)
                                      : scheme.surfaceContainerHighest)
                                  .withValues(alpha: cb.isBenchmarkPr ? 0.14 : 0.65),
                              borderRadius: BorderRadius.circular(10),
                              border: cb.isBenchmarkPr
                                  ? Border.all(
                                      color: const Color(0xFF3FB950)
                                          .withValues(alpha: 0.5),
                                    )
                                  : null,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  cb.isBenchmarkPr
                                      ? Icons.emoji_events
                                      : Icons.timer_outlined,
                                  size: 16,
                                  color: cb.isBenchmarkPr
                                      ? const Color(0xFF3FB950)
                                      : scheme.primary,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        cb.blockTitle,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        cb.priorBestDisplay != null
                                            ? '${cb.scoreDisplay} · prior ${cb.priorBestDisplay}'
                                            : cb.scoreDisplay,
                                        style: Theme.of(ctx)
                                            .textTheme
                                            .labelSmall
                                            ?.copyWith(
                                              color: scheme.onSurfaceVariant,
                                            ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (cb.deltaLabel != null)
                                  Text(
                                    cb.deltaLabel!,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                      color: cb.isBenchmarkPr
                                          ? const Color(0xFF3FB950)
                                          : scheme.onSurfaceVariant,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        const SizedBox(height: 10),
                      ],
                      if (data.topExercises.isNotEmpty) ...[
                        _SectionHeader(title: 'Top Exercises'),
                        const SizedBox(height: 6),
                        for (final ex in data.topExercises)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    ex.exerciseName,
                                    style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                                          fontWeight: FontWeight.w500,
                                        ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                Text(
                                  '${ex.completedSets}s · ${ex.bestSetSummary}',
                                  style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                                        color: scheme.onSurfaceVariant,
                                      ),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ],
                  );

                  final rightCol = Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _SectionHeader(title: '7-Day Muscle Volume Impact'),
                      const SizedBox(height: 6),
                      if (data.muscleDeltas.isEmpty)
                        Text(
                          'Complete a set to see weekly muscle volume impact.',
                          style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                        )
                      else
                        for (final m in data.muscleDeltas) _MuscleDeltaBar(delta: m),
                    ],
                  );

                  if (constraints.maxWidth >= 680) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: leftCol),
                        const SizedBox(width: 20),
                        Expanded(child: rightCol),
                      ],
                    );
                  }
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      leftCol,
                      const SizedBox(height: 14),
                      rightCol,
                    ],
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 14),

          // 4. Footer Actions
          Row(
            children: [
              OutlinedButton.icon(
                icon: const Icon(Icons.copy, size: 16),
                label: const Text('Copy Summary'),
                onPressed: () async {
                  final md = formatReplayMarkdown(data);
                  await Clipboard.setData(ClipboardData(text: md));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Workout recap copied to clipboard.')),
                    );
                  }
                },
              ),
              if (onSaveAsTemplate != null) ...[
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  icon: const Icon(Icons.bookmark_add_outlined, size: 16),
                  label: const Text('Save Template'),
                  onPressed: () {
                    Navigator.of(context).pop();
                    onSaveAsTemplate!();
                  },
                ),
              ],
              const Spacer(),
              FilledButton(
                onPressed: () => Navigator.of(context).pop(),
                child: const Text('Done'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MilestoneCelebrationCard extends StatelessWidget {
  const _MilestoneCelebrationCard({
    required this.prCount,
    required this.achievedGoals,
    this.topPr,
  });

  final int prCount;
  final List<TrainingGoal> achievedGoals;
  final ReplayPrItem? topPr;

  @override
  Widget build(BuildContext context) {
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final parts = <String>[
      if (prCount > 0) '$prCount PR${prCount == 1 ? '' : 's'}',
      if (achievedGoals.isNotEmpty)
        '${achievedGoals.length} Goal${achievedGoals.length == 1 ? '' : 's'} Hit',
    ];
    final card = Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF5A623).withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: const Color(0xFFF5A623).withValues(alpha: 0.6),
          width: 1.2,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.emoji_events, color: Color(0xFFF5A623), size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'New Milestone Unlocked!',
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFFF5A623),
                          ),
                    ),
                    Text(
                      parts.join(' · '),
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ],
                ),
              ),
              if (topPr != null)
                Text(
                  '${topPr!.exerciseName}: ${WorkoutLogic.formatNum(topPr!.weightDisplay)} ${topPr!.headerLabel} × ${topPr!.reps}',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
            ],
          ),
          if (achievedGoals.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 4,
              children: [
                for (final g in achievedGoals)
                  Chip(
                    visualDensity: VisualDensity.compact,
                    avatar: const Icon(Icons.check_circle, size: 15, color: Color(0xFF3FB950)),
                    label: Text(g.title, style: const TextStyle(fontSize: 12)),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
    if (reduceMotion) return card;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOutBack,
      builder: (_, t, child) => Opacity(
        opacity: t.clamp(0.0, 1.0),
        child: Transform.scale(scale: 0.94 + 0.06 * t, child: child),
      ),
      child: card,
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Text(
      title,
      style: Theme.of(context).textTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.bold,
          ),
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({
    required this.label,
    required this.value,
    this.subtitle,
    this.badge,
    this.badgePositive = true,
    this.highlight = false,
  });

  final String label;
  final String value;
  final String? subtitle;
  final String? badge;
  final bool badgePositive;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final borderColor = highlight ? const Color(0xFFF5A623) : scheme.outlineVariant;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: highlight
            ? const Color(0xFFF5A623).withValues(alpha: 0.12)
            : scheme.surfaceContainerHighest.withValues(alpha: 0.55),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: highlight ? const Color(0xFFF5A623) : null,
                ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (subtitle != null)
            Text(
              subtitle!,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
          if (badge != null)
            Text(
              badge!,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: badgePositive ? const Color(0xFF3FB950) : const Color(0xFFF4A261),
                    fontWeight: FontWeight.w600,
                  ),
            ),
        ],
      ),
    );
  }
}

class _MuscleDeltaBar extends StatelessWidget {
  const _MuscleDeltaBar({required this.delta});

  final ReplayMuscleDelta delta;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final maxScale = (delta.mrv > 0 ? delta.mrv.toDouble() : 20.0);
    final beforeFrac = (delta.weeklyTotalBefore / maxScale).clamp(0.0, 1.0);
    final addedFrac = (delta.addedEffectiveSets / maxScale).clamp(0.0, 1.0 - beforeFrac);
    final statusColor = delta.weeklyTotalAfter > delta.mrv
        ? const Color(0xFFF85149)
        : (delta.weeklyTotalAfter >= delta.mav
            ? const Color(0xFFF4A261)
            : (delta.weeklyTotalAfter >= delta.mev
                ? const Color(0xFF3FB950)
                : const Color(0xFF58A6FF)));

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  delta.muscle.replaceAll('_', ' '),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ),
              Text(
                '+${delta.addedEffectiveSets.toStringAsFixed(1)} sets '
                '(${delta.weeklyTotalAfter.toStringAsFixed(1)}/${delta.mrv})',
                style: Theme.of(context).textTheme.labelSmall?.copyWith(
                      color: statusColor,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: SizedBox(
              height: 8,
              child: Stack(
                children: [
                  Container(color: scheme.surfaceContainerHighest),
                  FractionallySizedBox(
                    widthFactor: beforeFrac + addedFrac,
                    child: Container(color: statusColor),
                  ),
                  FractionallySizedBox(
                    widthFactor: beforeFrac,
                    child: Container(color: scheme.outline.withValues(alpha: 0.45)),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
