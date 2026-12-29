import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

import '../data/repositories/data_repository.dart';
import '../engine/saved_food.dart';
import 'app_providers.dart';

const _uuid = Uuid();

class SavedFoodsNotifier extends StateNotifier<List<SavedFood>> {
  SavedFoodsNotifier(this._repo) : super(const []) {
    _ready = _load();
  }

  static const String storageKey = 'saved_foods';

  final DataRepository _repo;
  late final Future<void> _ready;

  Future<void> get ready => _ready;

  Future<void> _load() async {
    final raw = await _repo.getSetting(storageKey);
    if (raw == null || raw.trim().isEmpty) return;
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      if (mounted) {
        state = list
            .whereType<Map>()
            .map((e) => SavedFood.fromJson(
                  e.map((k, v) => MapEntry(k.toString(), v)),
                ))
            .where((f) => f.id.isNotEmpty && f.name.isNotEmpty)
            .toList();
      }
    } catch (_) {}
  }

  Future<void> _save() => _repo.setSetting(
        storageKey,
        jsonEncode(state.map((f) => f.toJson()).toList()),
      );

  Future<SavedFood> addFood({
    required String name,
    List<String> aliases = const [],
    String servingLabel = '1 serving',
    double? servingGrams,
    required int calories,
    required int proteinG,
    required int carbsG,
    required int fatG,
    String defaultSlot = 'snack',
  }) async {
    await _ready;
    final food = SavedFood(
      id: 'sf_${_uuid.v4().substring(0, 8)}',
      name: name.trim(),
      aliases: aliases.map((a) => a.trim()).where((a) => a.isNotEmpty).toList(),
      servingLabel: servingLabel.trim().isEmpty ? '1 serving' : servingLabel.trim(),
      servingGrams: servingGrams,
      calories: calories,
      proteinG: proteinG,
      carbsG: carbsG,
      fatG: fatG,
      defaultSlot: defaultSlot,
    );
    state = [food, ...state];
    await _save();
    return food;
  }

  Future<void> updateFood(SavedFood updated) async {
    await _ready;
    state = [
      for (final f in state) f.id == updated.id ? updated : f,
    ];
    await _save();
  }

  Future<void> deleteFood(String id) async {
    await _ready;
    state = state.where((f) => f.id != id).toList();
    await _save();
  }

  SavedFood? findBestMatch(String query) {
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return null;
    for (final f in state) {
      if (f.name.toLowerCase() == q || f.aliases.any((a) => a.toLowerCase() == q)) {
        return f;
      }
    }
    for (final f in state) {
      if (f.matchesQuery(q)) return f;
    }
    return null;
  }
}

final savedFoodsProvider =
    StateNotifierProvider<SavedFoodsNotifier, List<SavedFood>>((ref) {
  return SavedFoodsNotifier(ref.watch(dataRepositoryProvider));
});
