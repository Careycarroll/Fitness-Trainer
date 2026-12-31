import 'package:flutter/material.dart';

import '../../../data/assets/exercise_def.dart';
import '../../../engine/trend_models.dart';

Future<TrendCardConfig?> showAddTrendCardSheet(
  BuildContext context, {
  required Map<String, ExerciseDef> exercises,
}) {
  return showModalBottomSheet<TrendCardConfig>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => _TrendCardEditorContent(exercises: exercises),
  );
}

Future<TrendCardConfig?> showEditTrendCardSheet(
  BuildContext context, {
  required TrendCardConfig existing,
  required Map<String, ExerciseDef> exercises,
}) {
  return showModalBottomSheet<TrendCardConfig>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) => _TrendCardEditorContent(existing: existing, exercises: exercises),
  );
}

class _TrendCardEditorContent extends StatefulWidget {
  const _TrendCardEditorContent({this.existing, required this.exercises});
  final TrendCardConfig? existing;
  final Map<String, ExerciseDef> exercises;

  @override
  State<_TrendCardEditorContent> createState() => _TrendCardEditorContentState();
}

class _TrendCardEditorContentState extends State<_TrendCardEditorContent> {
  late TrendCardType _type;
  late String _chartStyle;
  late String _metric;
  late String _exerciseId;
  bool? _showLabels;

  @override
  void initState() {
    super.initState();
    _type = widget.existing?.type ?? TrendCardType.exercise;
    _chartStyle = widget.existing?.chartStyle ?? 'auto';
    _metric = widget.existing?.metric ?? _defaultMetric(_type);
    _exerciseId = widget.existing?.exerciseId ?? 'back-squat';
    _showLabels = widget.existing?.showLabels;
  }

  String _defaultMetric(TrendCardType t) => switch (t) {
        TrendCardType.exercise => 'e1rm',
        TrendCardType.muscle => 'sets',
        TrendCardType.training => 'workouts',
        TrendCardType.measurement => 'weight',
        TrendCardType.nutrition => 'calories',
      };

  List<String> _metricsFor(TrendCardType t) => switch (t) {
        TrendCardType.exercise => const ['e1rm', 'best_weight', 'volume', 'reps', 'rir'],
        TrendCardType.muscle => const ['sets'],
        TrendCardType.training => const ['workouts', 'tonnage', 'rep_ranges', 'rir_zones', 'intensity_hist'],
        TrendCardType.measurement => const ['weight'],
        TrendCardType.nutrition => const ['calories', 'protein', 'macro_adherence', 'adaptive_tdee'],
      };

  @override
  Widget build(BuildContext context) {
    final styles = kAllowedChartStyles[_type] ?? const ['auto'];
    final exList = widget.exercises.values.toList()..sort((a, b) => a.name.compareTo(b.name));

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.existing == null ? 'Add Trend Card' : 'Edit Trend Card',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              children: [
                for (final t in TrendCardType.values)
                  ChoiceChip(
                    label: Text(t.label),
                    selected: _type == t,
                    onSelected: (_) => setState(() {
                      _type = t;
                      _metric = _defaultMetric(t);
                      _chartStyle = 'auto';
                    }),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text('Chart Style', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final s in styles)
                  ChoiceChip(
                    label: Text(s.replaceAll('_', ' ')),
                    selected: _chartStyle == s,
                    onSelected: (_) => setState(() => _chartStyle = s),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            Text('Metric', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              children: [
                for (final m in _metricsFor(_type))
                  ChoiceChip(
                    label: Text(m.replaceAll('_', ' ')),
                    selected: _metric == m,
                    onSelected: (_) => setState(() => _metric = m),
                  ),
              ],
            ),
            if (_type == TrendCardType.exercise && exList.isNotEmpty) ...[
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: exList.any((e) => e.id == _exerciseId) ? _exerciseId : exList.first.id,
                decoration: const InputDecoration(
                  labelText: 'Exercise',
                  border: OutlineInputBorder(),
                  isDense: true,
                ),
                items: exList
                    .take(60)
                    .map((e) => DropdownMenuItem(value: e.id, child: Text(e.name)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _exerciseId = v);
                },
              ),
            ],
            const SizedBox(height: 10),
            Text('Axis Labels', style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              children: [
                ChoiceChip(
                  label: const Text('Default'),
                  selected: _showLabels == null,
                  onSelected: (_) => setState(() => _showLabels = null),
                ),
                ChoiceChip(
                  label: const Text('Show'),
                  selected: _showLabels == true,
                  onSelected: (_) => setState(() => _showLabels = true),
                ),
                ChoiceChip(
                  label: const Text('Hide'),
                  selected: _showLabels == false,
                  onSelected: (_) => setState(() => _showLabels = false),
                ),
              ],
            ),
            const SizedBox(height: 14),
            FilledButton(
              onPressed: () {
                final card = TrendCardConfig(
                  id: widget.existing?.id ?? 'card_${DateTime.now().microsecondsSinceEpoch}',
                  type: _type,
                  exerciseId: _exerciseId,
                  metric: _metric,
                  chartStyle: _chartStyle,
                  overlayMetric: widget.existing?.overlayMetric,
                  showLabels: _showLabels,
                );
                Navigator.of(context).pop(card);
              },
              child: Text(widget.existing == null ? 'Add Card' : 'Save Changes'),
            ),
          ],
        ),
      ),
    );
  }
}

Future<void> showTrendPresetsSheet(
  BuildContext context, {
  required List<CustomTrendPreset> customPresets,
  required ValueChanged<List<TrendCardConfig>> onApplyPreset,
  required ValueChanged<String> onSaveCustomPreset,
  required ValueChanged<String> onDeleteCustomPreset,
}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (ctx) {
      final ctrl = TextEditingController();
      return SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Dashboard Presets',
                style: Theme.of(ctx).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              for (final p in kBuiltInTrendPresets)
                ListTile(
                  dense: true,
                  title: Text(p.name),
                  subtitle: Text('${p.cards.length} cards'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    onApplyPreset(p.cards);
                    Navigator.of(ctx).pop();
                  },
                ),
              if (customPresets.isNotEmpty) ...[
                const Divider(),
                Text('Saved Presets', style: Theme.of(ctx).textTheme.labelLarge),
                for (final p in customPresets)
                  ListTile(
                    dense: true,
                    title: Text(p.name),
                    subtitle: Text('${p.cards.length} cards'),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete_outline),
                      onPressed: () => onDeleteCustomPreset(p.id),
                    ),
                    onTap: () {
                      onApplyPreset(p.cards);
                      Navigator.of(ctx).pop();
                    },
                  ),
              ],
              const Divider(),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: ctrl,
                      decoration: const InputDecoration(
                        hintText: 'Save current layout as…',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  FilledButton(
                    onPressed: () {
                      if (ctrl.text.trim().isNotEmpty) {
                        onSaveCustomPreset(ctrl.text.trim());
                        Navigator.of(ctx).pop();
                      }
                    },
                    child: const Text('Save'),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
    },
  );
}
