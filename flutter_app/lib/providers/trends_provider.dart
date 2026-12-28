import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/repositories/data_repository.dart';
import '../engine/trend_models.dart';
import 'app_providers.dart';

class TrendsLayoutState {
  final TrendTimeframe timeframe;
  final List<TrendCardConfig> cards;
  final List<CustomTrendPreset> customPresets;

  const TrendsLayoutState({
    this.timeframe = TrendTimeframe.m3,
    this.cards = const [],
    this.customPresets = const [],
  });

  TrendsLayoutState copyWith({
    TrendTimeframe? timeframe,
    List<TrendCardConfig>? cards,
    List<CustomTrendPreset>? customPresets,
  }) =>
      TrendsLayoutState(
        timeframe: timeframe ?? this.timeframe,
        cards: cards ?? this.cards,
        customPresets: customPresets ?? this.customPresets,
      );
}

class TrendsLayoutNotifier extends StateNotifier<TrendsLayoutState> {
  TrendsLayoutNotifier(this._repo)
      : super(TrendsLayoutState(cards: kBuiltInTrendPresets.first.cards)) {
    _load();
  }

  final DataRepository _repo;

  Future<void> _load() async {
    final tfRaw = await _repo.getSetting('trendTimeframe');
    final cardsRaw = await _repo.getSetting('trendCards');
    final presetsRaw = await _repo.getSetting('customTrendPresets');

    var next = state;
    if (tfRaw != null) {
      next = next.copyWith(timeframe: TrendTimeframe.fromName(tfRaw.replaceAll('"', '')));
    }
    if (cardsRaw != null) {
      try {
        final list = (jsonDecode(cardsRaw) as List<dynamic>)
            .map((e) => TrendCardConfig.fromJson(e as Map<String, dynamic>))
            .toList();
        if (list.isNotEmpty) next = next.copyWith(cards: list);
      } catch (_) {}
    }
    if (presetsRaw != null) {
      try {
        final list = (jsonDecode(presetsRaw) as List<dynamic>)
            .map((e) => CustomTrendPreset.fromJson(e as Map<String, dynamic>))
            .toList();
        next = next.copyWith(customPresets: list);
      } catch (_) {}
    }
    if (mounted) state = next;
  }

  Future<void> setTimeframe(TrendTimeframe tf) async {
    state = state.copyWith(timeframe: tf);
    await _repo.setSetting('trendTimeframe', jsonEncode(tf.name));
  }

  Future<void> addCard(TrendCardConfig card) async {
    state = state.copyWith(cards: [...state.cards, card]);
    await _saveCards();
  }

  Future<void> updateCard(TrendCardConfig updated) async {
    state = state.copyWith(
      cards: [for (final c in state.cards) c.id == updated.id ? updated : c],
    );
    await _saveCards();
  }

  Future<TrendCardConfig?> removeCard(String id) async {
    final idx = state.cards.indexWhere((c) => c.id == id);
    if (idx < 0) return null;
    final removed = state.cards[idx];
    final next = List<TrendCardConfig>.from(state.cards)..removeAt(idx);
    state = state.copyWith(cards: next);
    await _saveCards();
    return removed;
  }

  Future<void> reorderCards(int oldIndex, int newIndex) async {
    final list = List<TrendCardConfig>.from(state.cards);
    if (newIndex > oldIndex) newIndex--;
    final item = list.removeAt(oldIndex);
    list.insert(newIndex, item);
    state = state.copyWith(cards: list);
    await _saveCards();
  }

  Future<void> applyPreset(List<TrendCardConfig> cards) async {
    state = state.copyWith(cards: List<TrendCardConfig>.from(cards));
    await _saveCards();
  }

  Future<void> saveCustomPreset(String name) async {
    final trimmed = name.trim();
    if (trimmed.isEmpty) return;
    final preset = CustomTrendPreset(
      id: 'preset_${DateTime.now().millisecondsSinceEpoch}',
      name: trimmed,
      cards: state.cards,
    );
    state = state.copyWith(customPresets: [...state.customPresets, preset]);
    await _repo.setSetting(
      'customTrendPresets',
      jsonEncode(state.customPresets.map((p) => p.toJson()).toList()),
    );
  }

  Future<void> deleteCustomPreset(String id) async {
    state = state.copyWith(
      customPresets: state.customPresets.where((p) => p.id != id).toList(),
    );
    await _repo.setSetting(
      'customTrendPresets',
      jsonEncode(state.customPresets.map((p) => p.toJson()).toList()),
    );
  }

  Future<void> _saveCards() => _repo.setSetting(
        'trendCards',
        jsonEncode(state.cards.map((c) => c.toJson()).toList()),
      );
}

final trendsLayoutProvider =
    StateNotifierProvider<TrendsLayoutNotifier, TrendsLayoutState>((ref) {
  return TrendsLayoutNotifier(ref.watch(dataRepositoryProvider));
});
