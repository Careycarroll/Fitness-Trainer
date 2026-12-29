import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../data/db/app_database.dart';
import '../../../engine/workout_logic.dart';
import '../../../providers/app_providers.dart';
import '../../../providers/feature_providers.dart';
import '../../../providers/session_providers.dart';
import '../../../providers/settings_provider.dart';

/// Compact summary header card showing workout count, latest bodyweight, and 1RMs.
class MyProfileHeaderCard extends ConsumerWidget {
  const MyProfileHeaderCard({
    super.key,
    this.compact = false,
  });

  final bool compact;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(profileSummaryProvider);
    final unit = ref.watch(appPreferencesProvider).weightUnit;
    final bwText = summary.latestBodyweightKg != null
        ? '${WorkoutLogic.formatNum(WorkoutLogic.kgToDisplay(summary.latestBodyweightKg, unit))} $unit'
        : '—';

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: EdgeInsets.all(compact ? 12 : 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'My Profile',
                    style: (compact
                            ? Theme.of(context).textTheme.titleSmall
                            : Theme.of(context).textTheme.titleMedium)
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                TextButton.icon(
                  style: compact
                      ? TextButton.styleFrom(
                          visualDensity: VisualDensity.compact,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                        )
                      : null,
                  icon: const Icon(Icons.monitor_weight_outlined, size: 16),
                  label: Text(compact ? 'Log Wt' : 'Log Weight'),
                  onPressed: () => _logWeight(context, ref, unit),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _ProfileStat('Workouts', '${summary.completedWorkoutsCount}', compact: compact),
                _ProfileStat('Bodyweight', bwText, compact: compact),
                _ProfileStat('1RMs', '${summary.known1RmCount}', compact: compact),
              ],
            ),
            if (!compact) ...[
              const SizedBox(height: 8),
              Text(
                'Active Gym: ${summary.activeGymName} (${summary.activeEquipmentCount} items)',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _logWeight(BuildContext context, WidgetRef ref, String unit) async {
    final val = await showDialog<double>(
      context: context,
      builder: (_) => _LogWeightDialog(unit: unit),
    );
    if (val == null || val <= 0) return;
    final kg = WorkoutLogic.displayToKg(val, unit);
    if (kg == null) return;
    await ref.read(dataRepositoryProvider).upsertBodyMetric(
          BodyMetricsCompanion.insert(
            id: 'bw_${const Uuid().v4().substring(0, 8)}',
            date: formatIsoDate(DateTime.now()),
            weightKg: kg,
          ),
        );
  }
}

class _LogWeightDialog extends StatefulWidget {
  const _LogWeightDialog({required this.unit});
  final String unit;

  @override
  State<_LogWeightDialog> createState() => _LogWeightDialogState();
}

class _LogWeightDialogState extends State<_LogWeightDialog> {
  final _tc = TextEditingController();

  @override
  void dispose() {
    _tc.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text('Log Bodyweight (${widget.unit})'),
      content: TextField(
        controller: _tc,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(suffixText: widget.unit),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(double.tryParse(_tc.text.trim())),
          child: const Text('Save'),
        ),
      ],
    );
  }
}

class _ProfileStat extends StatelessWidget {
  const _ProfileStat(this.label, this.value, {required this.compact});

  final String label;
  final String value;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Flexible(
      child: Column(
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: (compact
                      ? Theme.of(context).textTheme.titleSmall
                      : Theme.of(context).textTheme.titleMedium)
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
          ),
          Text(
            label,
            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
