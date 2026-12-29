import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../data/db/app_database.dart';
import '../../engine/adaptive_tdee_engine.dart';
import '../../engine/food_staples_engine.dart';
import '../../engine/saved_food.dart';
import '../../engine/workout_logic.dart';
import '../../providers/app_providers.dart';
import '../../providers/feature_providers.dart';
import '../../providers/nutrition_providers.dart';
import '../../providers/saved_foods_provider.dart';
import '../../providers/session_providers.dart';
import '../../providers/settings_provider.dart';
import '../theme/layout_breakpoints.dart';
import '../widgets/quick_log/quick_log_sheet.dart';

const _uuid = Uuid();
const List<String> _mealSlots = ['breakfast', 'lunch', 'dinner', 'snack'];

class _MacroTarget {
  final int cal;
  final int p;
  final int c;
  final int f;

  const _MacroTarget({
    required this.cal,
    required this.p,
    required this.c,
    required this.f,
  });

  factory _MacroTarget.fromJson(Map<String, dynamic> j, _MacroTarget fallback) => _MacroTarget(
        cal: (j['cal'] as num?)?.toInt() ?? fallback.cal,
        p: (j['p'] as num?)?.toInt() ?? fallback.p,
        c: (j['c'] as num?)?.toInt() ?? fallback.c,
        f: (j['f'] as num?)?.toInt() ?? fallback.f,
      );

  Map<String, dynamic> toJson() => {'cal': cal, 'p': p, 'c': c, 'f': f};
}

class _MealPreset {
  final String id;
  final String name;
  final String mealSlot;
  final int calories;
  final int proteinG;
  final int carbsG;
  final int fatG;

  const _MealPreset({
    required this.id,
    required this.name,
    required this.mealSlot,
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
  });

  factory _MealPreset.fromJson(Map<String, dynamic> j) => _MealPreset(
        id: j['id']?.toString() ?? 'mp_${_uuid.v4().substring(0, 6)}',
        name: j['name']?.toString() ?? 'Preset',
        mealSlot: j['mealSlot']?.toString() ?? 'snack',
        calories: (j['calories'] as num?)?.toInt() ?? 0,
        proteinG: (j['proteinG'] as num?)?.toInt() ?? 0,
        carbsG: (j['carbsG'] as num?)?.toInt() ?? 0,
        fatG: (j['fatG'] as num?)?.toInt() ?? 0,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'mealSlot': mealSlot,
        'calories': calories,
        'proteinG': proteinG,
        'carbsG': carbsG,
        'fatG': fatG,
      };
}

const _defaultTrainingTarget = _MacroTarget(cal: 2400, p: 180, c: 250, f: 70);
const _defaultRestTarget = _MacroTarget(cal: 2400, p: 180, c: 250, f: 70);

class MealsScreen extends ConsumerStatefulWidget {
  const MealsScreen({super.key, this.initialDate});

  final String? initialDate;

  @override
  ConsumerState<MealsScreen> createState() => _MealsScreenState();
}

class _MealsScreenState extends ConsumerState<MealsScreen> {
  DateTime _selectedDate = DateTime.now();
  _MacroTarget _trainingTarget = _defaultTrainingTarget;
  _MacroTarget _restTarget = _defaultRestTarget;
  bool? _dayTypeOverride; // null = auto from workouts, true = training, false = rest
  List<_MealPreset> _presets = const [];
  bool _loadedSettings = false;

  @override
  void initState() {
    super.initState();
    final raw = widget.initialDate;
    if (raw != null && raw.isNotEmpty) {
      final parsed = DateTime.tryParse(raw);
      if (parsed != null) _selectedDate = parsed;
    }
    _loadMealSettings();
  }

