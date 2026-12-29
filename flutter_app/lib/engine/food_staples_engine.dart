/// Pure-Dart offline food staples catalog, search, scaling & barcode lookup (`#214`).
class FoodStapleItem {
  final String id;
  final String name;
  final String category;
  final String servingLabel;
  final double servingGrams;
  final int calories;
  final int proteinG;
  final int carbsG;
  final int fatG;
  final List<String> barcodes;

  const FoodStapleItem({
    required this.id,
    required this.name,
    required this.category,
    required this.servingLabel,
    required this.servingGrams,
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    this.barcodes = const [],
  });

  FoodStapleItem scale(double multiplier) {
    final m = multiplier <= 0 ? 1.0 : multiplier;
    return FoodStapleItem(
      id: id,
      name: name,
      category: category,
      servingLabel: m == 1.0 ? servingLabel : '${_fmtMult(m)}× $servingLabel',
      servingGrams: servingGrams * m,
      calories: (calories * m).round(),
      proteinG: (proteinG * m).round(),
      carbsG: (carbsG * m).round(),
      fatG: (fatG * m).round(),
      barcodes: barcodes,
    );
  }

  static String _fmtMult(double v) =>
      v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'category': category,
        'servingLabel': servingLabel,
        'servingGrams': servingGrams,
        'calories': calories,
        'proteinG': proteinG,
        'carbsG': carbsG,
        'fatG': fatG,
        'barcodes': barcodes,
      };

  factory FoodStapleItem.fromJson(Map<String, dynamic> j) => FoodStapleItem(
        id: (j['id'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        category: (j['category'] ?? 'prepared').toString(),
        servingLabel: (j['servingLabel'] ?? '1 serving').toString(),
        servingGrams: (j['servingGrams'] as num?)?.toDouble() ?? 100.0,
        calories: (j['calories'] as num?)?.toInt() ?? 0,
        proteinG: (j['proteinG'] as num?)?.toInt() ?? 0,
        carbsG: (j['carbsG'] as num?)?.toInt() ?? 0,
        fatG: (j['fatG'] as num?)?.toInt() ?? 0,
        barcodes: (j['barcodes'] as List<dynamic>? ?? const [])
            .map((e) => e.toString())
            .toList(),
      );
}

abstract final class FoodStaplesEngine {
  static List<FoodStapleItem> parseCatalogJson(Map<String, dynamic> json) {
    final list = json['items'] as List<dynamic>? ?? const [];
    return list
        .whereType<Map>()
        .map((e) => FoodStapleItem.fromJson(
              e.map((k, v) => MapEntry(k.toString(), v)),
            ))
        .where((it) => it.id.isNotEmpty && it.name.isNotEmpty)
        .toList();
  }

  static List<FoodStapleItem> search(
    List<FoodStapleItem> catalog,
    String query, {
    String? category,
    int limit = 25,
  }) {
    final catFilter = category?.trim().toLowerCase();
    final q = query.trim().toLowerCase();
    final tokens = q.isEmpty
        ? const <String>[]
        : q.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toList();

    final scored = <({FoodStapleItem item, int score})>[];
    for (final item in catalog) {
      if (catFilter != null &&
          catFilter.isNotEmpty &&
          catFilter != 'all' &&
          item.category.toLowerCase() != catFilter) {
        continue;
      }
      if (tokens.isEmpty) {
        scored.add((item: item, score: 1));
        continue;
      }
      final nameLower = item.name.toLowerCase();
      final catLower = item.category.toLowerCase();
      final matchesAll = tokens.every(
        (t) => nameLower.contains(t) || catLower.contains(t),
      );
      if (!matchesAll) continue;
      var score = 10;
      if (nameLower.startsWith(q)) score += 30;
      if (nameLower == q) score += 50;
      if (nameLower.contains(q)) score += 15;
      scored.add((item: item, score: score));
    }

    scored.sort((a, b) {
      final byScore = b.score.compareTo(a.score);
      if (byScore != 0) return byScore;
      return a.item.name.compareTo(b.item.name);
    });
    return scored.take(limit).map((e) => e.item).toList();
  }

  static FoodStapleItem? lookupBarcode(
    String rawBarcode,
    List<FoodStapleItem> staples,
    Map<String, FoodStapleItem> customCache,
  ) {
    final code = rawBarcode.trim();
    if (code.isEmpty) return null;
    final cached = customCache[code];
    if (cached != null) return cached;
    for (final item in staples) {
      if (item.barcodes.contains(code)) return item;
    }
    return null;
  }
}
