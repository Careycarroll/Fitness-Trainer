import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/ai_providers.dart';
import '../../../providers/app_providers.dart';
import '../../../providers/auto_backup_provider.dart';
import '../../../providers/settings_provider.dart';
import '../../../providers/sync_provider.dart';
import '../../../services/ai/ai_models.dart';
import '../../theme/app_theme.dart';
import 'settings_category.dart';

class SetupChecklistItem {
  const SetupChecklistItem({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.category,
    required this.sectionId,
    required this.isAutoCompleted,
    this.isOptional = false,
  });

  final String id;
  final String title;
  final String subtitle;
  final SettingsCategory category;
  final String sectionId;
  final bool isAutoCompleted;
  final bool isOptional;
}

typedef SetupNavigateCallback = void Function(
  SettingsCategory category,
  String sectionId,
);

List<SetupChecklistItem> buildSetupChecklistItems(WidgetRef ref) {
  final prefs = ref.watch(appPreferencesProvider);
  final profiles =
      ref.watch(equipmentProfilesProvider).valueOrNull ?? const [];
  final plateInventories = ref.watch(plateInventoriesProvider);
  final plannerDefaults = ref.watch(plannerDefaultsProvider);
  final knownMaxes = ref.watch(knownMaxesProvider);
  final landmarks = ref.watch(volumeLandmarksProvider);
  final autoBackup = ref.watch(autoBackupProvider);
  final sync = ref.watch(syncProvider);
  final aiConfig = ref.watch(byokAiConfigProvider);

  return [
    SetupChecklistItem(
      id: 'gym_equipment',
      title: 'Set Up Your Gym & Equipment',
      subtitle: 'Pick your active gym and toggle the gear you have available',
      category: SettingsCategory.gyms,
      sectionId: 'equipment_inventory',
      isAutoCompleted: profiles.length > 1,
    ),
    SetupChecklistItem(
      id: 'plates_units',
      title: 'Units, Bar Weight & Plate Inventory',
      subtitle: 'Set lb/kg, barbell weight, and your home plate stock',
      category: SettingsCategory.gyms,
      sectionId: 'active_gym',
      isAutoCompleted:
          plateInventories.isNotEmpty || prefs.weightUnit != 'lb',
    ),
    SetupChecklistItem(
      id: 'planner_safety',
      title: 'Planner Defaults & Joint Safety',
      subtitle: 'Choose split, days/week, preferred days, and joints to protect',
      category: SettingsCategory.training,
      sectionId: 'joint_safety_planner',
      isAutoCompleted:
          plannerDefaults.splitId != null ||
          prefs.avoidJoints.isNotEmpty ||
          prefs.timedAvoidJoints.isNotEmpty,
    ),
    SetupChecklistItem(
      id: 'reminders_timers',
      title: 'Workout & Meal Reminders + Timers',
      subtitle: 'Set your preferred daily workout time, meal nudges & rest timer',
      category: SettingsCategory.notifications,
      sectionId: 'workout_reminders',
      isAutoCompleted:
          prefs.workoutRemindersEnabled || prefs.mealRemindersEnabled,
    ),
    SetupChecklistItem(
      id: 'known_maxes',
      title: 'Add Known 1RMs & Volume Landmarks',
      subtitle: 'Seed working-weight suggestions and weekly MEV–MRV targets',
      category: SettingsCategory.coaching,
      sectionId: 'known_maxes',
      isAutoCompleted: knownMaxes.isNotEmpty || landmarks.isNotEmpty,
    ),
    SetupChecklistItem(
      id: 'backup_sync',
      title: 'Enable Auto-Backup or Folder Sync',
      subtitle: 'Pick a local or cloud-synced folder to protect your logs',
      category: SettingsCategory.dataSync,
      sectionId: 'folder_sync',
      isAutoCompleted:
          (autoBackup.enabled && autoBackup.folderUri != null) ||
          (sync.enabled && sync.folderUri != null),
    ),
    SetupChecklistItem(
      id: 'theme_a11y',
      title: 'Customize Theme & Accessibility',
      subtitle: 'Choose dark/OLED/light palette, accent color & font scale',
      category: SettingsCategory.appearance,
      sectionId: 'theme_colors',
      isOptional: true,
      isAutoCompleted:
          prefs.colorTheme != AppColorTheme.slateBlue ||
          prefs.themeMode != AppThemeMode.dark ||
          prefs.uiScale != 1.0,
    ),
    SetupChecklistItem(
      id: 'ai_coach',
      title: 'Connect AI Coach (BYOK / Ollama)',
      subtitle: 'Optional cloud API key or local Ollama server',
      category: SettingsCategory.aiCoach,
      sectionId: 'byok_ai',
      isOptional: true,
      isAutoCompleted: aiConfig.provider != AiProviderKind.none,
    ),
  ];
}

/// Collapsible Getting Started checklist card shown at the top of Settings
/// until dismissed (can always be reopened from Data, Sync & Security).
class SetupChecklistCard extends ConsumerStatefulWidget {
  const SetupChecklistCard({
    super.key,
    required this.onNavigateToSection,
    this.compact = false,
  });

  final SetupNavigateCallback onNavigateToSection;
  final bool compact;

  @override
  ConsumerState<SetupChecklistCard> createState() => _SetupChecklistCardState();
}

