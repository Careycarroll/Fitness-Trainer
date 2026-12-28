import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

import '../../data/db/app_database.dart';
import '../../providers/app_providers.dart';
import '../../providers/feature_providers.dart';
import '../../providers/session_providers.dart';

const _uuid = Uuid();
const List<String> _mealSlots = ['breakfast', 'lunch', 'dinner', 'snack'];

class MealsScreen extends ConsumerStatefulWidget {
  const MealsScreen({super.key});

  @override
  ConsumerState<MealsScreen> createState() => _MealsScreenState();
}

class _MealsScreenState extends ConsumerState<MealsScreen> {
  DateTime _selectedDate = DateTime.now();

  @override
  Widget build(BuildContext context) {
    final iso = formatIsoDate(_selectedDate);
    final meals = ref.watch(mealsByDateProvider(iso)).valueOrNull ?? const <MealLog>[];
    final sessions = ref.watch(recentSessionsProvider).valueOrNull ?? const <WorkoutSession>[];
    final isTrainingDay = sessions.any((s) => s.date == iso);
    final scheme = Theme.of(context).colorScheme;

    final totalCal = meals.fold<int>(0, (s, m) => s + m.calories);
    final totalP = meals.fold<int>(0, (s, m) => s + m.proteinG);
    final totalC = meals.fold<int>(0, (s, m) => s + m.carbsG);
    final totalF = meals.fold<int>(0, (s, m) => s + m.fatG);

    const targetCal = 2400;
    const targetP = 180;
    const targetC = 250;
    const targetF = 70;

    return Scaffold(
      appBar: AppBar(title: const Text('Meal Tracker')),
      floatingActionButton: FloatingActionButton.extended(
        icon: const Icon(Icons.add),
        label: const Text('Add Meal'),
        onPressed: () => _showAddMealSheet(context, iso),
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Row(
            children: [
              IconButton(
                icon: const Icon(Icons.chevron_left),
                onPressed: () => setState(
                  () => _selectedDate = _selectedDate.subtract(const Duration(days: 1)),
                ),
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
                    if (picked != null) setState(() => _selectedDate = picked);
                  },
                  child: Center(
                    child: Column(
                      children: [
                        Text(
                          DateFormat('EEE, MMM d').format(_selectedDate),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: isTrainingDay
                                ? scheme.primary.withValues(alpha: 0.2)
                                : scheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            isTrainingDay ? 'Training Day' : 'Rest Day',
                            style: Theme.of(context).textTheme.labelSmall?.copyWith(
                                  color: isTrainingDay
                                      ? scheme.primary
                                      : scheme.onSurfaceVariant,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              IconButton(
                icon: const Icon(Icons.chevron_right),
                onPressed: () => setState(
                  () => _selectedDate = _selectedDate.add(const Duration(days: 1)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Daily Macros', style: Theme.of(context).textTheme.titleSmall),
                  const SizedBox(height: 8),
                  _MacroBar('Calories', totalCal, targetCal, 'kcal', scheme.primary),
                  _MacroBar('Protein', totalP, targetP, 'g', const Color(0xFF3FB950)),
                  _MacroBar('Carbs', totalC, targetC, 'g', const Color(0xFFF0B429)),
                  _MacroBar('Fat', totalF, targetF, 'g', const Color(0xFFFF8C42)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          for (final slot in _mealSlots) ...[
            Builder(builder: (_) {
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
            }),
          ],
        ],
      ),
    );
  }

  Future<void> _showAddMealSheet(BuildContext context, String iso) async {
    final nameCtrl = TextEditingController();
    final calCtrl = TextEditingController();
    final pCtrl = TextEditingController();
    final cCtrl = TextEditingController();
    final fCtrl = TextEditingController();
    var slot = 'breakfast';

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => Padding(
          padding: EdgeInsets.only(
            left: 16,
            right: 16,
            top: 8,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Add Meal',
                style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                children: [
                  for (final s in _mealSlots)
                    ChoiceChip(
                      label: Text('${s[0].toUpperCase()}${s.substring(1)}'),
                      selected: slot == s,
                      onSelected: (_) => setState(() => slot = s),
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
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: calCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'Calories',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: pCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'P (g)',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: cCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'C (g)',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: fCtrl,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(
                        labelText: 'F (g)',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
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
                          id: 'meal_${_uuid.v4().substring(0, 8)}',
                          date: iso,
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
                child: const Text('Save Meal'),
              ),
            ],
          ),
        ),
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
