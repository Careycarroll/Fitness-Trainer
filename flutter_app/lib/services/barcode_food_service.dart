import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../data/repositories/data_repository.dart';
import '../engine/food_staples_engine.dart';

/// Offline-first barcode food lookup (`#214`).
///
/// Lookup order:
/// 1. Local `user_settings` cache (`custom_food_barcodes`).
/// 2. Bundled `assets/data/food_staples.json`.
/// 3. Optional OpenFoodFacts API v2 fallback (5s timeout, no API key),
///    automatically cached locally on hit so repeat lookups work offline.
class BarcodeFoodService {
  static const String cacheSettingKey = 'custom_food_barcodes';

  Future<Map<String, FoodStapleItem>> loadCache(DataRepository repo) async {
    final raw = await repo.getSetting(cacheSettingKey);
    if (raw == null || raw.trim().isEmpty) return const {};
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final out = <String, FoodStapleItem>{};
      for (final e in map.entries) {
        if (e.value is Map) {
          out[e.key] = FoodStapleItem.fromJson(
            (e.value as Map).map((k, v) => MapEntry(k.toString(), v)),
          );
        }
      }
      return out;
    } catch (_) {
      return const {};
    }
  }

  Future<void> saveToCache(
    DataRepository repo,
    String barcode,
    FoodStapleItem item,
  ) async {
    final code = barcode.trim();
    if (code.isEmpty) return;
    final current = Map<String, FoodStapleItem>.from(await loadCache(repo));
    current[code] = item;
    await repo.setSetting(
      cacheSettingKey,
      jsonEncode(current.map((k, v) => MapEntry(k, v.toJson()))),
    );
  }

  Future<FoodStapleItem?> lookup({
    required String barcode,
    required List<FoodStapleItem> staples,
    required DataRepository repo,
    bool allowOnlineFallback = true,
  }) async {
    final code = barcode.trim();
    if (code.isEmpty) return null;

    final cache = await loadCache(repo);
    final localHit = FoodStaplesEngine.lookupBarcode(code, staples, cache);
    if (localHit != null) return localHit;

    if (!allowOnlineFallback) return null;
    final onlineHit = await _fetchOpenFoodFacts(code);
    if (onlineHit != null) {
      await saveToCache(repo, code, onlineHit);
    }
    return onlineHit;
  }

  Future<FoodStapleItem?> _fetchOpenFoodFacts(String barcode) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 5);
    try {
      final uri = Uri.parse(
        'https://world.openfoodfacts.org/api/v2/product/$barcode.json',
      );
      final req = await client.getUrl(uri).timeout(const Duration(seconds: 5));
      final res = await req.close().timeout(const Duration(seconds: 5));
      if (res.statusCode != 200) return null;
      final body = await res
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 5));
      final decoded = jsonDecode(body) as Map<String, dynamic>;
      if (decoded['status'] != 1) return null;
      final product = decoded['product'] as Map<String, dynamic>?;
      if (product == null) return null;
      final nutriments = product['nutriments'] as Map<String, dynamic>? ?? const {};
      final name = (product['product_name'] as String?)?.trim();
      if (name == null || name.isEmpty) return null;

      int readNum(String key) => ((nutriments[key] as num?) ?? 0).round();
      final kcal = readNum('energy-kcal_serving') > 0
          ? readNum('energy-kcal_serving')
          : readNum('energy-kcal_100g');
      final protein = readNum('proteins_serving') > 0
          ? readNum('proteins_serving')
          : readNum('proteins_100g');
      final carbs = readNum('carbohydrates_serving') > 0
          ? readNum('carbohydrates_serving')
          : readNum('carbohydrates_100g');
      final fat = readNum('fat_serving') > 0
          ? readNum('fat_serving')
          : readNum('fat_100g');
      final servingSize = (product['serving_size'] as String?)?.trim();

      return FoodStapleItem(
        id: 'off_$barcode',
        name: name,
        category: 'prepared',
        servingLabel: servingSize != null && servingSize.isNotEmpty
            ? servingSize
            : '100 g',
        servingGrams: 100.0,
        calories: kcal,
        proteinG: protein,
        carbsG: carbs,
        fatG: fat,
        barcodes: [barcode],
      );
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }
}