class _SetupChecklistCardState extends ConsumerState<SetupChecklistCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(appPreferencesProvider);
    if (prefs.setupChecklistDismissed) return const SizedBox.shrink();

    final items = buildSetupChecklistItems(ref);
    final manualIds = prefs.setupChecklistCompletedIds.toSet();
    final completedCount = items
        .where((it) => it.isAutoCompleted || manualIds.contains(it.id))
        .length;
    final progress = items.isEmpty ? 0.0 : completedCount / items.length;
    final scheme = Theme.of(context).colorScheme;

    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: EdgeInsets.all(widget.compact ? 10 : 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Icon(Icons.checklist_rtl, size: 20, color: scheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Setup Guide',
                        style: (widget.compact
                                ? Theme.of(context).textTheme.titleSmall
                                : Theme.of(context).textTheme.titleMedium)
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        '$completedCount of ${items.length} complete',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: _expanded ? 'Collapse checklist' : 'Expand checklist',
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    _expanded ? Icons.expand_less : Icons.expand_more,
                    size: 20,
                  ),
                  onPressed: () => setState(() => _expanded = !_expanded),
                ),
                IconButton(
                  tooltip: 'Dismiss from top',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: () => ref
                      .read(appPreferencesProvider.notifier)
                      .setSetupChecklistDismissed(true),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 6,
              ),
            ),
            if (_expanded) ...[
              const SizedBox(height: 8),
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                _SetupChecklistRow(
                  item: items[i],
                  isManualDone: manualIds.contains(items[i].id),
                  dense: widget.compact,
                  onToggleManual: () => ref
                      .read(appPreferencesProvider.notifier)
                      .toggleSetupChecklistItem(items[i].id),
                  onGo: () => widget.onNavigateToSection(
                    items[i].category,
                    items[i].sectionId,
                  ),
                ),
              ],
            ] else ...[
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                  ),
                  onPressed: () => setState(() => _expanded = true),
                  child: const Text('Show setup steps'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Full interactive Setup Guide & Checklist modal sheet opened from
/// Settings -> Data, Sync & Security.
Future<void> showSetupChecklistSheet(
  BuildContext context, {
  required SetupNavigateCallback onNavigateToSection,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetCtx) => DraggableScrollableSheet(
      initialChildSize: 0.78,
      minChildSize: 0.45,
      maxChildSize: 0.94,
      expand: false,
      builder: (_, scrollCtrl) => _SetupChecklistSheetBody(
        scrollController: scrollCtrl,
        onNavigateToSection: (cat, sectionId) {
          Navigator.of(sheetCtx).pop();
          onNavigateToSection(cat, sectionId);
        },
      ),
    ),
  );
}

class _SetupChecklistSheetBody extends ConsumerWidget {
  const _SetupChecklistSheetBody({
    required this.scrollController,
    required this.onNavigateToSection,
  });

  final ScrollController scrollController;
  final SetupNavigateCallback onNavigateToSection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final prefs = ref.watch(appPreferencesProvider);
    final items = buildSetupChecklistItems(ref);
    final manualIds = prefs.setupChecklistCompletedIds.toSet();
    final completedCount = items
        .where((it) => it.isAutoCompleted || manualIds.contains(it.id))
        .length;
    final progress = items.isEmpty ? 0.0 : completedCount / items.length;
    final scheme = Theme.of(context).colorScheme;

    return ListView(
      controller: scrollController,
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
      children: [
        Row(
          children: [
            Icon(Icons.checklist_rtl, color: scheme.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Setup Guide & Checklist',
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  Text(
                    '$completedCount of ${items.length} steps complete — tap any step to jump straight there',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(value: progress, minHeight: 7),
        ),
        if (prefs.setupChecklistDismissed) ...[
          const SizedBox(height: 10),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              icon: const Icon(Icons.visibility_outlined, size: 18),
              label: const Text('Pin back to top of Settings'),
              onPressed: () => ref
                  .read(appPreferencesProvider.notifier)
                  .setSetupChecklistDismissed(false),
            ),
          ),
        ],
        const SizedBox(height: 12),
        Card(
          margin: EdgeInsets.zero,
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < items.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                _SetupChecklistRow(
                  item: items[i],
                  isManualDone: manualIds.contains(items[i].id),
                  dense: false,
                  onToggleManual: () => ref
                      .read(appPreferencesProvider.notifier)
                      .toggleSetupChecklistItem(items[i].id),
                  onGo: () => onNavigateToSection(
                    items[i].category,
                    items[i].sectionId,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _SetupChecklistRow extends StatelessWidget {
  const _SetupChecklistRow({
    required this.item,
    required this.isManualDone,
    required this.dense,
    required this.onToggleManual,
    required this.onGo,
  });

  final SetupChecklistItem item;
  final bool isManualDone;
  final bool dense;
  final VoidCallback onToggleManual;
  final VoidCallback onGo;

  @override
  Widget build(BuildContext context) {
    final isDone = item.isAutoCompleted || isManualDone;
    final scheme = Theme.of(context).colorScheme;
    final locationTag = item.category.isProfileCategory
        ? 'My Profile · ${item.category.title}'
        : 'Settings · ${item.category.title}';

    return ListTile(
      dense: dense,
      contentPadding: EdgeInsets.symmetric(
        horizontal: dense ? 4 : 12,
        vertical: dense ? 0 : 2,
      ),
      leading: Checkbox(
        value: isDone,
        onChanged: item.isAutoCompleted ? null : (_) => onToggleManual(),
      ),
      title: Text(
        item.isOptional ? '${item.title} (Optional)' : item.title,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w600,
              decoration: isDone ? TextDecoration.lineThrough : null,
              color: isDone ? scheme.onSurfaceVariant : null,
            ),
      ),
      subtitle: Text(
        dense ? locationTag : '${item.subtitle}\n$locationTag',
        maxLines: dense ? 1 : 3,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
      ),
      trailing: IconButton(
        tooltip: 'Open ${item.category.title}',
        icon: const Icon(Icons.arrow_forward_ios, size: 15),
        onPressed: onGo,
      ),
      onTap: onGo,
    );
  }
}
