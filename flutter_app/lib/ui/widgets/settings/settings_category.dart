import 'package:flutter/material.dart';

/// Top-level categories for the redesigned Settings master-detail shell.
enum SettingsCategory {
  gyms(
    title: 'Gyms & Equipment',
    description: 'Manage gym profiles, plate inventory, per-gym themes, and equipment.',
    icon: Icons.fitness_center_outlined,
    queryValue: 'gyms',
  ),
  training(
    title: 'Training & Logger',
    description: 'Units, bar math, target RIR, HUD ergonomics, joint safety, and planner defaults.',
    icon: Icons.tune_outlined,
    queryValue: 'training',
  ),
  notifications(
    title: 'Notifications, Timers & Haptics',
    description: 'Workout & meal reminders, global rest timer, audio cues, and tactile haptics.',
    icon: Icons.notifications_active_outlined,
    queryValue: 'notifications',
  ),
  coaching(
    title: 'Coaching, 1RMs & Landmarks',
    description: 'Smart coaching flags, known 1RM maxes, and weekly muscle volume landmarks.',
    icon: Icons.insights_outlined,
    queryValue: 'coaching',
  ),
  aiCoach(
    title: 'AI Coach (BYOK)',
    description: 'Optional bring-your-own-key cloud or local Ollama AI coaching.',
    icon: Icons.auto_awesome_outlined,
    queryValue: 'aiCoach',
  ),
  appearance(
    title: 'Appearance & Accessibility',
    description: 'Theme mode, dark/light palettes, accent color, UI scale, and colorblind aid.',
    icon: Icons.palette_outlined,
    queryValue: 'appearance',
  ),
  dataSync(
    title: 'Data, Sync & Security',
    description: 'App Lock, folder sync, JSON backups, exports, trash, guide, and diagnostics.',
    icon: Icons.shield_outlined,
    queryValue: 'dataSync',
  );

  const SettingsCategory({
    required this.title,
    required this.description,
    required this.icon,
    required this.queryValue,
  });

  final String title;
  final String description;
  final IconData icon;
  final String queryValue;

  bool get isProfileCategory =>
      this == gyms || this == training || this == coaching;

  static const List<SettingsCategory> profileCategories = [
    gyms,
    training,
    coaching,
  ];

  static const List<SettingsCategory> appSettingsCategories = [
    notifications,
    aiCoach,
    appearance,
    dataSync,
  ];

  static SettingsCategory? fromQueryValue(String? raw) {
    if (raw == null || raw.isEmpty) return null;
    for (final cat in SettingsCategory.values) {
      if (cat.queryValue.toLowerCase() == raw.toLowerCase() ||
          cat.name.toLowerCase() == raw.toLowerCase()) {
        return cat;
      }
    }
    return null;
  }
}

/// Optional scroll/highlight target metadata shared across settings sections.
GlobalKey settingsSectionKeyFor(
  Map<String, GlobalKey>? sectionKeys,
  String sectionId,
) {
  if (sectionKeys == null) {
    return GlobalObjectKey('settings_section_$sectionId');
  }
  return sectionKeys.putIfAbsent(sectionId, () => GlobalKey());
}

/// Wraps a settings section card with optional scroll anchor and brief highlight tint.
class SettingsHighlightWrapper extends StatelessWidget {
  const SettingsHighlightWrapper({
    super.key,
    required this.sectionId,
    required this.highlightedSectionId,
    required this.child,
    this.sectionKeys,
    this.borderRadius = 12,
  });

  final String sectionId;
  final String? highlightedSectionId;
  final Map<String, GlobalKey>? sectionKeys;
  final double borderRadius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final isHighlighted = highlightedSectionId == sectionId;
    final scheme = Theme.of(context).colorScheme;
    final anchorKey = sectionKeys?.putIfAbsent(sectionId, () => GlobalKey());

    return Container(
      key: anchorKey,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius + 2),
        border: Border.all(
          color: isHighlighted ? scheme.primary : Colors.transparent,
          width: 2,
        ),
        color: isHighlighted
            ? scheme.primaryContainer.withValues(alpha: 0.22)
            : Colors.transparent,
      ),
      child: AnimatedPadding(
        duration: const Duration(milliseconds: 220),
        padding: EdgeInsets.all(isHighlighted ? 2 : 0),
        child: child,
      ),
    );
  }
}

/// Detail-pane heading used in the wide master-detail layout.
class SettingsDetailHeader extends StatelessWidget {
  const SettingsDetailHeader({
    super.key,
    required this.category,
  });

  final SettingsCategory category;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: scheme.primaryContainer.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(category.icon, color: scheme.primary, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  category.title,
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 2),
                Text(
                  category.description,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
