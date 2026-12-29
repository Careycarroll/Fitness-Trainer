import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../engine/weekly_digest_engine.dart';
import '../../../engine/workout_logic.dart';
import '../../../providers/ai_providers.dart';
import '../../../providers/settings_provider.dart';
import '../../../providers/weekly_digest_provider.dart';
import '../../../services/ai/ai_models.dart';

/// Compact dashboard card showing the deterministic Weekly Training Digest (`#282`).
class WeeklyDigestCard extends ConsumerWidget {
  const WeeklyDigestCard({super.key});

  String _rangeLabel(WeeklyDigest d) {
    final start = DateTime.tryParse(d.startDateIso);
    final end = DateTime.tryParse(d.endDateIso);
    if (start == null || end == null) return d.weekKey;
    if (start.month == end.month) {
      return '${DateFormat('MMM d').format(start)}–${end.day}';
    }
    return '${DateFormat('MMM d').format(start)}–${DateFormat('MMM d').format(end)}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final digest = ref.watch(latestCompletedWeekDigestProvider);
    final dismissedWeek = ref.watch(dismissedDigestWeekProvider);
    final scheme = Theme.of(context).colorScheme;

    if (dismissedWeek == digest.weekKey) return const SizedBox.shrink();
    if (digest.sessionsCompleted == 0 && digest.nutrition == null) {
      return const SizedBox.shrink();
    }

    final deltaLabel = digest.priorWeekTonnageDeltaPct != null
        ? '${digest.priorWeekTonnageDeltaPct! >= 0 ? '+' : ''}${digest.priorWeekTonnageDeltaPct!.round()}%'
        : '—';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: () => showWeeklyDigestDetailSheet(context, digest),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.summarize_outlined, size: 18, color: scheme.primary),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Weekly Digest · ${_rangeLabel(digest)}',
                        style: Theme.of(context)
                            .textTheme
                            .titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Dismiss digest',
                      visualDensity: VisualDensity.compact,
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () => ref
                          .read(dismissedDigestWeekProvider.notifier)
                          .set(digest.weekKey),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _DigestPill(
                      label: 'Sessions',
                      value: '${digest.sessionsCompleted}/${digest.sessionsTarget}',
                    ),
                    _DigestPill(label: 'Tonnage', value: deltaLabel),
                    _DigestPill(label: 'PRs', value: '${digest.prs.length}'),
                    if (digest.nutrition != null)
                      _DigestPill(
                        label: 'Protein',
                        value: '${digest.nutrition!.avgProteinG}g',
                      )
                    else if (digest.avgReadinessScore != null)
                      _DigestPill(
                        label: 'Readiness',
                        value: '${digest.avgReadinessScore!.round()}',
                      ),
                  ],
                ),
                if (digest.focusBullets.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  for (final b in digest.focusBullets.take(2))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 3),
                      child: Text(
                        '• $b',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DigestPill extends StatelessWidget {
  const _DigestPill({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        '$label: $value',
        style: Theme.of(context)
            .textTheme
            .labelSmall
            ?.copyWith(fontWeight: FontWeight.w600),
      ),
    );
  }
}

Future<void> showWeeklyDigestDetailSheet(
  BuildContext context,
  WeeklyDigest digest,
) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => _WeeklyDigestDetailContent(initialDigest: digest),
  );
}

class _WeeklyDigestDetailContent extends ConsumerStatefulWidget {
  const _WeeklyDigestDetailContent({required this.initialDigest});
  final WeeklyDigest initialDigest;

  @override
  ConsumerState<_WeeklyDigestDetailContent> createState() =>
      _WeeklyDigestDetailContentState();
}

