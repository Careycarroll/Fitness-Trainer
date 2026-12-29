import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../data/db/app_database.dart';
import '../../../providers/session_providers.dart';

class MonthCalendarCard extends StatelessWidget {
  const MonthCalendarCard({
    super.key,
    required this.displayedMonth,
    required this.selectedDate,
    required this.sessions,
    required this.onSelectDate,
    required this.onChangeMonth,
    required this.onGoToday,
    this.onDropSession,
  });

  final DateTime displayedMonth;
  final DateTime selectedDate;
  final List<WorkoutSession> sessions;
  final ValueChanged<DateTime> onSelectDate;
  final ValueChanged<int> onChangeMonth;
  final VoidCallback onGoToday;
  final void Function(WorkoutSession session, DateTime targetDate)? onDropSession;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final firstOfMonth = DateTime(displayedMonth.year, displayedMonth.month, 1);
    final daysInMonth = DateTime(displayedMonth.year, displayedMonth.month + 1, 0).day;
    final leadingBlanks = firstOfMonth.weekday % 7; // Sunday = 0
    final totalCells = ((leadingBlanks + daysInMonth + 6) ~/ 7) * 7;

    final sessionsByDay = <String, List<WorkoutSession>>{};
    for (final s in sessions) {
      sessionsByDay.putIfAbsent(s.date, () => []).add(s);
    }

    final today = DateTime.now();
    final todayIso = formatIsoDate(today);
    final selectedIso = formatIsoDate(selectedDate);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Previous month',
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => onChangeMonth(-1),
                ),
                Expanded(
                  child: Center(
                    child: Text(
                      DateFormat('MMMM yyyy').format(displayedMonth),
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: onGoToday,
                  child: const Text('Today'),
                ),
                IconButton(
                  tooltip: 'Next month',
                  icon: const Icon(Icons.chevron_right),
                  onPressed: () => onChangeMonth(1),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                for (final label in const ['S', 'M', 'T', 'W', 'T', 'F', 'S'])
                  Expanded(
                    child: Center(
                      child: Text(
                        label,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: totalCells,
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 7,
                mainAxisExtent: 48,
              ),
              itemBuilder: (_, idx) {
                final dayNum = idx - leadingBlanks + 1;
                if (dayNum < 1 || dayNum > daysInMonth) {
                  return const SizedBox.shrink();
                }
                final date = DateTime(displayedMonth.year, displayedMonth.month, dayNum);
                final iso = formatIsoDate(date);
                final isSelected = iso == selectedIso;
                final isToday = iso == todayIso;
                final daySessions = sessionsByDay[iso] ?? const [];
                final semanticLabel =
                    '${DateFormat.yMMMMEEEEd().format(date)}, ${daySessions.length} ${daySessions.length == 1 ? 'workout' : 'workouts'}';

                return DragTarget<WorkoutSession>(
                  key: ValueKey('calendar_day_$iso'),
                  onWillAcceptWithDetails: (d) =>
                      onDropSession != null && d.data.date != iso,
                  onAcceptWithDetails: (d) => onDropSession?.call(d.data, date),
                  builder: (_, candidateData, __) {
                    final isDragHover = candidateData.isNotEmpty;
                    return Semantics(
                      button: true,
                      selected: isSelected,
                      label: semanticLabel,
                      excludeSemantics: true,
                      child: InkWell(
                        borderRadius: BorderRadius.circular(8),
                        onTap: () => onSelectDate(date),
                        child: Container(
                          margin: const EdgeInsets.all(2),
                          decoration: BoxDecoration(
                            color: isDragHover
                                ? scheme.primaryContainer
                                : isSelected
                                    ? scheme.primary.withValues(alpha: 0.2)
                                    : null,
                            border: isDragHover
                                ? Border.all(color: scheme.primary, width: 2)
                                : isToday
                                    ? Border.all(color: scheme.primary, width: 1.2)
                                    : null,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                '$dayNum',
                                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                      fontWeight: isSelected || isToday
                                          ? FontWeight.bold
                                          : FontWeight.normal,
                                      color: isDragHover
                                          ? scheme.onPrimaryContainer
                                          : isSelected
                                              ? scheme.primary
                                              : scheme.onSurface,
                                    ),
                              ),
                              if (daySessions.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.only(top: 2),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: daySessions.take(3).map((s) {
                                      final color = switch (s.status) {
                                        'completed' => const Color(0xFF3FB950),
                                        'in_progress' => scheme.primary,
                                        _ => scheme.onSurfaceVariant,
                                      };
                                      return Container(
                                        width: 5,
                                        height: 5,
                                        margin: const EdgeInsets.symmetric(horizontal: 1),
                                        decoration: BoxDecoration(
                                          color: color,
                                          shape: BoxShape.circle,
                                        ),
                                      );
                                    }).toList(),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}
