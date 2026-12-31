import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/data_repository.dart';
import '../engine/trend_models.dart';
import 'app_providers.dart';

class TrendsLayoutState {
  final TrendTimeframe timeframe;
  final List<TrendCardConfig> cards;
  final List<CustomTrendPreset> customPresets;
  final String? activePresetId;
  final bool showChartLabels;

  const TrendsLayoutState({
    this.timeframe = TrendTimeframe.m3,
    this.cards = const [],
    this.customPresets = const [],
    this.activePresetId,
    this.showChartLabels = false,
  });

  List<CustomTrendPreset> get allPresets => [
        ...kBuiltInTrendPresets,
        ...customPresets,
      ];

  int get activePresetIndex {
    if (activePresetId == null) return -1;
    return allPresets.indexWhere((p) => p.id == activePresetId);
  }

  String get activePresetName {
    final idx = activePresetIndex;
    if (idx >= 0) return allPresets[idx].name;
    return 'Custom Layout';
  }

  TrendsLayoutState copyWith({
    TrendTimeframe? timeframe,
    List<TrendCardConfig>? cards,
    List<CustomTrendPreset>? customPresets,
    String? activePresetId,
    bool clearActivePreset = false,
    bool? showChartLabels,
  }) =>
      TrendsLayoutState(
        timeframe: timeframe ?? this.timeframe,
        cards: cards ?? this.cards,
        customPresets: customPresets ?? this.customPresets,
        activePresetId:
            clearActivePreset ? null : (activePresetId ?? this.activePresetId),
        showChartLabels: showChartLabels ?? this.showChartLabels,
      );
}

class TrendsLayoutNotifier extends StateNotifier<TrendsLayoutState> {
  TrendsLayoutNotifier(this._repo)
      : super(
          TrendsLayoutState(
            cards: kBuiltInTrendPresets.first.cards,
            activePresetId: kBuiltInTrendPresets.first.id,
          ),
        ) {
    _load();
  }

  final DataRepository _repo;

  Future<void> _load() async {
    final tfRaw = await _repo.getSetting('trendTimeframe');
    final cardsRaw = await _repo.getSetting('trendCards');
    final presetsRaw = await _repo.getSetting('customTrendPresets');
    final activeIdRaw = await _repo.getSetting('activeTrendPresetId');
    final showLabelsRaw = await _repo.getSetting('trendShowLabels');

    var next = state;
    if (showLabelsRaw != null) {
      final clean = showLabelsRaw.replaceAll('"', '').trim().toLowerCase();
      if (clean == 'true' || clean == 'false') {
        next = next.copyWith(showChartLabels: clean == 'true');
      }
    }
    if (tfRaw != null) {
      next = next.copyWith(timeframe: TrendTimeframe.fromName(tfRaw.replaceAll('"', '')));
    }
    if (presetsRaw != null) {
      try {
        final list = (jsonDecode(presetsRaw) as List<dynamic>)
            .map((e) => CustomTrendPreset.fromJson(e as Map<String, dynamic>))
            .toList();
        next = next.copyWith(customPresets: list);
      } catch (_) {}
    }
    if (cardsRaw != null) {
      try {
        final list = (jsonDecode(cardsRaw) as List<dynamic>)
            .map((e) => TrendCardConfig.fromJson(e as Map<String, dynamic>))
            .toList();
        if (list.isNotEmpty) next = next.copyWith(cards: list);
      } catch (_) {}
    }
    if (activeIdRaw != null) {
      final decoded = activeIdRaw.replaceAll('"', '');
      if (decoded.isEmpty || decoded == 'null') {
        next = next.copyWith(clearActivePreset: true);
      } else {
        next = next.copyWith(activePresetId: decoded);
      }
    }
    if (mounted) state = next;
  }

  Future<void> setTimeframe(TrendTimeframe tf) async {
    state = state.copyWith(timeframe: tf);
    await _repo.setSetting('trendTimeframe', jsonEncode(tf.name));
  }

  Future<void> setShowChartLabels(bool show) async {
    state = state.copyWith(showChartLabels: show);
    await _repo.setSetting('trendShowLabels', jsonEncode(show));
  }

