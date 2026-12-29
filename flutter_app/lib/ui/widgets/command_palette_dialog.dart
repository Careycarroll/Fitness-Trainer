import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:uuid/uuid.dart';

import '../../data/assets/exercise_def.dart';
import '../../data/db/app_database.dart';
import '../../engine/workout_logic.dart';
import '../../providers/app_providers.dart';
import '../../providers/feature_providers.dart';
import '../../providers/session_providers.dart';
import '../../providers/settings_provider.dart';
import '../theme/app_theme.dart';
import 'catalog/exercise_detail_sheet.dart';

const _uuid = Uuid();

bool _paletteOpen = false;

bool get isCommandPaletteOpen => _paletteOpen;

String shortcutPrefix() => defaultTargetPlatform == TargetPlatform.macOS ? '⌘' : 'Ctrl+';

Future<void> showCommandPalette(
  BuildContext context, {
  required GoRouter router,
}) async {
  if (_paletteOpen) {
    Navigator.of(context, rootNavigator: true).maybePop();
    return;
  }
  _paletteOpen = true;
  try {
    await showDialog<void>(
      context: context,
      useRootNavigator: true,
      barrierColor: Colors.black54,
      builder: (dialogCtx) => _CommandPaletteDialog(
        router: router,
        hostContext: context,
      ),
    );
  } finally {
    _paletteOpen = false;
  }
}

class _PaletteAction {
  const _PaletteAction({
    required this.id,
    required this.title,
    required this.category,
    required this.icon,
    required this.onRun,
    this.subtitle,
    this.shortcut,
    this.keywords = '',
  });

  final String id;
  final String title;
  final String category;
  final IconData icon;
  final String? subtitle;
  final String? shortcut;
  final String keywords;
  final Future<void> Function(BuildContext hostContext) onRun;
}

class _CommandPaletteDialog extends ConsumerStatefulWidget {
  const _CommandPaletteDialog({
    required this.router,
    required this.hostContext,
  });

  final GoRouter router;
  final BuildContext hostContext;

  @override
  ConsumerState<_CommandPaletteDialog> createState() => _CommandPaletteDialogState();
}

