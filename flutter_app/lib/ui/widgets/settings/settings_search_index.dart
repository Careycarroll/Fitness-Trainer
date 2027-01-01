import 'settings_category.dart';

/// Static search entry mapping user keywords to a Settings category and card ID.
class SettingsSearchEntry {
  const SettingsSearchEntry({
    required this.id,
    required this.category,
    required this.title,
    required this.subtitle,
    required this.keywords,
  });

  final String id;
  final SettingsCategory category;
  final String title;
  final String subtitle;
  final List<String> keywords;
}

/// Complete search index across all 7 My Profile & Settings categories.
const List<SettingsSearchEntry> kSettingsSearchIndex = [
  // Category 1: Gyms & Equipment
  SettingsSearchEntry(
    id: 'gym_profiles',
    category: SettingsCategory.gyms,
    title: 'Gym Profiles & New Gym',
    subtitle: 'Switch, clone, or create equipment profiles',
    keywords: ['gym', 'profile', 'hotel', 'garage', 'commercial', 'clone', 'switch', 'new gym'],
  ),
  SettingsSearchEntry(
    id: 'active_gym',
    category: SettingsCategory.gyms,
    title: 'Plate Inventory',
    subtitle: 'Active Gym card',
    keywords: ['plate', 'plates', '55lb', '45lb', 'stock', 'home stock', 'unlimited', 'barbell', 'rename', 'delete'],
  ),
  SettingsSearchEntry(
    id: 'active_gym',
    category: SettingsCategory.gyms,
    title: 'Per-Gym Theme Preset',
    subtitle: 'Active Gym card · Auto-Switch Theme by Gym',
    keywords: ['gym theme', 'preset', 'auto switch', 'daylight', 'oled', 'profile theme'],
  ),
  SettingsSearchEntry(
    id: 'equipment_inventory',
    category: SettingsCategory.gyms,
    title: 'Equipment Inventory',
    subtitle: 'Free weights, racks, machines, cardio & accessories',
    keywords: ['equipment', 'inventory', 'barbell', 'dumbbell', 'kettlebell', 'cable', 'smith', 'rower', 'rack', 'machines', 'bands'],
  ),

  // Category 2: Training & Logger
  SettingsSearchEntry(
    id: 'units_bar_math',
    category: SettingsCategory.training,
    title: 'Units (lb / kg, mi / km)',
    subtitle: 'Units & Bar Math',
    keywords: ['units', 'lb', 'kg', 'mi', 'km', 'weight', 'distance', 'metric', 'imperial', 'pounds', 'kilograms', 'miles'],
  ),
  SettingsSearchEntry(
    id: 'units_bar_math',
    category: SettingsCategory.training,
    title: 'Target RIR',
    subtitle: 'Units & Bar Math',
    keywords: ['rir', 'reps in reserve', 'target rir'],
  ),
  SettingsSearchEntry(
    id: 'units_bar_math',
    category: SettingsCategory.training,
    title: 'Bar Weight, Plate Increment & Drop-Set %',
    subtitle: 'Units & Bar Math',
    keywords: ['bar', 'barbell', '45', '35', '20', '15', 'plate increment', 'drop set', 'reduction', 'step'],
  ),
  SettingsSearchEntry(
    id: 'logger_hud',
    category: SettingsCategory.training,
    title: 'Logger HUD & Ergonomics',
    subtitle: 'Keep awake, Volume-Down, RIR strip & gestures',
    keywords: ['keep screen awake', 'awake', 'volume down', 'hardware', 'wallboard', 'rir strip', 'rir', 'gesture', 'swipe', 'double tap'],
  ),

  // Category 3: Notifications, Timers & Haptics
  SettingsSearchEntry(
    id: 'workout_reminders',
    category: SettingsCategory.notifications,
    title: 'Daily Workout Reminder & Preferred Time',
    subtitle: 'Once-a-day workout nudge, lead time & rest-day skipping',
    keywords: ['reminder', 'reminders', 'workout reminder', 'preferred time', 'schedule', 'notify', 'notification', 'alarm', 'snooze', 'lead time'],
  ),
  SettingsSearchEntry(
    id: 'meal_reminders',
    category: SettingsCategory.notifications,
    title: 'Meal Logging Reminders',
    subtitle: 'Global toggle & Breakfast, Lunch, Dinner, Snack reminders',
    keywords: ['meal', 'meals', 'food', 'calories', 'macros', 'breakfast', 'lunch', 'dinner', 'snack', 'reminder', 'notification'],
  ),
  SettingsSearchEntry(
    id: 'habit_nudges',
    category: SettingsCategory.notifications,
    title: 'Weigh-In, Streak & Weekly Digest Alerts',
    subtitle: 'Habit & Weekly Nudges',
    keywords: ['weigh in', 'weight', 'bodyweight', 'streak', 'weekly target', 'weekly digest', 'digest', 'notification', 'summary'],
  ),
  SettingsSearchEntry(
    id: 'timers_audio',
    category: SettingsCategory.notifications,
    title: 'Global Rest Timer & Audio Cues',
    subtitle: 'Default rest timer, TTS voiceover, timer alerts, pulse & WOD prep',
    keywords: ['rest', 'timer', 'default rest', 'global timer', 'tts', 'voice', 'voiceover', 'alert', 'notification', 'lock screen', 'pulse', 'edge flash', 'wod', 'prep', 'countdown', 'audio', 'auto complete', 'timed sets', 'interval'],
  ),
  SettingsSearchEntry(
    id: 'haptics_alerts',
    category: SettingsCategory.notifications,
    title: 'Haptics & Timer Buzzer',
    subtitle: 'Tactile feedback & timer completion buzzer/vibration',
    keywords: ['haptic', 'haptics', 'vibration', 'vibrate', 'buzzer', 'tactile', 'alert'],
  ),
  SettingsSearchEntry(
    id: 'joint_safety_planner',
    category: SettingsCategory.training,
    title: 'Joint Safety & Timed Twinge Flags',
    subtitle: 'Joint Safety & Planner Defaults',
    keywords: ['joint', 'avoid', 'injury', 'twinge', 'shoulder', 'elbow', 'wrist', 'lower back', 'hip', 'knee', 'ankle', 'safety'],
  ),
  SettingsSearchEntry(
    id: 'joint_safety_planner',
    category: SettingsCategory.training,
    title: 'Planner Defaults',
    subtitle: 'Style, split, days/week, preferred days, block weeks & skill',
    keywords: ['planner', 'style', 'split', 'hypertrophy', 'days', 'preferred days', 'block weeks', 'skill', 'beginner', 'intermediate', 'advanced'],
  ),

  // Category 3: Coaching, 1RMs & Landmarks
  SettingsSearchEntry(
    id: 'smart_coaching',
    category: SettingsCategory.coaching,
    title: 'Pre-Workout Readiness Check-In',
    subtitle: 'Smart Coaching & Alerts',
    keywords: ['readiness', 'sleep', 'soreness', 'energy', 'check in', 'prompt'],
  ),
  SettingsSearchEntry(
    id: 'smart_coaching',
    category: SettingsCategory.coaching,
    title: 'RIR-Adaptive Rest Timer',
    subtitle: 'Smart Coaching & Alerts',
    keywords: ['rir', 'adaptive', 'rest', 'auto rest', 'extend rest'],
  ),
  SettingsSearchEntry(
    id: 'smart_coaching',
    category: SettingsCategory.coaching,
    title: 'Intra-Session Autoregulation',
    subtitle: 'Smart Coaching & Alerts',
    keywords: ['autoregulation', 'auto', 'load adjustment', 'suggest', 'rir', 'deviation'],
  ),
  SettingsSearchEntry(
    id: 'smart_coaching',
    category: SettingsCategory.coaching,
    title: 'Coach Notes on Exercise Cards',
    subtitle: 'Smart Coaching & Alerts',
    keywords: ['coach notes', 'rationale', 'progression'],
  ),
  SettingsSearchEntry(
    id: 'known_maxes',
    category: SettingsCategory.coaching,
    title: 'Known 1RM Maxes',
    subtitle: 'Searchable exercise picker & history sync',
    keywords: ['1rm', 'one rep max', 'pr', 'epley', 'max', 'sync', 'squat', 'bench', 'deadlift', 'romanian'],
  ),
  SettingsSearchEntry(
    id: 'volume_landmarks',
    category: SettingsCategory.coaching,
    title: 'Volume Landmarks (Weekly Sets)',
    subtitle: 'MV, MEV, MAV & MRV per muscle group',
    keywords: ['volume', 'landmarks', 'mv', 'mev', 'mav', 'mrv', 'muscle', 'weekly sets', 'chest', 'quads'],
  ),

  // Category 4: AI Coach (BYOK)
  SettingsSearchEntry(
    id: 'byok_ai',
    category: SettingsCategory.aiCoach,
    title: 'Local Ollama / BYOK API Key',
    subtitle: 'AI Coach (BYOK)',
    keywords: ['ai', 'coach', 'byok', 'ollama', 'gemini', 'openai', 'anthropic', 'claude', 'api key', 'keychain', 'llama', 'privacy', 'model', 'test connection'],
  ),

  // Category 5: Appearance & Accessibility
  SettingsSearchEntry(
    id: 'theme_colors',
    category: SettingsCategory.appearance,
    title: 'Theme Mode, Palettes & Accent Color',
    subtitle: 'Theme & Colors',
    keywords: ['theme', 'mode', 'dark', 'light', 'system', 'oled', 'blackout', 'daylight', 'slate', 'accent', 'color', 'auto switch'],
  ),
  SettingsSearchEntry(
    id: 'readability_a11y',
    category: SettingsCategory.appearance,
    title: 'UI & Font Scale',
    subtitle: 'Readability & Accessibility',
    keywords: ['scale', 'font', 'size', 'text', 'zoom', '85', '120', 'readability'],
  ),
  SettingsSearchEntry(
    id: 'readability_a11y',
    category: SettingsCategory.appearance,
    title: 'Status Icons (Colorblind Aid)',
    subtitle: 'Readability & Accessibility',
    keywords: ['colorblind', 'accessibility', 'a11y', 'status icons', 'shapes', 'mrv', 'fatigue'],
  ),

  // Category 6: Data, Sync & Security
  SettingsSearchEntry(
    id: 'security_lock',
    category: SettingsCategory.dataSync,
    title: 'App Lock (Biometrics / Passcode)',
    subtitle: 'Privacy & Security',
    keywords: ['lock', 'app lock', 'biometric', 'face id', 'touch id', 'fingerprint', 'passcode', 'security', 'grace', 'privacy'],
  ),
  SettingsSearchEntry(
    id: 'folder_sync',
    category: SettingsCategory.dataSync,
    title: 'Cross-Device Folder Sync',
    subtitle: 'Syncthing, Drive, iCloud, OneDrive & checkpoints',
    keywords: ['sync', 'folder', 'syncthing', 'drive', 'icloud', 'onedrive', 'checkpoint', 'cross device', 'merge'],
  ),
  SettingsSearchEntry(
    id: 'backup_auto',
    category: SettingsCategory.dataSync,
    title: 'Backup & Auto-Backup (JSON)',
    subtitle: 'Automatic backups, retention & manual import/export',
    keywords: ['backup', 'auto backup', 'json', 'export', 'import', 'restore', 'retention'],
  ),
  SettingsSearchEntry(
    id: 'export_data',
    category: SettingsCategory.dataSync,
    title: 'Export Training Data (CSV / Obsidian)',
    subtitle: 'All time or last 30 days',
    keywords: ['export', 'csv', 'obsidian', 'markdown', 'md', 'vault', 'history', 'spreadsheet'],
  ),
  SettingsSearchEntry(
    id: 'recovery_trash',
    category: SettingsCategory.dataSync,
    title: 'Recently Deleted (30-Day Trash)',
    subtitle: 'Recovery & Reference',
    keywords: ['trash', 'deleted', 'recently deleted', 'restore', 'purge', 'recover', '30 day'],
  ),
  SettingsSearchEntry(
    id: 'setup_checklist',
    category: SettingsCategory.dataSync,
    title: 'Setup Guide & Checklist',
    subtitle: 'Step-by-step walkthrough to configure Fitness Trainer',
    keywords: ['setup', 'checklist', 'getting started', 'onboarding', 'guide', 'walkthrough', 'tour', 'start'],
  ),
  SettingsSearchEntry(
    id: 'guide_reference',
    category: SettingsCategory.dataSync,
    title: 'Training Guide & Glossary',
    subtitle: 'Recovery & Reference',
    keywords: ['guide', 'glossary', 'help', 'reference', 'rir', 'e1rm', 'wod', 'mev', 'mrv'],
  ),
  SettingsSearchEntry(
    id: 'diagnostics_log',
    category: SettingsCategory.dataSync,
    title: 'Diagnostics & Crash Log',
    subtitle: 'Recovery & Reference',
    keywords: ['diagnostics', 'crash', 'log', 'debug', 'error', 'copy', 'export'],
  ),
];

