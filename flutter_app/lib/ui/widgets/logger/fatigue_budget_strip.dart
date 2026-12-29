import 'package:flutter/material.dart';

import '../../../engine/fatigue_budget_engine.dart';
import '../a11y/status_glyphs.dart';

String _formatShort(double v) =>
    v % 1.0 == 0.0 ? v.toInt().toString() : v.toStringAsFixed(1);

String _muscleLabel(String muscle) => muscle
    .split('_')
    .map((p) => p.isEmpty ? p : '${p[0].toUpperCase()}${p.substring(1)}')
    .join(' ');

Color fatigueZoneColor(FatigueZone zone, ColorScheme scheme) => switch (zone) {
      FatigueZone.fresh => const Color(0xFF3FB950),
      FatigueZone.productive => scheme.primary,
      FatigueZone.nearCap => const Color(0xFFD29922),
      FatigueZone.overBudget => scheme.error,
    };

String fatigueZoneLabel(FatigueZone zone) => switch (zone) {
      FatigueZone.fresh => 'Fresh',
      FatigueZone.productive => 'Productive',
      FatigueZone.nearCap => 'Near Cap',
      FatigueZone.overBudget => 'Over Budget',
    };

Color mrvZoneColor(LiveMrvZone zone, ColorScheme scheme) => switch (zone) {
      LiveMrvZone.belowMev => scheme.primary,
      LiveMrvZone.productive => const Color(0xFF3FB950),
      LiveMrvZone.nearMrv => const Color(0xFFD29922),
      LiveMrvZone.overMrv => scheme.error,
    };

String mrvZoneLabel(LiveMuscleMrvStatus m) {
  if (m.currentZone == LiveMrvZone.overMrv) return 'Over MRV';
  if (m.willExceedMrv) return 'Will Exceed MRV';
  return switch (m.currentZone) {
    LiveMrvZone.belowMev => 'Below MEV',
    LiveMrvZone.productive => 'Productive',
    LiveMrvZone.nearMrv => 'Near MRV',
    LiveMrvZone.overMrv => 'Over MRV',
  };
}

class FatigueBudgetStrip extends StatelessWidget {
  const FatigueBudgetStrip({
    super.key,
    required this.snapshot,
    required this.onTap,
    this.showStatusIcons = false,
    this.compact = false,
  });

  final LiveFatigueSnapshot snapshot;
  final VoidCallback onTap;
  final bool showStatusIcons;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final zoneColor = fatigueZoneColor(snapshot.currentZone, scheme);
    final usedStr = _formatShort(snapshot.completedFatigue);
    final budgetStr = _formatShort(snapshot.effectiveBudget);

    final readinessPct = ((snapshot.readinessMultiplier - 1.0) * 100).round();

    final String mrvChipText;
    final Color mrvChipColor;
    final IconData mrvIcon;
    if (snapshot.overMrvCount > 0) {
      mrvChipText = '${snapshot.overMrvCount} over MRV';
      mrvChipColor = scheme.error;
      mrvIcon = mrvZoneIcon(LiveMrvZone.overMrv);
    } else if (snapshot.willExceedMrvCount > 0) {
      mrvChipText = '${snapshot.willExceedMrvCount} → MRV';
      mrvChipColor = const Color(0xFFD29922);
      mrvIcon = mrvZoneIcon(LiveMrvZone.nearMrv, willExceed: true);
    } else if (snapshot.nearMrvCount > 0) {
      mrvChipText = '${snapshot.nearMrvCount} near MRV';
      mrvChipColor = const Color(0xFFD29922);
      mrvIcon = mrvZoneIcon(LiveMrvZone.nearMrv);
    } else {
      mrvChipText = 'MRV OK';
      mrvChipColor = const Color(0xFF3FB950);
      mrvIcon = mrvZoneIcon(LiveMrvZone.productive);
    }