  @override
  void didUpdateWidget(covariant MealsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.initialDate != oldWidget.initialDate &&
        widget.initialDate != null &&
        widget.initialDate!.isNotEmpty) {
      final parsed = DateTime.tryParse(widget.initialDate!);
      if (parsed != null) {
        setState(() {
          _selectedDate = parsed;
          _dayTypeOverride = null;
        });
      }
    }
  }

  Future<void> _loadMealSettings() async {
    final repo = ref.read(dataRepositoryProvider);
    final rawTargets = await repo.getSetting('meal_targets');
    final rawPresets = await repo.getSetting('meal_presets');
    if (!mounted) return;
    setState(() {
      if (rawTargets != null) {
        try {
          final map = jsonDecode(rawTargets) as Map<String, dynamic>;
          if (map['training'] is Map<String, dynamic>) {
            _trainingTarget = _MacroTarget.fromJson(
              map['training'] as Map<String, dynamic>,
              _defaultTrainingTarget,
            );
          }
          if (map['rest'] is Map<String, dynamic>) {
            _restTarget = _MacroTarget.fromJson(
              map['rest'] as Map<String, dynamic>,
              _defaultRestTarget,
            );
          }
        } catch (_) {}
      }
      if (rawPresets != null) {
        try {
          final list = jsonDecode(rawPresets) as List<dynamic>;
          _presets = list
              .whereType<Map<String, dynamic>>()
              .map(_MealPreset.fromJson)
              .toList();
        } catch (_) {}
      }
      _loadedSettings = true;
    });
  }

  Future<void> _saveTargets(_MacroTarget training, _MacroTarget rest) async {
    setState(() {
      _trainingTarget = training;
      _restTarget = rest;
    });
    await ref.read(dataRepositoryProvider).setSetting(
          'meal_targets',
          jsonEncode({'training': training.toJson(), 'rest': rest.toJson()}),
        );
  }

  Future<void> _savePresets(List<_MealPreset> next) async {
    setState(() => _presets = next);
    await ref.read(dataRepositoryProvider).setSetting(
          'meal_presets',
          jsonEncode(next.map((e) => e.toJson()).toList()),
        );
  }

  Future<void> _quickLogPreset(_MealPreset preset, String iso) async {
    await ref.read(dataRepositoryProvider).upsertMeal(
          MealLogsCompanion.insert(
            id: 'meal_${_uuid.v4().substring(0, 8)}',
            date: iso,
            name: preset.name,
            mealSlot: Value(preset.mealSlot),
            calories: Value(preset.calories),
            proteinG: Value(preset.proteinG),
            carbsG: Value(preset.carbsG),
            fatG: Value(preset.fatG),
          ),
        );
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Logged "${preset.name}"')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final iso = formatIsoDate(_selectedDate);
    final meals = ref.watch(mealsByDateProvider(iso)).valueOrNull ?? const <MealLog>[];
    final sessions = ref.watch(recentSessionsProvider).valueOrNull ?? const <WorkoutSession>[];
    final savedFoods = ref.watch(savedFoodsProvider);
    ref.watch(foodStaplesCatalogProvider);
    final autoTrainingDay = sessions.any((s) => s.date == iso);
    final isTrainingDay = _dayTypeOverride ?? autoTrainingDay;
    final activeTarget = isTrainingDay ? _trainingTarget : _restTarget;
    final scheme = Theme.of(context).colorScheme;

    final totalCal = meals.fold<int>(0, (s, m) => s + m.calories);
    final totalP = meals.fold<int>(0, (s, m) => s + m.proteinG);
    final totalC = meals.fold<int>(0, (s, m) => s + m.carbsG);
    final totalF = meals.fold<int>(0, (s, m) => s + m.fatG);

    final width = MediaQuery.sizeOf(context).width;
    final layout = LayoutBreakpoints.of(context);
    final isShortLandscape = layout == AppLayoutClass.shortLandscape;
    final isWide = layout != AppLayoutClass.portrait;
    final isTwoColSlots = layout == AppLayoutClass.wideTabletOrDesktop && width >= 1080;

    final dateAndToggle = Row(
      children: [
        IconButton(
          icon: const Icon(Icons.chevron_left),
          onPressed: () => setState(() {
            _selectedDate = _selectedDate.subtract(const Duration(days: 1));
            _dayTypeOverride = null;
          }),
        ),
        Expanded(
          child: InkWell(
            onTap: () async {
              final picked = await showDatePicker(
                context: context,
                initialDate: _selectedDate,
                firstDate: DateTime(2020),
                lastDate: DateTime(2035),
              );
              if (picked != null) {
                setState(() {
                  _selectedDate = picked;
                  _dayTypeOverride = null;
                });
              }
            },
            child: Center(
              child: Column(
                children: [
                  Text(
                    DateFormat('EEE, MMM d').format(_selectedDate),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 4),
                  SegmentedButton<bool>(
                    style: const ButtonStyle(visualDensity: VisualDensity.compact),
                    segments: const [
                      ButtonSegment(value: true, label: Text('Training')),
                      ButtonSegment(value: false, label: Text('Rest')),
                    ],
                    selected: {isTrainingDay},
                    onSelectionChanged: (s) => setState(() => _dayTypeOverride = s.first),
                  ),
                ],
              ),
            ),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.chevron_right),
          onPressed: () => setState(() {
            _selectedDate = _selectedDate.add(const Duration(days: 1));
            _dayTypeOverride = null;
          }),
        ),
      ],
    );

    final dailyMacrosCard = Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Daily Macros (${isTrainingDay ? "Training" : "Rest"})',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                ),
                TextButton(
                  onPressed: () => _showTargetsDialog(context),
                  child: const Text('Targets'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            _MacroBar('Calories', totalCal, activeTarget.cal, 'kcal', scheme.primary),
            _MacroBar('Protein', totalP, activeTarget.p, 'g', const Color(0xFF3FB950)),
            _MacroBar('Carbs', totalC, activeTarget.c, 'g', const Color(0xFFF0B429)),
            _MacroBar('Fat', totalF, activeTarget.f, 'g', const Color(0xFFFF8C42)),
          ],
        ),
      ),
    );

    final adaptiveTdeeCard = Consumer(
      builder: (context, ref, _) {
        final report = ref.watch(adaptiveTdeeProvider);
        final goal = ref.watch(nutritionGoalModeProvider);
        final unit = ref.watch(appPreferencesProvider.select((p) => p.weightUnit));
        final deltaDisp = report.weeklyWeightDeltaKg != null
            ? WorkoutLogic.kgToDisplay(report.weeklyWeightDeltaKg, unit)
            : null;
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(Icons.insights_outlined, size: 18, color: scheme.primary),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Adaptive TDEE',
                        style: Theme.of(context)
                            .textTheme
                            .titleSmall
                            ?.copyWith(fontWeight: FontWeight.w600),
                      ),
                    ),
                    if (report.estimatedTdeeKcal != null)
                      Text(
                        '${report.estimatedTdeeKcal!.round()} kcal/d',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: scheme.primary,
                            ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  report.summaryNote,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
                if (deltaDisp != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    '7-day trend delta: ${deltaDisp >= 0 ? '+' : ''}${deltaDisp.toStringAsFixed(2)} $unit/wk',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ],
                const SizedBox(height: 8),
                SegmentedButton<NutritionGoalMode>(
                  style: const ButtonStyle(visualDensity: VisualDensity.compact),
                  segments: const [
                    ButtonSegment(value: NutritionGoalMode.cut, label: Text('Cut')),
                    ButtonSegment(value: NutritionGoalMode.maintain, label: Text('Maintain')),
                    ButtonSegment(value: NutritionGoalMode.leanBulk, label: Text('Lean Bulk')),
                  ],
                  selected: {goal},
                  onSelectionChanged: (s) =>
                      ref.read(nutritionGoalModeProvider.notifier).state = s.first,
                ),
                if (report.suggestedTargets != null) ...[
                  const SizedBox(height: 8),
                  FilledButton.tonal(
                    onPressed: () {
                      final sg = report.suggestedTargets!;
                      final trainFat = ((sg.trainingCal * 0.25) / 9).round();
                      final restFat = ((sg.restCal * 0.25) / 9).round();
                      final trainCarb =
                          ((sg.trainingCal - sg.proteinG * 4 - trainFat * 9) / 4)
                              .round()
                              .clamp(0, 999);
                      final restCarb =
                          ((sg.restCal - sg.proteinG * 4 - restFat * 9) / 4)
                              .round()
                              .clamp(0, 999);
                      _saveTargets(
                        _MacroTarget(
                          cal: sg.trainingCal,
                          p: sg.proteinG,
                          c: trainCarb,
                          f: trainFat,
                        ),
                        _MacroTarget(
                          cal: sg.restCal,
                          p: sg.proteinG,
                          c: restCarb,
                          f: restFat,
                        ),
                      );
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Applied targets: ${sg.trainingCal} / ${sg.restCal} kcal · ${sg.proteinG}g P',
                          ),
                        ),
                      );
                    },
                    child: Text(
                      'Apply Suggested (${report.suggestedTargets!.trainingCal} / ${report.suggestedTargets!.restCal} kcal)',
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );

    final savedFoodsCard = Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Saved Foods',
                    style: Theme.of(context)
                        .textTheme
                        .titleSmall
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                TextButton.icon(
                  icon: const Icon(Icons.add, size: 16),
                  label: const Text('Save Food'),
                  onPressed: () => _showSaveFoodDialog(context),
                ),
              ],
            ),
            if (savedFoods.isEmpty)
              Text(
                'Save staple shakes or recipes with aliases (e.g., "my whey") for offline Quick Log parsing.',
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: scheme.onSurfaceVariant),
              )
            else
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final sf in savedFoods)
                    InputChip(
                      label: Text('${sf.name} (${sf.calories} kcal)'),
                      onPressed: () => _showLogSavedFoodDialog(context, sf, iso),
                      onDeleted: () =>
                          ref.read(savedFoodsProvider.notifier).deleteFood(sf.id),
                    ),
                ],
              ),
          ],
        ),
      ),
    );

    final presetsWidgets = <Widget>[
      if (_loadedSettings) ...[
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: Text('Quick-Add Presets', style: Theme.of(context).textTheme.titleSmall),
            ),
            TextButton.icon(
              icon: const Icon(Icons.add, size: 16),
              label: const Text('New Preset'),
              onPressed: () => _showAddPresetDialog(context),
            ),
          ],
        ),
        if (_presets.isEmpty)
          Text(
            'Save go-to meals (e.g., Protein Shake, Chicken & Rice) for 1-tap logging.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
          )
        else
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final preset in _presets)
                InputChip(
                  label: Text('${preset.name} (${preset.calories} kcal)'),
                  onPressed: () => _quickLogPreset(preset, iso),
                  onDeleted: () => _savePresets(
                    _presets.where((p) => p.id != preset.id).toList(),
                  ),
                ),
            ],
          ),
      ],
    ];

    Widget buildSlotCard(String slot) {
      final slotMeals = meals.where((m) => m.mealSlot == slot).toList();
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${slot[0].toUpperCase()}${slot.substring(1)}',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
              ),
              if (slotMeals.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    'No entries',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                  ),
                )
              else
                for (final m in slotMeals)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(m.name),
                    subtitle: Text(
                      '${m.calories} kcal · ${m.proteinG}g P / ${m.carbsG}g C / ${m.fatG}g F',
                    ),
                    onTap: () => _showMealSheet(context, iso, existing: m),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline, size: 18),
                      onPressed: () async {
                        final repo = ref.read(dataRepositoryProvider);
                        final messenger = ScaffoldMessenger.of(context);
                        await repo.deleteMeal(m.id);
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text('Deleted "${m.name}"'),
                            action: SnackBarAction(
                              label: 'Undo',
                              onPressed: () => repo.upsertMeal(m.toCompanion(false)),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: LayoutBreakpoints.appBarHeight(context),
        title: const Text('Meal Tracker'),
        actions: [
          IconButton(
            tooltip: 'Quick Log Meal',
            icon: const Icon(Icons.bolt_outlined),
            onPressed: () => showQuickLogSheet(
              context,
              initialMode: QuickLogMode.meal,
              targetDateIso: iso,
            ),
          ),
          IconButton(
            tooltip: 'Edit Macro Targets',
            icon: const Icon(Icons.tune),
            onPressed: () => _showTargetsDialog(context),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('Add Meal'),
        onPressed: () => _showMealSheet(context, iso),
      ),
      body: isWide
          ? SafeArea(
              top: false,
              child: LayoutBuilder(
                builder: (context, constraints) => Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: isShortLandscape
                          ? (constraints.maxWidth * 0.44).clamp(240.0, 390.0)
                          : 390,
                      child: ListView(
                        padding: EdgeInsets.all(isShortLandscape ? 10 : 16),
                        children: [
                          dateAndToggle,
                          const SizedBox(height: 12),
                          dailyMacrosCard,
                          const SizedBox(height: 12),
                          adaptiveTdeeCard,
                          const SizedBox(height: 10),
                          savedFoodsCard,
                          ...presetsWidgets,
                        ],
                      ),
                    ),
                    const VerticalDivider(width: 1),
                    Expanded(
                      child: ListView(
                        padding: EdgeInsets.fromLTRB(
                          isShortLandscape ? 10 : 16,
                          isShortLandscape ? 10 : 16,
                          isShortLandscape ? 10 : 16,
                          84,
                        ),
                        children: [
                          if (isTwoColSlots)
                            for (var i = 0; i < _mealSlots.length; i += 2)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(child: buildSlotCard(_mealSlots[i])),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: i + 1 < _mealSlots.length
                                          ? buildSlotCard(_mealSlots[i + 1])
                                          : const SizedBox.shrink(),
                                    ),
                                  ],
                                ),
                              )
                          else
                            for (final slot in _mealSlots)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: buildSlotCard(slot),
                              ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(14),
              children: [
                dateAndToggle,
                const SizedBox(height: 12),
                dailyMacrosCard,
                const SizedBox(height: 12),
                adaptiveTdeeCard,
                const SizedBox(height: 10),
                savedFoodsCard,
                ...presetsWidgets,
                const SizedBox(height: 12),
                for (final slot in _mealSlots) buildSlotCard(slot),
                const SizedBox(height: 72),
              ],
            ),
    );
  }

  Future<void> _showSaveFoodDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    final aliasesCtrl = TextEditingController();
    final servingCtrl = TextEditingController(text: '1 serving');
    final gramsCtrl = TextEditingController();
    final calCtrl = TextEditingController(text: '120');
    final pCtrl = TextEditingController(text: '24');
    final cCtrl = TextEditingController(text: '3');
    final fCtrl = TextEditingController(text: '1');
    var slot = 'snack';

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Save Custom Food'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Food Name'),
                ),
                TextField(
                  controller: aliasesCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Aliases (comma-separated)',
                    hintText: 'e.g. my whey, protein shake',
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: servingCtrl,
                        decoration: const InputDecoration(labelText: 'Serving Label'),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: gramsCtrl,
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        decoration: const InputDecoration(labelText: 'Grams (opt.)'),
                      ),
                    ),
                  ],
                ),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: calCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'kcal'),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: TextField(
                        controller: pCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'P (g)'),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: TextField(
                        controller: cCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'C (g)'),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: TextField(
                        controller: fCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(labelText: 'F (g)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: slot,
                  decoration: const InputDecoration(labelText: 'Default Slot'),
                  items: [
                    for (final s in _mealSlots)
                      DropdownMenuItem(value: s, child: Text(s)),
                  ],
                  onChanged: (v) => setDlg(() => slot = v ?? 'snack'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Save')),
          ],
        ),
      ),
    );
    if (ok != true || nameCtrl.text.trim().isEmpty) return;
    final aliases = aliasesCtrl.text
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
    await ref.read(savedFoodsProvider.notifier).addFood(
          name: nameCtrl.text.trim(),
          aliases: aliases,
          servingLabel: servingCtrl.text.trim(),
          servingGrams: double.tryParse(gramsCtrl.text.trim()),
          calories: int.tryParse(calCtrl.text.trim()) ?? 0,
          proteinG: int.tryParse(pCtrl.text.trim()) ?? 0,
          carbsG: int.tryParse(cCtrl.text.trim()) ?? 0,
          fatG: int.tryParse(fCtrl.text.trim()) ?? 0,
          defaultSlot: slot,
        );
  }

  Future<void> _showLogSavedFoodDialog(
    BuildContext context,
    SavedFood food,
    String iso,
  ) async {
    var mult = 1.0;
    var slot = food.defaultSlot;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) {
          final scaled = food.scaled(mult);
          return AlertDialog(
            title: Text('Log ${food.name}'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Wrap(
                  spacing: 6,
                  children: [
                    for (final m in const [0.5, 1.0, 1.5, 2.0])
                      ChoiceChip(
                        label: Text('${m == m.roundToDouble() ? m.round() : m}×'),
                        selected: (mult - m).abs() < 0.01,
                        onSelected: (_) => setDlg(() => mult = m),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  '${scaled.calories} kcal · ${scaled.proteinG}g P / ${scaled.carbsG}g C / ${scaled.fatG}g F',
                  style: Theme.of(ctx).textTheme.bodyMedium,
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: slot,
                  decoration: const InputDecoration(labelText: 'Meal Slot'),
                  items: [
                    for (final s in _mealSlots)
                      DropdownMenuItem(value: s, child: Text(s)),
                  ],
                  onChanged: (v) => setDlg(() => slot = v ?? food.defaultSlot),
                ),
              ],
            ),
            actions: [
              TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
              FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Log')),
            ],
          );
        },
      ),
    );
    if (ok != true) return;
    final scaled = food.scaled(mult);
    await ref.read(dataRepositoryProvider).upsertMeal(
          MealLogsCompanion.insert(
            id: 'meal_${_uuid.v4().substring(0, 8)}',
            date: iso,
            name: scaled.name,
            mealSlot: Value(slot),
            calories: Value(scaled.calories),
            proteinG: Value(scaled.proteinG),
            carbsG: Value(scaled.carbsG),
            fatG: Value(scaled.fatG),
          ),
        );
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Logged "${scaled.name}" (${scaled.servingLabel})')),
      );
    }
  }

  Future<void> _showTargetsDialog(BuildContext context) async {
    final tCal = TextEditingController(text: '${_trainingTarget.cal}');
    final tP = TextEditingController(text: '${_trainingTarget.p}');
    final tC = TextEditingController(text: '${_trainingTarget.c}');
    final tF = TextEditingController(text: '${_trainingTarget.f}');
    final rCal = TextEditingController(text: '${_restTarget.cal}');
    final rP = TextEditingController(text: '${_restTarget.p}');
    final rC = TextEditingController(text: '${_restTarget.c}');
    final rF = TextEditingController(text: '${_restTarget.f}');

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Daily Macro Targets'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Training Day', style: Theme.of(ctx).textTheme.titleSmall),
              const SizedBox(height: 6),
              _macroFieldsRow(tCal, tP, tC, tF),
              const SizedBox(height: 14),
              Text('Rest Day', style: Theme.of(ctx).textTheme.titleSmall),
              const SizedBox(height: 6),
              _macroFieldsRow(rCal, rP, rC, rF),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Save')),
        ],
      ),
    );

    if (saved == true) {
      await _saveTargets(
        _MacroTarget(
          cal: int.tryParse(tCal.text.trim()) ?? _trainingTarget.cal,
          p: int.tryParse(tP.text.trim()) ?? _trainingTarget.p,
          c: int.tryParse(tC.text.trim()) ?? _trainingTarget.c,
          f: int.tryParse(tF.text.trim()) ?? _trainingTarget.f,
        ),
        _MacroTarget(
          cal: int.tryParse(rCal.text.trim()) ?? _restTarget.cal,
          p: int.tryParse(rP.text.trim()) ?? _restTarget.p,
          c: int.tryParse(rC.text.trim()) ?? _restTarget.c,
          f: int.tryParse(rF.text.trim()) ?? _restTarget.f,
        ),
      );
    }
  }

  Widget _macroFieldsRow(
    TextEditingController cal,
    TextEditingController p,
    TextEditingController c,
    TextEditingController f, {
    String calLabel = 'Cal',
  }) {
    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: cal,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(labelText: calLabel, border: const OutlineInputBorder(), isDense: true),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: TextField(
            controller: p,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'P', border: OutlineInputBorder(), isDense: true),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: TextField(
            controller: c,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'C', border: OutlineInputBorder(), isDense: true),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: TextField(
            controller: f,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'F', border: OutlineInputBorder(), isDense: true),
          ),
        ),
      ],
    );
  }

  Future<void> _showAddPresetDialog(BuildContext context) async {
    final nameCtrl = TextEditingController();
    final calCtrl = TextEditingController();
    final pCtrl = TextEditingController();
    final cCtrl = TextEditingController();
    final fCtrl = TextEditingController();
    var slot = 'snack';

    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text('New Quick-Add Preset'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                  labelText: 'Preset Name (e.g. Protein Shake)',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                children: [
                  for (final s in _mealSlots)
                    ChoiceChip(
                      label: Text('${s[0].toUpperCase()}${s.substring(1)}'),
                      selected: slot == s,
                      onSelected: (_) => setDialogState(() => slot = s),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              _macroFieldsRow(calCtrl, pCtrl, cCtrl, fCtrl),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.of(ctx).pop(true), child: const Text('Save')),
          ],
        ),
      ),
    );
    if (saved != true || nameCtrl.text.trim().isEmpty) return;
    final p = int.tryParse(pCtrl.text.trim()) ?? 0;
    final c = int.tryParse(cCtrl.text.trim()) ?? 0;
    final f = int.tryParse(fCtrl.text.trim()) ?? 0;
    final cal = int.tryParse(calCtrl.text.trim()) ?? (p * 4 + c * 4 + f * 9);
    await _savePresets([
      ..._presets,
      _MealPreset(
        id: 'mp_${_uuid.v4().substring(0, 6)}',
        name: nameCtrl.text.trim(),
        mealSlot: slot,
        calories: cal,
        proteinG: p,
        carbsG: c,
        fatG: f,
      ),
    ]);
  }

  Future<void> _showMealSheet(
    BuildContext context,
    String iso, {
    MealLog? existing,
  }) async {
    final nameCtrl = TextEditingController(text: existing?.name ?? '');
    final calCtrl = TextEditingController(text: existing != null ? '${existing.calories}' : '');
    final pCtrl = TextEditingController(text: existing != null ? '${existing.proteinG}' : '');
    final cCtrl = TextEditingController(text: existing != null ? '${existing.carbsG}' : '');
    final fCtrl = TextEditingController(text: existing != null ? '${existing.fatG}' : '');
    final stapleSearchCtrl = TextEditingController();
    var slot = existing?.mealSlot ?? 'breakfast';
    var multiplier = 1.0;
    FoodStapleItem? selectedStaple;
    final staples = ref.read(foodStaplesCatalogProvider).valueOrNull ?? const <FoodStapleItem>[];

    void applyStaple(FoodStapleItem item, double mult) {
      final scaled = item.scale(mult);
      nameCtrl.text = mult == 1.0 ? scaled.name : '${scaled.name} (${scaled.servingLabel})';
      calCtrl.text = '${scaled.calories}';
      pCtrl.text = '${scaled.proteinG}';
      cCtrl.text = '${scaled.carbsG}';
      fCtrl.text = '${scaled.fatG}';
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final q = stapleSearchCtrl.text.trim();
          final matches = q.isEmpty
              ? const <FoodStapleItem>[]
              : FoodStaplesEngine.search(staples, q, limit: 6);
          return Padding(
            padding: EdgeInsets.only(
              left: 16,
              right: 16,
              top: 8,
              bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          existing == null ? 'Add Meal' : 'Edit Meal',
                          style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Barcode Lookup',
                        icon: const Icon(Icons.qr_code_scanner),
                        onPressed: () async {
                          final codeCtrl = TextEditingController();
                          final code = await showDialog<String>(
                            context: ctx,
                            builder: (dCtx) => AlertDialog(
                              title: const Text('Lookup Barcode'),
                              content: TextField(
                                controller: codeCtrl,
                                autofocus: true,
                                keyboardType: TextInputType.number,
                                decoration: const InputDecoration(
                                  labelText: 'UPC / EAN barcode',
                                  border: OutlineInputBorder(),
                                ),
                              ),
                              actions: [
                                TextButton(
                                  onPressed: () => Navigator.of(dCtx).pop(),
                                  child: const Text('Cancel'),
                                ),
                                FilledButton(
                                  onPressed: () =>
                                      Navigator.of(dCtx).pop(codeCtrl.text.trim()),
                                  child: const Text('Lookup'),
                                ),
                              ],
                            ),
                          );
                          if (code == null || code.isEmpty) return;
                          final hit = await ref
                              .read(barcodeFoodServiceProvider)
                              .lookup(
                                barcode: code,
                                staples: staples,
                                repo: ref.read(dataRepositoryProvider),
                              );
                          if (!ctx.mounted) return;
                          if (hit != null) {
                            setSheetState(() {
                              selectedStaple = hit;
                              multiplier = 1.0;
                              applyStaple(hit, 1.0);
                            });
                          } else {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('No food found for barcode $code.')),
                            );
                          }
                        },
                      ),
                    ],
                  ),
                  if (existing == null && staples.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    TextField(
                      controller: stapleSearchCtrl,
                      decoration: const InputDecoration(
                        prefixIcon: Icon(Icons.search, size: 18),
                        hintText: 'Search offline food staples…',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onChanged: (_) => setSheetState(() {}),
                    ),
                    if (matches.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      for (final item in matches)
                        ListTile(
                          dense: true,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 4),
                          title: Text(item.name),
                          subtitle: Text(
                            '${item.servingLabel} · ${item.calories} kcal · '
                            '${item.proteinG}P/${item.carbsG}C/${item.fatG}F',
                          ),
                          onTap: () => setSheetState(() {
                            selectedStaple = item;
                            multiplier = 1.0;
                            stapleSearchCtrl.clear();
                            applyStaple(item, 1.0);
                          }),
                        ),
                    ],
                    if (selectedStaple != null) ...[
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        children: [
                          for (final mult in const [0.5, 1.0, 1.5, 2.0])
                            ChoiceChip(
                              label: Text('${mult == mult.roundToDouble() ? mult.round() : mult}×'),
                              selected: (multiplier - mult).abs() < 0.01,
                              onSelected: (_) => setSheetState(() {
                                multiplier = mult;
                                applyStaple(selectedStaple!, mult);
                              }),
                            ),
                        ],
                      ),
                    ],
                  ],
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final s in _mealSlots)
                        ChoiceChip(
                          label: Text('${s[0].toUpperCase()}${s.substring(1)}'),
                          selected: slot == s,
                          onSelected: (_) => setSheetState(() => slot = s),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Meal Name',
                      border: OutlineInputBorder(),
                      isDense: true,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _macroFieldsRow(calCtrl, pCtrl, cCtrl, fCtrl, calLabel: 'Calories'),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () async {
                      final name = nameCtrl.text.trim();
                      if (name.isEmpty) return;
                      final p = int.tryParse(pCtrl.text.trim()) ?? 0;
                      final c = int.tryParse(cCtrl.text.trim()) ?? 0;
                      final f = int.tryParse(fCtrl.text.trim()) ?? 0;
                      final cal = int.tryParse(calCtrl.text.trim()) ?? (p * 4 + c * 4 + f * 9);
                      await ref.read(dataRepositoryProvider).upsertMeal(
                            MealLogsCompanion.insert(
                              id: existing?.id ?? 'meal_${_uuid.v4().substring(0, 8)}',
                              date: existing?.date ?? iso,
                              name: name,
                              mealSlot: Value(slot),
                              calories: Value(cal),
                              proteinG: Value(p),
                              carbsG: Value(c),
                              fatG: Value(f),
                            ),
                          );
                      if (ctx.mounted) Navigator.of(ctx).pop();
                    },
                    child: Text(existing == null ? 'Save Meal' : 'Update Meal'),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _MacroBar extends StatelessWidget {
  const _MacroBar(this.label, this.value, this.target, this.unit, this.color);

  final String label;
  final int value;
  final int target;
  final String unit;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final pct = target > 0 ? (value / target).clamp(0.0, 1.0) : 0.0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(label, style: Theme.of(context).textTheme.bodySmall),
              Text('$value / $target $unit', style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
          const SizedBox(height: 3),
          LinearProgressIndicator(value: pct, color: color, minHeight: 6),
        ],
      ),
    );
  }
}
