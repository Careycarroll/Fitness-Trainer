import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../../../data/db/app_database.dart';
import '../../../engine/workout_logic.dart';
import '../../../providers/app_providers.dart';
import '../../../providers/feature_providers.dart';
import '../../../providers/home_widget_provider.dart';
import '../../../providers/session_providers.dart';
import '../../../providers/settings_provider.dart';

const _uuid = Uuid();

/// Fast 1-tap bodyweight weigh-in dialog (shared by Home-Screen Widgets & UI).
Future<bool> showBodyweightCheckInDialog(
  BuildContext context,
  WidgetRef ref, {
  String? isoDate,
}) async {
  final unit = ref.read(appPreferencesProvider).weightUnit;
  final metrics =
      ref.read(bodyMetricsProvider).valueOrNull ?? const <BodyMetric>[];
  final sorted = List<BodyMetric>.from(metrics)
    ..sort((a, b) => a.date.compareTo(b.date));
  final lastDisp = sorted.isNotEmpty
      ? WorkoutLogic.kgToDisplay(sorted.last.weightKg, unit)
      : null;

  final ctrl = TextEditingController(
    text: lastDisp != null ? lastDisp.toStringAsFixed(1) : '',
  );
  if (ctrl.text.isNotEmpty) {
    ctrl.selection = TextSelection(
      baseOffset: 0,
      extentOffset: ctrl.text.length,
    );
  }

  void bump(double delta) {
    final cur = double.tryParse(ctrl.text.trim()) ?? lastDisp ?? 0.0;
    final next = (cur + delta).clamp(1.0, 999.0);
    ctrl.text = next.toStringAsFixed(1);
    ctrl.selection = TextSelection.collapsed(offset: ctrl.text.length);
  }

  final val = await showDialog<double>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text('Log Bodyweight ($unit)'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: ctrl,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              labelText: 'Weight',
              suffixText: unit,
              border: const OutlineInputBorder(),
            ),
            onSubmitted: (raw) => Navigator.of(ctx).pop(double.tryParse(raw.trim())),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            alignment: WrapAlignment.center,
            children: [
              for (final d in const [-0.5, -0.2, 0.2, 0.5])
                ActionChip(
                  visualDensity: VisualDensity.compact,
                  label: Text('${d > 0 ? '+' : ''}${d.toStringAsFixed(1)}'),
                  onPressed: () => bump(d),
                ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () =>
              Navigator.of(ctx).pop(double.tryParse(ctrl.text.trim())),
          child: const Text('Save'),
        ),
      ],
    ),
  );

  if (val == null || val <= 0) return false;
  final kg = WorkoutLogic.displayToKg(val, unit);
  if (kg == null) return false;
  final dateStr = isoDate ?? formatIsoDate(DateTime.now());
  await ref.read(dataRepositoryProvider).upsertBodyMetric(
        BodyMetricsCompanion.insert(
          id: 'bw_${_uuid.v4().substring(0, 8)}',
          date: dateStr,
          weightKg: kg,
        ),
      );
  await ref.read(homeWidgetSyncCoordinatorProvider).flushNow();
  if (context.mounted) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Logged bodyweight: ${val.toStringAsFixed(1)} $unit'),
      ),
    );
  }
  return true;
}
