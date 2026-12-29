import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../data/db/app_database.dart';
import '../../../providers/coaching_provider.dart';
import '../../../providers/feature_providers.dart';
import '../../../providers/session_providers.dart';
import '../../../providers/settings_provider.dart';

/// Collapsible Today's Macros summary card (`#219`).
class TodayMacrosCard extends ConsumerWidget {
  const TodayMacrosCard({super.key, this.onLogMeal});

  final VoidCallback? onLogMeal;

  String _fmtNum(int v) {
    final s = v.toString();
    final buf = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      final pos = s.length - i;
      buf.write(s[i]);
      if (pos > 1 && pos % 3 == 1) buf.write(',');
    }
    return buf.toString();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final collapsed = ref.watch(
      appPreferencesProvider.select((p) => p.macrosCardCollapsed),
    );
    final todayIso = formatIsoDate(DateTime.now());
    final meals =
        ref.watch(mealsByDateProvider(todayIso)).valueOrNull ?? const <MealLog>[];
    final targets = ref.watch(todayMacroTargetsProvider).valueOrNull ??
        (cal: 2400, p: 180, c: 250, f: 70);

    var cal = 0;
    var p = 0;
    var c = 0;
    var f = 0;
    for (final m in meals) {
      cal += m.calories;
      p += m.proteinG;
      c += m.carbsG;
      f += m.fatG;
    }

    return Card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => ref
                .read(appPreferencesProvider.notifier)
                .setMacrosCardCollapsed(!collapsed),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Row(
                children: [
                  Icon(Icons.restaurant_outlined, size: 18, color: scheme.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      "Today's Macros · ${_fmtNum(cal)} / ${_fmtNum(targets.cal)} kcal · ${p}g P",
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Icon(
                    collapsed ? Icons.expand_more : Icons.expand_less,
                    color: scheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
          if (!collapsed) ...[
            const Divider(height: 1),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _MacroBarRow(label: 'Calories', value: cal, target: targets.cal, unit: 'kcal', color: scheme.primary),
                  const SizedBox(height: 6),
                  _MacroBarRow(label: 'Protein', value: p, target: targets.p, unit: 'g', color: const Color(0xFF3FB950)),
                  const SizedBox(height: 6),
                  _MacroBarRow(label: 'Carbs', value: c, target: targets.c, unit: 'g', color: const Color(0xFF58A6FF)),
                  const SizedBox(height: 6),
                  _MacroBarRow(label: 'Fat', value: f, target: targets.f, unit: 'g', color: const Color(0xFFF4A261)),
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FilledButton.tonalIcon(
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('Log Meal'),
                      onPressed: onLogMeal ?? () => context.go('/meals?date=$todayIso'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _MacroBarRow extends StatelessWidget {
  const _MacroBarRow({
    required this.label,
    required this.value,
    required this.target,
    required this.unit,
    required this.color,
  });

  final String label;
  final int value;
  final int target;
  final String unit;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final ratio = target > 0 ? (value / target).clamp(0.0, 1.0) : 0.0;
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Text(label, style: Theme.of(context).textTheme.bodySmall),
            ),
            Text(
              '$value / $target $unit',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ],
        ),
        const SizedBox(height: 3),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: ratio,
            minHeight: 6,
            color: color,
            backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
          ),
        ),
      ],
    );
  }
}