    return Semantics(
      button: true,
      label:
          'Fatigue budget $usedStr of $budgetStr, $mrvChipText. Open fatigue breakdown.',
      excludeSemantics: true,
      child: Material(
        color: scheme.surfaceContainerLow,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: BoxConstraints(minHeight: compact ? 28 : 48),
            padding: EdgeInsets.symmetric(
              horizontal: compact ? 10 : 12,
              vertical: compact ? 2 : 0,
            ),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(color: scheme.outlineVariant),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  showStatusIcons
                      ? fatigueZoneIcon(snapshot.currentZone)
                      : Icons.speed,
                  size: 16,
                  color: zoneColor,
                ),
                const SizedBox(width: 6),
                Text(
                  'Fatigue $usedStr / $budgetStr',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface,
                      ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _DualProgressBar(
                    primaryRatio: snapshot.usedRatio.clamp(0.0, 1.0),
                    projectedRatio: snapshot.projectedRatio.clamp(0.0, 1.0),
                    color: zoneColor,
                    height: 6,
                  ),
                ),
                if (readinessPct != 0) ...[
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      readinessPct > 0 ? '+$readinessPct%' : '$readinessPct%',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                            fontSize: 10,
                            color: scheme.onSurfaceVariant,
                          ),
                    ),
                  ),
                ],
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: mrvChipColor.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: mrvChipColor.withValues(alpha: 0.45)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (showStatusIcons) ...[
                        Icon(mrvIcon, size: 13, color: mrvChipColor),
                        const SizedBox(width: 3),
                      ],
                      Text(
                        mrvChipText,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: mrvChipColor,
                              fontWeight: FontWeight.w700,
                              fontSize: 11,
                            ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DualProgressBar extends StatelessWidget {
  const _DualProgressBar({
    required this.primaryRatio,
    required this.projectedRatio,
    required this.color,
    this.height = 8,
  });

  final double primaryRatio;
  final double projectedRatio;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ClipRRect(
      borderRadius: BorderRadius.circular(height / 2),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final primW = w * primaryRatio.clamp(0.0, 1.0);
          final projW = w * projectedRatio.clamp(0.0, 1.0);
          return Container(
            height: height,
            color: scheme.surfaceContainerHighest,
            child: Stack(
              children: [
                if (projW > primW)
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: projW,
                    child: Container(
                      color: color.withValues(alpha: 0.30),
                    ),
                  ),
                if (primW > 0)
                  Positioned(
                    left: 0,
                    top: 0,
                    bottom: 0,
                    width: primW,
                    child: Container(color: color),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}

Future<void> showFatigueBudgetSheet(
  BuildContext context, {
  required LiveFatigueSnapshot snapshot,
  VoidCallback? onTrimExcessSets,
  bool showStatusIcons = false,
}) {
  final isWide = MediaQuery.sizeOf(context).width >= 840;
  if (isWide) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 580, maxHeight: 720),
          child: FatigueBudgetSheetContent(
            snapshot: snapshot,
            showStatusIcons: showStatusIcons,
            onClose: () => Navigator.of(ctx).pop(),
            onTrimExcessSets: onTrimExcessSets == null
                ? null
                : () {
                    Navigator.of(ctx).pop();
                    onTrimExcessSets();
                  },
          ),
        ),
      ),
    );
  }

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(ctx).height * 0.85,
        ),
        child: FatigueBudgetSheetContent(
          snapshot: snapshot,
          showStatusIcons: showStatusIcons,
          onClose: () => Navigator.of(ctx).pop(),
          onTrimExcessSets: onTrimExcessSets == null
              ? null
              : () {
                  Navigator.of(ctx).pop();
                  onTrimExcessSets();
                },
        ),
      ),
    ),
  );
}

class FatigueBudgetSheetContent extends StatelessWidget {
  const FatigueBudgetSheetContent({
    super.key,
    required this.snapshot,
    required this.onClose,
    this.onTrimExcessSets,
    this.showStatusIcons = false,
  });