class _WeeklyDigestDetailContentState
    extends ConsumerState<_WeeklyDigestDetailContent> {
  bool _generating = false;
  String? _error;

  Future<void> _generateAi() async {
    setState(() {
      _generating = true;
      _error = null;
    });
    try {
      await generateWeeklyDigestAiSummary(ref, widget.initialDigest);
    } on AiClientException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final digest = ref.watch(latestCompletedWeekDigestProvider);
    final config = ref.watch(byokAiConfigProvider);
    final unit = ref.watch(appPreferencesProvider.select((p) => p.weightUnit));
    final hasAi = config.provider != AiProviderKind.none;
    final scheme = Theme.of(context).colorScheme;
    final activeDigest =
        digest.weekKey == widget.initialDigest.weekKey ? digest : widget.initialDigest;
    final tonnageDisplay = WorkoutLogic.formatNum(
      WorkoutLogic.kgToDisplay(activeDigest.totalTonnageKg, unit),
    );

    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.85,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Weekly Digest · ${activeDigest.weekKey}',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
              Text(
                '${activeDigest.startDateIso} to ${activeDigest.endDateIso} · $tonnageDisplay $unit total tonnage',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 14),
              if (activeDigest.aiNarrative != null &&
                  activeDigest.aiNarrative!.isNotEmpty) ...[
                Card(
                  color: scheme.primaryContainer.withValues(alpha: 0.35),
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(activeDigest.aiNarrative!),
                  ),
                ),
                const SizedBox(height: 10),
              ],
              if (hasAi) ...[
                OutlinedButton.icon(
                  icon: _generating
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.auto_awesome_outlined, size: 18),
                  label: Text(
                    activeDigest.aiNarrative != null
                        ? 'Regenerate AI Coach Summary'
                        : 'Generate AI Coach Summary',
                  ),
                  onPressed: _generating ? null : _generateAi,
                ),
                if (_error != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    _error!,
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: scheme.error),
                  ),
                ],
                const SizedBox(height: 12),
              ],
              if (activeDigest.focusBullets.isNotEmpty) ...[
                Text(
                  'Key Takeaways',
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                for (final b in activeDigest.focusBullets)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text('• $b'),
                  ),
                const SizedBox(height: 12),
              ],
              if (activeDigest.prs.isNotEmpty) ...[
                Text(
                  'Personal Records (${activeDigest.prs.length})',
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                for (final pr in activeDigest.prs)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.star, color: Color(0xFFF0B429), size: 18),
                    title: Text(pr.exerciseName),
                    trailing: Text(
                      '${WorkoutLogic.formatNum(WorkoutLogic.kgToDisplay(pr.weightKg, unit))} $unit × ${pr.reps}',
                    ),
                  ),
                const SizedBox(height: 10),
              ],
              if (activeDigest.muscleAlerts.isNotEmpty) ...[
                Text(
                  'Volume Alerts',
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                for (final alert in activeDigest.muscleAlerts)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      alert.isHigh
                          ? Icons.warning_amber_rounded
                          : Icons.trending_down,
                      color: alert.isHigh
                          ? const Color(0xFFF85149)
                          : const Color(0xFFD29922),
                      size: 18,
                    ),
                    title: Text(alert.muscle.replaceAll('_', ' ')),
                    trailing: Text(
                      alert.isHigh
                          ? '${alert.sets.toStringAsFixed(1)}/${alert.mrv} MRV'
                          : '${alert.sets.toStringAsFixed(1)}/${alert.mev} MEV',
                    ),
                  ),
                const SizedBox(height: 10),
              ],
              if (activeDigest.nutrition != null) ...[
                Text(
                  'Nutrition Summary',
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 4),
                Text(
                  '${activeDigest.nutrition!.daysLogged} day(s) logged · avg ${activeDigest.nutrition!.avgCalories} kcal · ${activeDigest.nutrition!.avgProteinG}g protein'
                  '${activeDigest.nutrition!.proteinAdherencePct != null ? ' (${activeDigest.nutrition!.proteinAdherencePct}% adherence)' : ''}.',
                ),
                if (activeDigest.nutrition!.adaptiveTdeeNote != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      activeDigest.nutrition!.adaptiveTdeeNote!,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
