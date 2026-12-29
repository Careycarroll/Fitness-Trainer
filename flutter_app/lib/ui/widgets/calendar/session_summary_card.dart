import 'package:flutter/material.dart';

import '../../../data/db/app_database.dart';

class SessionSummaryCard extends StatelessWidget {
  const SessionSummaryCard({
    super.key,
    required this.session,
    required this.onPrimaryAction,
    required this.onReschedule,
    required this.onDuplicateToToday,
    required this.onDelete,
    this.onRename,
    this.onViewReplay,
    this.onReopen,
    this.onSaveAsTemplate,
    this.onExportMarkdown,
    this.onExportCsv,
    this.onDeletePlan,
  });

  final WorkoutSession session;
  final VoidCallback onPrimaryAction;
  final VoidCallback onReschedule;
  final VoidCallback onDuplicateToToday;
  final VoidCallback onDelete;
  final VoidCallback? onRename;
  final VoidCallback? onViewReplay;
  final VoidCallback? onReopen;
  final VoidCallback? onSaveAsTemplate;
  final VoidCallback? onExportMarkdown;
  final VoidCallback? onExportCsv;
  final VoidCallback? onDeletePlan;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (statusLabel, statusColor, actionLabel) = switch (session.status) {
      'completed' => ('Completed', const Color(0xFF3FB950), 'Open'),
      'in_progress' => ('In Progress', scheme.primary, 'Resume'),
      _ => ('Planned', scheme.onSurfaceVariant, 'Start'),
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    session.title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: statusColor.withValues(alpha: 0.16),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          statusLabel,
                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                color: statusColor,
                                fontWeight: FontWeight.w600,
                              ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        session.source,
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            FilledButton(
              onPressed: onPrimaryAction,
              child: Text(actionLabel),
            ),
            PopupMenuButton<String>(
              onSelected: (val) {
                switch (val) {
                  case 'rename':
                    onRename?.call();
                  case 'view_replay':
                    onViewReplay?.call();
                  case 'reopen':
                    onReopen?.call();
                  case 'reschedule':
                    onReschedule();
                  case 'duplicate':
                    onDuplicateToToday();
                  case 'save_template':
                    onSaveAsTemplate?.call();
                  case 'export_md':
                    onExportMarkdown?.call();
                  case 'export_csv':
                    onExportCsv?.call();
                  case 'delete':
                    onDelete();
                  case 'delete_plan':
                    onDeletePlan?.call();
                }
              },
              itemBuilder: (_) => [
                if (onRename != null)
                  const PopupMenuItem(value: 'rename', child: Text('Rename Workout')),
                if (session.status == 'completed' && onViewReplay != null)
                  const PopupMenuItem(value: 'view_replay', child: Text('View Replay')),
                if (session.status == 'completed' && onReopen != null)
                  const PopupMenuItem(value: 'reopen', child: Text('Reopen Workout')),
                const PopupMenuItem(value: 'reschedule', child: Text('Reschedule')),
                const PopupMenuItem(value: 'duplicate', child: Text('Duplicate to Today')),
                if (onSaveAsTemplate != null)
                  const PopupMenuItem(
                    value: 'save_template',
                    child: Text('Save as Template'),
                  ),
                if (session.status == 'completed' && onExportMarkdown != null)
                  const PopupMenuItem(
                    value: 'export_md',
                    child: Text('Export as Markdown (.md)'),
                  ),
                if (session.status == 'completed' && onExportCsv != null)
                  const PopupMenuItem(
                    value: 'export_csv',
                    child: Text('Export as CSV (.csv)'),
                  ),
                const PopupMenuItem(value: 'delete', child: Text('Delete Workout')),
                if (onDeletePlan != null)
                  const PopupMenuItem(
                    value: 'delete_plan',
                    child: Text('Delete Entire Schedule'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