  final LiveFatigueSnapshot snapshot;
  final VoidCallback onClose;
  final VoidCallback? onTrimExcessSets;
  final bool showStatusIcons;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final zoneColor = fatigueZoneColor(snapshot.currentZone, scheme);
    final readinessPct = ((snapshot.readinessMultiplier - 1.0) * 100).round();

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 14, 12, 8),
          child: Row(
            children: [
              Icon(Icons.speed, color: zoneColor, size: 22),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Live Fatigue & MRV Budget',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
              ),
              IconButton(
                tooltip: 'Close',
                icon: const Icon(Icons.close),
                onPressed: onClose,
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Flexible(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Session Fatigue Card
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: scheme.surfaceContainerLow,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Text(
                            'SESSION FATIGUE',
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  letterSpacing: 0.8,
                                  fontWeight: FontWeight.bold,
                                  color: scheme.onSurfaceVariant,
                                ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: zoneColor.withValues(alpha: 0.14),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (showStatusIcons) ...[
                                  Icon(
                                    fatigueZoneIcon(snapshot.currentZone),
                                    size: 13,
                                    color: zoneColor,
                                  ),
                                  const SizedBox(width: 4),
                                ],
                                Text(
                                  fatigueZoneLabel(snapshot.currentZone),
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(
                                        color: zoneColor,
                                        fontWeight: FontWeight.w700,
                                      ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            _formatShort(snapshot.completedFatigue),
                            style: Theme.of(context)
                                .textTheme
                                .headlineSmall
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          Text(
                            ' / ${_formatShort(snapshot.effectiveBudget)} pts',
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                          if (snapshot.projectedRemainingFatigue > 0) ...[
                            const Spacer(),
                            Text(
                              'Proj: ${_formatShort(snapshot.projectedTotalFatigue)} pts',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelMedium
                                  ?.copyWith(color: scheme.onSurfaceVariant),
                            ),
                          ],
                        ],
                      ),
                      if (readinessPct != 0 && snapshot.readinessTier != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            'Readiness (${snapshot.readinessTier!.name}): ${readinessPct > 0 ? '+$readinessPct%' : '$readinessPct%'} from base ${_formatShort(snapshot.baseBudget)}',
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(color: scheme.onSurfaceVariant),
                          ),
                        ),
                      if (snapshot.nutritionMultiplier != 1.0)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: scheme.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              snapshot.nutritionNote ??
                                  'Nutrition: ${((snapshot.nutritionMultiplier - 1.0) * 100).round()}% fatigue budget',
                              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: snapshot.nutritionMultiplier < 1.0
                                        ? const Color(0xFFD29922)
                                        : const Color(0xFF3FB950),
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ),
                        ),
                      const SizedBox(height: 10),
                      _DualProgressBar(
                        primaryRatio: snapshot.usedRatio.clamp(0.0, 1.0),
                        projectedRatio: snapshot.projectedRatio.clamp(0.0, 1.0),
                        color: zoneColor,
                        height: 10,
                      ),
                      if (snapshot.exerciseBreakdown.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        for (final ex in snapshot.exerciseBreakdown.take(5))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 4),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    ex.exerciseName,
                                    overflow: TextOverflow.ellipsis,
                                    style:
                                        Theme.of(context).textTheme.bodySmall,
                                  ),
                                ),
                                Text(
                                  '${ex.completedWorkingSets} done'
                                  '${ex.remainingWorkingSets > 0 ? ' · +${ex.remainingWorkingSets} left' : ''}'
                                  ' · ${_formatShort(ex.totalFatigue)}',
                                  style: Theme.of(context)
                                      .textTheme
                                      .labelSmall
                                      ?.copyWith(
                                          color: scheme.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  '7-DAY MUSCLE VOLUME (MEV / MAV / MRV)',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        letterSpacing: 0.8,
                        fontWeight: FontWeight.bold,
                        color: scheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 8),
                if (snapshot.muscles.isEmpty)
                  Text(
                    'Add exercises to track 7-day rolling muscle volume.',
                    style: Theme.of(context)
                        .textTheme
                        .bodySmall
                        ?.copyWith(color: scheme.onSurfaceVariant),
                  )
                else
                  for (final m in snapshot.muscles)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _MuscleMrvRow(
                        status: m,
                        showStatusIcons: showStatusIcons,
                      ),
                    ),
              ],
            ),
          ),
        ),
        if (snapshot.hasTrimRecommendation && onTrimExcessSets != null)
          Container(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 16),
            decoration: BoxDecoration(
              border: Border(top: BorderSide(color: scheme.outlineVariant)),
            ),
            child: FilledButton.tonalIcon(
              icon: const Icon(Icons.content_cut, size: 18),
              label: const Text('Trim 1 Set from Over-Limit Lifts'),
              onPressed: onTrimExcessSets,
            ),
          ),
      ],
    );
  }
}

class _MuscleMrvRow extends StatelessWidget {
  const _MuscleMrvRow({
    required this.status,
    this.showStatusIcons = false,
  });

  final LiveMuscleMrvStatus status;
  final bool showStatusIcons;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final barColor = mrvZoneColor(status.currentZone, scheme);
    final statusText = mrvZoneLabel(status);
    final curRatio =
        status.mrv > 0 ? (status.currentTotal / status.mrv).clamp(0.0, 1.0) : 0.0;
    final projRatio = status.mrv > 0
        ? (status.projectedTotal / status.mrv).clamp(0.0, 1.0)
        : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                _muscleLabel(status.muscle),
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
            ),
            Text(
              '${_formatShort(status.currentTotal)} / ${status.mrv}'
              '${status.sessionRemainingSets > 0 ? ' → ${_formatShort(status.projectedTotal)}' : ''}',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: barColor,
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              decoration: BoxDecoration(
                color: barColor.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (showStatusIcons) ...[
                    Icon(
                      mrvZoneIcon(
                        status.currentZone,
                        willExceed: status.willExceedMrv,
                      ),
                      size: 12,
                      color: barColor,
                    ),
                    const SizedBox(width: 3),
                  ],
                  Text(
                    statusText,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: barColor,
                          fontWeight: FontWeight.w700,
                          fontSize: 10,
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        _DualProgressBar(
          primaryRatio: curRatio,
          projectedRatio: projRatio,
          color: barColor,
          height: 8,
        ),
        const SizedBox(height: 2),
        Text(
          'MEV ${status.mev} · MAV ${status.mav} · MRV ${status.mrv}'
          '${status.sessionRemainingSets > 0 ? ' · +${_formatShort(status.sessionRemainingSets)} rem' : ''}',
          style: Theme.of(context)
              .textTheme
              .labelSmall
              ?.copyWith(color: scheme.onSurfaceVariant, fontSize: 10),
        ),
      ],
    );
  }
}