/// Filters and ranks settings search entries for a free-text [query].
List<SettingsSearchEntry> searchSettings(String query) {
  final trimmed = query.trim().toLowerCase();
  if (trimmed.isEmpty) return const [];
  final tokens = trimmed.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();

  final scored = <(SettingsSearchEntry entry, int score)>[];
  for (final entry in kSettingsSearchIndex) {
    final title = entry.title.toLowerCase();
    final subtitle = entry.subtitle.toLowerCase();
    final catTitle = entry.category.title.toLowerCase();
    final kw = entry.keywords.map((k) => k.toLowerCase()).toList();

    var allMatch = true;
    var score = 0;
    for (final tok in tokens) {
      final inTitle = title.contains(tok);
      final inSubtitle = subtitle.contains(tok);
      final inCat = catTitle.contains(tok);
      final inKwExact = kw.any((k) => k == tok);
      final inKw = inKwExact || kw.any((k) => k.contains(tok));
      if (!inTitle && !inSubtitle && !inCat && !inKw) {
        allMatch = false;
        break;
      }
      if (inTitle) score += title.startsWith(tok) ? 10 : 6;
      if (inKwExact) score += 8;
      if (inKw) score += 4;
      if (inSubtitle) score += 2;
      if (inCat) score += 1;
    }
    if (allMatch) {
      scored.add((entry, score));
    }
  }

  scored.sort((a, b) {
    final cmp = b.$2.compareTo(a.$2);
    if (cmp != 0) return cmp;
    return a.$1.title.compareTo(b.$1.title);
  });

  return [for (final item in scored) item.$1];
}
