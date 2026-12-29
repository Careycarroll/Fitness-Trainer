import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../engine/coaching_engine.dart';
import '../../../providers/coaching_provider.dart';
import '../../../providers/settings_provider.dart';

/// Weekly Consistency Ring + 8-week adherent-week trail (`#268`).
class WeeklyConsistencyCard extends ConsumerWidget {
  const WeeklyConsistencyCard({super.key, this.summaryOverride});

  final ConsistencySummary? summaryOverride;

  Future<void> _pickTarget(BuildContext context, WidgetRef ref, int current) async {
    final chosen = await showDialog<int>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Weekly Workout Target'),
        children: [
          for (var d = 1; d <= 7; d++)
            SimpleDialogOption(
              onPressed: () => Navigator.of(ctx).pop(d),
              child: Row(
                children: [
                  Expanded(child: Text('$d workout${d == 1 ? '' : 's'} / week')),
                  if (d == current) const Icon(Icons.check, size: 18),
                ],
              ),
            ),
        ],
      ),
    );
    if (chosen != null) {
      await ref.read(appPreferencesProvider.notifier).setWeeklyDaysTarget(chosen);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ConsistencySummary summary =
        summaryOverride ?? ref.watch<ConsistencySummary>(weeklyConsistencyProvider);
    final scheme = Theme.of(context).colorScheme;
    final hitTarget = summary.thisWeekCompleted >= summary.weeklyTarget;
    final ringColor = hitTarget ? const Color(0xFF3FB950) : scheme.primary;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            SizedBox(
              width: 68,
              height: 68,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  SizedBox(
                    width: 68,
                    height: 68,
                    child: CircularProgressIndicator(
                      value: summary.thisWeekProgress,
                      strokeWidth: 7,
                      color: ringColor,
                      backgroundColor: scheme.surfaceContainerHighest,
                      strokeCap: StrokeCap.round,
                    ),
                  ),
                  Text(
                    '${summary.thisWeekCompleted}/${summary.weeklyTarget}',
                    style: Theme.of(context).textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: ringColor,
                        ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${summary.adherentWeekStreak} adherent week${summary.adherentWeekStreak == 1 ? '' : 's'}',
                          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.bold,
                              ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      ActionChip(
                        visualDensity: VisualDensity.compact,
                        label: Text('${summary.weeklyTarget}/wk'),
                        onPressed: () => _pickTarget(context, ref, summary.weeklyTarget),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      for (var i = 0; i < summary.last8Weeks.length; i++) ...[
                        if (i > 0) const SizedBox(width: 5),
                        _WeekDot(
                          bucket: summary.last8Weeks[i],
                          isCurrent: i == summary.last8Weeks.length - 1,
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${summary.totalAdherentWeeksLast8} / 8 weeks on target',
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _WeekDot extends StatelessWidget {
  const _WeekDot({required this.bucket, required this.isCurrent});

  final WeekConsistencyBucket bucket;
  final bool isCurrent;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (bucket.isAdherent) {
      return Tooltip(
        message: '${bucket.weekStartIso}: ${bucket.completedCount}/${bucket.targetCount}',
        child: Container(
          width: 16,
          height: 16,
          decoration: const BoxDecoration(
            color: Color(0xFF3FB950),
            shape: BoxShape.circle,
          ),
        ),
      );
    }
    if (isCurrent) {
      return Tooltip(
        message: 'This week: ${bucket.completedCount}/${bucket.targetCount}',
        child: Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: scheme.primary, width: 2.2),
          ),
        ),
      );
    }
    return Tooltip(
      message: '${bucket.weekStartIso}: ${bucket.completedCount}/${bucket.targetCount}',
      child: Container(
        width: 16,
        height: 16,
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHighest,
          shape: BoxShape.circle,
        ),
      ),
    );
  }
}
