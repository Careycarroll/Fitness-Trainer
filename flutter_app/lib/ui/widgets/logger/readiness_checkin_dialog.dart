import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../engine/readiness_engine.dart';
import '../../../providers/settings_provider.dart';
import '../a11y/status_glyphs.dart';

class ReadinessCheckInResult {
  final ReadinessCheckIn checkIn;
  final ReadinessScalingPlan plan;
  final bool applyScaling;

  const ReadinessCheckInResult({
    required this.checkIn,
    required this.plan,
    required this.applyScaling,
  });
}

Future<ReadinessCheckInResult?> showReadinessCheckInDialog(
  BuildContext context, {
  required String sessionId,
  required String date,
  ReadinessCheckIn? initial,
  bool? showStatusIcons,
}) {
  return showDialog<ReadinessCheckInResult>(
    context: context,
    builder: (ctx) => _ReadinessCheckInDialog(
      sessionId: sessionId,
      date: date,
      initial: initial,
      showStatusIcons: showStatusIcons,
    ),
  );
}

class _ReadinessCheckInDialog extends ConsumerStatefulWidget {
  const _ReadinessCheckInDialog({
    required this.sessionId,
    required this.date,
    this.initial,
    this.showStatusIcons,
  });

  final String sessionId;
  final String date;
  final ReadinessCheckIn? initial;
  final bool? showStatusIcons;

  @override
  ConsumerState<_ReadinessCheckInDialog> createState() =>
      _ReadinessCheckInDialogState();
}

class _ReadinessCheckInDialogState
    extends ConsumerState<_ReadinessCheckInDialog> {
  late int _sleep;
  late int _soreness;
  late int _energy;

  @override
  void initState() {
    super.initState();
    _sleep = widget.initial?.sleep ?? 4;
    _soreness = widget.initial?.soreness ?? 2;
    _energy = widget.initial?.energy ?? 4;
  }

  Color _tierColor(ReadinessTier tier) => switch (tier) {
        ReadinessTier.peak => const Color(0xFF58A6FF),
        ReadinessTier.normal => const Color(0xFF3FB950),
        ReadinessTier.fatigued => const Color(0xFFF4A261),
        ReadinessTier.recovery => const Color(0xFFF85149),
      };

  void _submit(bool applyScaling, ReadinessScalingPlan plan) {
    final checkIn = ReadinessCheckIn(
      sessionId: widget.sessionId,
      date: widget.date,
      sleep: _sleep,
      soreness: _soreness,
      energy: _energy,
      score: plan.score,
      tier: plan.tier,
      scalingApplied: applyScaling,
      recordedAt: DateTime.now().toUtc().toIso8601String(),
    );
    Navigator.of(context).pop(
      ReadinessCheckInResult(
        checkIn: checkIn,
        plan: plan,
        applyScaling: applyScaling,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final plan = ReadinessEngine.evaluate(
      sleep: _sleep,
      soreness: _soreness,
      energy: _energy,
    );
    final tierColor = _tierColor(plan.tier);
    final bool showIcons = widget.showStatusIcons ??
        ref.watch<bool>(
          appPreferencesProvider.select((p) => p.colorblindStatusIconsEnabled),
        );

    return Dialog(
      insetPadding: const EdgeInsets.all(20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Pre-Workout Readiness',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: tierColor.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: tierColor.withValues(alpha: 0.6)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (showIcons) ...[
                          Icon(
                            readinessTierIcon(plan.tier),
                            size: 14,
                            color: tierColor,
                          ),
                          const SizedBox(width: 4),
                        ],
                        Text(
                          '${plan.score} · ${plan.label}',
                          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                                color: tierColor,
                                fontWeight: FontWeight.bold,
                              ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              _RatingRow(
                label: 'Sleep',
                lowHint: '1 (Poor)',
                highHint: '5 (Great)',
                value: _sleep,
                accent: tierColor,
                onChanged: (v) => setState(() => _sleep = v),
              ),
              const SizedBox(height: 12),
              _RatingRow(
                label: 'Soreness',
                lowHint: '1 (Fresh)',
                highHint: '5 (Very Sore)',
                value: _soreness,
                accent: tierColor,
                onChanged: (v) => setState(() => _soreness = v),
              ),
              const SizedBox(height: 12),
              _RatingRow(
                label: 'Energy',
                lowHint: '1 (Drained)',
                highHint: '5 (Charged)',
                value: _energy,
                accent: tierColor,
                onChanged: (v) => setState(() => _energy = v),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: tierColor.withValues(alpha: 0.45)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Recommended Scaling',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      plan.summary,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: tierColor,
                          ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.end,
                spacing: 8,
                runSpacing: 8,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('Skip'),
                  ),
                  if (plan.hasAdjustment)
                    OutlinedButton(
                      onPressed: () => _submit(false, plan),
                      child: const Text('Log Only'),
                    ),
                  FilledButton(
                    onPressed: () => _submit(plan.hasAdjustment, plan),
                    child: Text(plan.hasAdjustment ? 'Apply & Start' : 'Start Workout'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RatingRow extends StatelessWidget {
  const _RatingRow({
    required this.label,
    required this.lowHint,
    required this.highHint,
    required this.value,
    required this.accent,
    required this.onChanged,
  });

  final String label;
  final String lowHint;
  final String highHint;
  final int value;
  final Color accent;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
            const Spacer(),
            Text(
              '$lowHint · $highHint',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (var i = 1; i <= 5; i++) ...[
              if (i > 1) const SizedBox(width: 6),
              Expanded(
                child: ChoiceChip(
                  label: Center(child: Text('$i')),
                  selected: value == i,
                  selectedColor: accent.withValues(alpha: 0.25),
                  showCheckmark: false,
                  onSelected: (_) => onChanged(i),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}