  Future<void> toggleShowChartLabels() =>
      setShowChartLabels(!state.showChartLabels);

  Future<void> addCard(TrendCardConfig card) async {
    state = state.copyWith(cards: [...state.cards, card], clearActivePreset: true);
    await _saveCards();
    await _saveActivePresetId(null);
  }

  Future<void> updateCard(TrendCardConfig updated) async {
    state = state.copyWith(
      cards: [for (final c in state.cards) c.id == updated.id ? updated : c],
      clearActivePreset: true,
    );
    await _saveCards();
    await _saveActivePresetId(null);
  }

  Future<TrendCardConfig?> removeCard(String id) async {
    final idx = state.cards.indexWhere((c) => c.id == id);
    if (idx < 0) return null;
    final removed = state.cards[idx];
    final next = List<TrendCardConfig>.from(state.cards)..removeAt(idx);
    state = state.copyWith(cards: next, clearActivePreset: true);
    await _saveCards();
    await _saveActivePresetId(null);
    return removed;
  }

  Future<void> reorderCards(int oldIndex, int newIndex) async {
    final list = List<TrendCardConfig>.from(state.cards);
    if (newIndex > oldIndex) newIndex--;
    final item = list.removeAt(oldIndex);
    list.insert(newIndex, item);
    state = state.copyWith(cards: list, clearActivePreset: true);
    await _saveCards();
    await _saveActivePresetId(null);
  }

  Future<void> applyPreset(List<TrendCardConfig> cards, {String? presetId}) async {
    String? resolvedId = presetId;
    if (resolvedId == null) {
      final sig = cards.map((c) => c.id).join(',');
      for (final p in state.allPresets) {
        if (p.cards.map((c) => c.id).join(',') == sig) {
          resolvedId = p.id;
          break;
        }
      }
    }
    state = state.copyWith(
      cards: List<TrendCardConfig>.from(cards),
      activePresetId: resolvedId,
      clearActivePreset: resolvedId == null,
    );
    await _saveCards();
    await _saveActivePresetId(resolvedId);
  }

  Future<void> cyclePreset(int delta) async {
    final all = state.allPresets;
    if (all.isEmpty) return;
    final cur = state.activePresetIndex;
    final nextIdx = cur < 0
        ? (delta >= 0 ? 0 : all.length - 1)
        : (cur + delta) % all.length;
    final normalizedIdx = nextIdx < 0 ? nextIdx + all.length : nextIdx;
    final target = all[normalizedIdx];
    await applyPreset(target.cards, presetId: target.id);
  }

  Future<void> saveCustomPreset(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final preset = CustomTrendPreset(
      id: 'preset_${DateTime.now().millisecondsSinceEpoch}',
      name: trimmed,
      cards: state.cards,
    );
    state = state.copyWith(
      customPresets: [...state.customPresets, preset],
      activePresetId: preset.id,
    );
    await _repo.setSetting(
      'customTrendPresets',
      jsonEncode(state.customPresets.map((p) => p.toJson()).toList()),
    );
    await _saveActivePresetId(preset.id);
  }

  Future<void> deleteCustomPreset(String id) async {
    final wasActive = state.activePresetId == id;
    state = state.copyWith(
      customPresets: state.customPresets.where((p) => p.id != id).toList(),
      clearActivePreset: wasActive,
    );
    await _repo.setSetting(
      'customTrendPresets',
      jsonEncode(state.customPresets.map((p) => p.toJson()).toList()),
    );
    if (wasActive) await _saveActivePresetId(null);
  }

  Future<void> _saveCards() => _repo.setSetting(
        'trendCards',
        jsonEncode(state.cards.map((c) => c.toJson()).toList()),
      );

  Future<void> _saveActivePresetId(String? id) => _repo.setSetting(
        'activeTrendPresetId',
        jsonEncode(id ?? ''),
      );
}

final trendsLayoutProvider =
    StateNotifierProvider<TrendsLayoutNotifier, TrendsLayoutState>((ref) {
  return TrendsLayoutNotifier(ref.watch(dataRepositoryProvider));
});