class _CommandPaletteDialogState extends ConsumerState<_CommandPaletteDialog> {
  final _searchCtrl = TextEditingController();
  final _searchFocus = FocusNode();
  final _scrollCtrl = ScrollController();
  String _query = '';
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocus.requestFocus();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocus.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  List<_PaletteAction> _buildActions({
    required AppPreferencesState prefs,
    required List<WorkoutSession> sessions,
    required List<EquipmentProfile> profiles,
    required List<WorkoutTemplate> templates,
    required Map<String, ExerciseDef> catalog,
  }) {
    final mod = shortcutPrefix();
    final repo = ref.read(dataRepositoryProvider);
    final prefsNotifier = ref.read(appPreferencesProvider.notifier);
    final activeSession = sessions.where((s) => s.status == 'in_progress').firstOrNull;
    final actions = <_PaletteAction>[
      // 1. Navigation
      _PaletteAction(
        id: 'nav_log',
        title: 'Workout Log',
        subtitle: 'Calendar and daily sessions',
        category: 'Navigate',
        icon: Icons.calendar_today_outlined,
        shortcut: '${mod}1',
        keywords: 'home calendar log sessions history',
        onRun: (_) async => widget.router.go('/'),
      ),
      _PaletteAction(
        id: 'nav_plan',
        title: 'Plan',
        subtitle: 'Program Builder, Daily WOD & Presets',
        category: 'Navigate',
        icon: Icons.event_note_outlined,
        shortcut: '${mod}2',
        keywords: 'planner builder wod presets program generate',
        onRun: (_) async => widget.router.go('/plan'),
      ),
      _PaletteAction(
        id: 'nav_trends',
        title: 'Trends',
        subtitle: 'Volume rings, 1RM charts & analytics',
        category: 'Navigate',
        icon: Icons.show_chart_outlined,
        shortcut: '${mod}3',
        keywords: 'analytics charts volume mrv mev pr progress',
        onRun: (_) async => widget.router.go('/trends'),
      ),
      _PaletteAction(
        id: 'nav_catalog',
        title: 'Exercise Catalog',
        subtitle: 'Browse exercises, form cues & substitutes',
        category: 'Navigate',
        icon: Icons.fitness_center_outlined,
        shortcut: '${mod}4',
        keywords: 'exercises library muscles instructions custom',
        onRun: (_) async => widget.router.go('/catalog'),
      ),
      _PaletteAction(
        id: 'nav_templates',
        title: 'Saved Templates',
        subtitle: 'Reusable workout templates',
        category: 'Navigate',
        icon: Icons.bookmarks_outlined,
        shortcut: '${mod}5',
        keywords: 'templates routines saved workouts',
        onRun: (_) async => widget.router.go('/templates'),
      ),
      _PaletteAction(
        id: 'nav_meals',
        title: 'Meal Tracker',
        subtitle: 'Daily calories, macros & presets',
        category: 'Navigate',
        icon: Icons.restaurant_outlined,
        shortcut: '${mod}6',
        keywords: 'nutrition food calories protein carbs fat',
        onRun: (_) async => widget.router.go('/meals'),
      ),
      _PaletteAction(
        id: 'nav_settings',
        title: 'Settings',
        subtitle: 'Gym profiles, defaults, 1RM, theme & backups',
        category: 'Navigate',
        icon: Icons.settings_outlined,
        shortcut: '${mod}7',
        keywords: 'preferences equipment gym backup theme units',
        onRun: (_) async => widget.router.go('/settings'),
      ),

      // 2. Quick Actions
      if (activeSession != null)
        _PaletteAction(
          id: 'act_resume',
          title: 'Resume Active Workout',
          subtitle: '${activeSession.title} (${activeSession.date})',
          category: 'Quick Actions',
          icon: Icons.play_arrow_rounded,
          keywords: 'continue active current workout session',
          onRun: (_) async => widget.router.push('/session/${activeSession.id}'),
        ),
      _PaletteAction(
        id: 'act_new_workout',
        title: 'Start Blank Workout',
        subtitle: 'Create an empty session for today',
        category: 'Quick Actions',
        icon: Icons.add_circle_outline,
        keywords: 'new empty session log train',
        onRun: (_) async {
          final sessId = 'sess_${_uuid.v4().substring(0, 8)}';
          await repo.upsertSession(
            WorkoutSessionsCompanion.insert(
              id: sessId,
              date: formatIsoDate(DateTime.now()),
              startedAt: Value(DateTime.now().toUtc().toIso8601String()),
              title: 'Quick Workout',
              source: const Value('manual'),
              status: const Value('in_progress'),
            ),
          );
          widget.router.push('/session/$sessId');
        },
      ),
      _PaletteAction(
        id: 'act_log_bw',
        title: 'Log Bodyweight',
        subtitle: 'Record today\'s weight (${prefs.weightUnit})',
        category: 'Quick Actions',
        icon: Icons.monitor_weight_outlined,
        keywords: 'weight scale body metric',
        onRun: (hostCtx) async {
          if (!hostCtx.mounted) return;
          await _promptLogBodyweight(hostCtx, repo, prefs.weightUnit);
        },
      ),
      _PaletteAction(
        id: 'act_toggle_unit',
        title: 'Switch Weight Unit to ${prefs.weightUnit == 'lb' ? 'kg' : 'lb'}',
        subtitle: 'Currently ${prefs.weightUnit}',
        category: 'Quick Actions',
        icon: Icons.swap_horiz,
        keywords: 'units pounds kilograms lb kg',
        onRun: (_) async {
          await prefsNotifier.setWeightUnit(prefs.weightUnit == 'lb' ? 'kg' : 'lb');
        },
      ),
      _PaletteAction(
        id: 'act_cycle_theme',
        title: 'Cycle Theme Mode',
        subtitle: 'Currently ${prefs.themeMode.label}',
        category: 'Quick Actions',
        icon: Icons.brightness_6_outlined,
        keywords: 'dark light system appearance theme',
        onRun: (_) async {
          final modes = AppThemeMode.values;
          final next = modes[(modes.indexOf(prefs.themeMode) + 1) % modes.length];
          await prefsNotifier.setThemeMode(next);
        },
      ),
      _PaletteAction(
        id: 'act_toggle_oled',
        title: prefs.colorTheme == AppColorTheme.blackout
            ? 'Disable OLED True-Black'
            : 'Enable OLED True-Black',
        subtitle: prefs.colorTheme == AppColorTheme.blackout
            ? 'Switch back to Slate palette'
            : 'True #000000 gym HUD surface',
        category: 'Quick Actions',
        icon: Icons.contrast,
        keywords: 'oled blackout amoled true black dark hud',
        onRun: (_) async {
          if (prefs.colorTheme == AppColorTheme.blackout) {
            await prefsNotifier.setColorTheme(AppColorTheme.slateBlue);
          } else {
            await prefsNotifier.setColorTheme(AppColorTheme.blackout);
            await prefsNotifier.setThemeMode(AppThemeMode.dark);
          }
        },
      ),
      _PaletteAction(
        id: 'act_toggle_keep_awake',
        title: prefs.keepScreenOn
            ? 'Disable Keep Screen Awake'
            : 'Enable Keep Screen Awake',
        subtitle: prefs.keepScreenOn
            ? 'Allow display sleep during workouts'
            : 'Prevent display sleep while logging',
        category: 'Quick Actions',
        icon: prefs.keepScreenOn ? Icons.visibility_off_outlined : Icons.visibility_outlined,
        keywords: 'wakelock awake screen hud sleep dim',
        onRun: (_) async {
          await prefsNotifier.setKeepScreenOn(!prefs.keepScreenOn);
        },
      ),

      // 3. Gym Profiles
      for (final p in profiles)
        _PaletteAction(
          id: 'gym_${p.id}',
          title: 'Switch Gym: ${p.name}',
          subtitle: p.isActive ? 'Currently active' : 'Set as active equipment profile',
          category: 'Gym Profiles',
          icon: p.isActive ? Icons.check_circle_outline : Icons.location_on_outlined,
          keywords: 'equipment gym profile ${p.name}',
          onRun: (hostCtx) async {
            await repo.setActiveProfile(p.id);
            if (hostCtx.mounted) {
              ScaffoldMessenger.of(hostCtx).showSnackBar(
                SnackBar(content: Text('Active gym switched to ${p.name}')),
              );
            }
          },
        ),

      // 4. Saved Templates
      for (final t in templates)
        _PaletteAction(
          id: 'tpl_${t.id}',
          title: 'Start Template: ${t.name}',
          subtitle: t.summary.isNotEmpty ? t.summary : 'Launch saved template',
          category: 'Templates',
          icon: Icons.playlist_play,
          keywords: 'template start routine ${t.name}',
          onRun: (_) async {
            final exIds = (jsonDecode(t.exerciseIdsJson) as List<dynamic>? ?? const [])
                .map((e) => e.toString())
                .toList();
            final sessId = 'sess_${_uuid.v4().substring(0, 8)}';
            await repo.upsertSession(
              WorkoutSessionsCompanion.insert(
                id: sessId,
                date: formatIsoDate(DateTime.now()),
                startedAt: Value(DateTime.now().toUtc().toIso8601String()),
                title: t.name,
                source: const Value('template'),
                status: const Value('in_progress'),
                templateId: Value(t.id),
              ),
            );
            final blocks = <WorkoutBlocksCompanion>[];
            final sets = <LoggedSetsCompanion>[];
            var setOrd = 0;
            for (var i = 0; i < exIds.length; i++) {
              final exId = exIds[i];
              final ex = catalog[exId];
              final blkId = 'blk_${_uuid.v4().substring(0, 8)}';
              blocks.add(
                WorkoutBlocksCompanion.insert(
                  id: blkId,
                  sessionId: sessId,
                  orderIndex: i,
                  blockType: const Value('straight'),
                  title: Value(ex?.name ?? exId),
                ),
              );
              for (var r = 0; r < 3; r++) {
                sets.add(
                  LoggedSetsCompanion.insert(
                    id: 'set_${_uuid.v4().substring(0, 8)}',
                    sessionId: sessId,
                    blockId: blkId,
                    exerciseId: exId,
                    orderIndex: setOrd++,
                    reps: Value(ex?.repLow ?? 10),
                    rir: Value(prefs.defaultRir),
                    restSec: Value(ex?.restSeconds ?? prefs.defaultRestSec),
                  ),
                );
              }
            }
            if (blocks.isNotEmpty) await repo.upsertBlocks(blocks);
            if (sets.isNotEmpty) await repo.upsertSets(sets);
            widget.router.push('/session/$sessId');
          },
        ),

      // 5. Recent Sessions
      for (final s in sessions.take(6))
        _PaletteAction(
          id: 'sess_${s.id}',
          title: s.title,
          subtitle: '${s.date} · ${s.status.replaceAll('_', ' ')}',
          category: 'Recent Sessions',
          icon: Icons.history,
          keywords: 'session workout history ${s.date} ${s.title}',
          onRun: (_) async => widget.router.push('/session/${s.id}'),
        ),
    ];

    // 6. Exercise Catalog Search (when typing 2+ chars)
    final q = _query.trim().toLowerCase();
    if (q.length >= 2) {
      final matchingEx = catalog.values.where((ex) {
        return ex.name.toLowerCase().contains(q) ||
            ex.primaryMuscles.any((m) => m.toLowerCase().contains(q)) ||
            ex.equipment.any((e) => e.toLowerCase().contains(q));
      }).toList()
        ..sort((a, b) => a.name.compareTo(b.name));

      for (final ex in matchingEx.take(8)) {
        actions.add(
          _PaletteAction(
            id: 'ex_${ex.id}',
            title: ex.name,
            subtitle: '${ex.primaryMuscles.join(", ")} · ${ex.equipment.join(", ")}',
            category: 'Exercises',
            icon: Icons.fitness_center,
            keywords: '${ex.name} ${ex.primaryMuscles.join(" ")} ${ex.equipment.join(" ")}',
            onRun: (hostCtx) async {
              if (hostCtx.mounted) {
                await showExerciseDetailSheet(hostCtx, ex);
              }
            },
          ),
        );
      }
    }

    if (q.isEmpty) return actions;
    final tokens = q.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();
    return actions.where((a) {
      final hay = '${a.title} ${a.subtitle ?? ''} ${a.category} ${a.keywords}'.toLowerCase();
      return tokens.every(hay.contains);
    }).toList();
  }

  Future<void> _execute(_PaletteAction action) async {
    Navigator.of(context).pop();
    await action.onRun(widget.hostContext);
  }

  Future<void> _promptLogBodyweight(
    BuildContext context,
    dynamic repo,
    String unit,
  ) async {
    final tc = TextEditingController();
    final val = await showDialog<double>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Log Bodyweight ($unit)'),
        content: TextField(
          controller: tc,
          autofocus: true,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(suffixText: unit),
          onSubmitted: (v) => Navigator.of(ctx).pop(double.tryParse(v.trim())),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(), child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(double.tryParse(tc.text.trim())),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (val == null || val <= 0) return;
    final kg = WorkoutLogic.displayToKg(val, unit);
    if (kg == null) return;
    await repo.upsertBodyMetric(
      BodyMetricsCompanion.insert(
        id: 'bw_${_uuid.v4().substring(0, 8)}',
        date: formatIsoDate(DateTime.now()),
        weightKg: kg,
      ),
    );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Logged bodyweight: ${WorkoutLogic.formatNum(val)} $unit')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(appPreferencesProvider);
    final sessions = ref.watch(recentSessionsProvider).valueOrNull ?? const <WorkoutSession>[];
    final profiles = ref.watch(equipmentProfilesProvider).valueOrNull ?? const <EquipmentProfile>[];
    final templates = ref.watch(templatesProvider).valueOrNull ?? const <WorkoutTemplate>[];
    final catalog = ref.watch(mergedExerciseCatalogProvider);
    final scheme = Theme.of(context).colorScheme;

    final filtered = _buildActions(
      prefs: prefs,
      sessions: sessions,
      profiles: profiles,
      templates: templates,
      catalog: catalog,
    );
    final clampedIndex = filtered.isEmpty ? 0 : _selectedIndex.clamp(0, filtered.length - 1);

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 36),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 620, maxHeight: 540),
        child: Focus(
          onKeyEvent: (_, event) {
            if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
              return KeyEventResult.ignored;
            }
            if (event.logicalKey == LogicalKeyboardKey.escape) {
              Navigator.of(context).pop();
              return KeyEventResult.handled;
            }
            if (event.logicalKey == LogicalKeyboardKey.arrowDown && filtered.isNotEmpty) {
              setState(() => _selectedIndex = (clampedIndex + 1) % filtered.length);
              return KeyEventResult.handled;
            }
            if (event.logicalKey == LogicalKeyboardKey.arrowUp && filtered.isNotEmpty) {
              setState(
                () => _selectedIndex = (clampedIndex - 1 + filtered.length) % filtered.length,
              );
              return KeyEventResult.handled;
            }
            if (event.logicalKey == LogicalKeyboardKey.enter && filtered.isNotEmpty) {
              _execute(filtered[clampedIndex]);
              return KeyEventResult.handled;
            }
            return KeyEventResult.ignored;
          },
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 12, 8),
                child: Row(
                  children: [
                    Icon(Icons.search, color: scheme.onSurfaceVariant),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextField(
                        controller: _searchCtrl,
                        focusNode: _searchFocus,
                        decoration: const InputDecoration(
                          hintText: 'Type a command, screen, gym, template, or exercise…',
                          border: InputBorder.none,
                          isDense: true,
                        ),
                        onChanged: (v) => setState(() {
                          _query = v;
                          _selectedIndex = 0;
                        }),
                        onSubmitted: (_) {
                          if (filtered.isNotEmpty) _execute(filtered[clampedIndex]);
                        },
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: scheme.surfaceContainerHighest,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        'ESC',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Text(
                          'No matching commands',
                          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                                color: scheme.onSurfaceVariant,
                              ),
                        ),
                      )
                    : ListView.builder(
                        controller: _scrollCtrl,
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        itemCount: filtered.length,
                        itemBuilder: (_, i) {
                          final item = filtered[i];
                          final selected = i == clampedIndex;
                          final showHeader =
                              i == 0 || filtered[i - 1].category != item.category;
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              if (showHeader)
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                                  child: Text(
                                    item.category.toUpperCase(),
                                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                          color: scheme.onSurfaceVariant,
                                          fontWeight: FontWeight.w700,
                                          letterSpacing: 0.6,
                                        ),
                                  ),
                                ),
                              ListTile(
                                dense: true,
                                selected: selected,
                                selectedTileColor:
                                    scheme.primaryContainer.withValues(alpha: 0.4),
                                leading: Icon(
                                  item.icon,
                                  size: 20,
                                  color: selected ? scheme.primary : scheme.onSurfaceVariant,
                                ),
                                title: Text(
                                  item.title,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                subtitle: item.subtitle == null
                                    ? null
                                    : Text(
                                        item.subtitle!,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                trailing: item.shortcut == null
                                    ? null
                                    : Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 7,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: scheme.surfaceContainerHighest,
                                          borderRadius: BorderRadius.circular(6),
                                          border: Border.all(color: scheme.outlineVariant),
                                        ),
                                        child: Text(
                                          item.shortcut!,
                                          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                                fontWeight: FontWeight.w600,
                                              ),
                                        ),
                                      ),
                                onTap: () => _execute(item),
                              ),
                            ],
                          );
                        },
                      ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Row(
                  children: [
                    Text(
                      '↑↓ navigate · ↵ run · ${shortcutPrefix()}1–7 jump to menu',
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
