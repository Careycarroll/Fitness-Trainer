/// Pure-Dart custom saved food item (`#281`), persisted under `user_settings['saved_foods']`.
class SavedFood {
  final String id;
  final String name;
  final List<String> aliases;
  final String servingLabel;
  final double? servingGrams;
  final int calories;
  final int proteinG;
  final int carbsG;
  final int fatG;
  final String defaultSlot; // 'breakfast' | 'lunch' | 'dinner' | 'snack'

  const SavedFood({
    required this.id,
    required this.name,
    this.aliases = const [],
    this.servingLabel = '1 serving',
    this.servingGrams,
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    this.defaultSlot = 'snack',
  });

  SavedFood scaled(double multiplier) {
    final m = multiplier <= 0 ? 1.0 : multiplier;
    final label = m == 1.0 ? servingLabel : '${_fmtMult(m)}× $servingLabel';
    return SavedFood(
      id: id,
      name: name,
      aliases: aliases,
      servingLabel: label,
      servingGrams: servingGrams != null ? servingGrams! * m : null,
      calories: (calories * m).round(),
      proteinG: (proteinG * m).round(),
      carbsG: (carbsG * m).round(),
      fatG: (fatG * m).round(),
      defaultSlot: defaultSlot,
    );
  }

  static String _fmtMult(double v) =>
      v == v.roundToDouble() ? v.round().toString() : v.toStringAsFixed(1);

  bool matchesQuery(String rawQuery) {
    final q = rawQuery.trim().toLowerCase();
    if (q.isEmpty) return true;
    if (name.toLowerCase().contains(q)) return true;
    return aliases.any((a) => a.toLowerCase().contains(q));
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'aliases': aliases,
        'servingLabel': servingLabel,
        if (servingGrams != null) 'servingGrams': servingGrams,
        'calories': calories,
        'proteinG': proteinG,
        'carbsG': carbsG,
        'fatG': fatG,
        'defaultSlot': defaultSlot,
      };

  factory SavedFood.fromJson(Map<String, dynamic> j) => SavedFood(
        id: (j['id'] ?? '').toString(),
        name: (j['name'] ?? '').toString(),
        aliases: (j['aliases'] as List<dynamic>? ?? const [])
            .map((e) => e.toString().trim())
            .where((s) => s.isNotEmpty)
            .toList(),
        servingLabel: (j['servingLabel'] ?? '1 serving').toString(),
        servingGrams: (j['servingGrams'] as num?)?.toDouble(),
        calories: (j['calories'] as num?)?.toInt() ?? 0,
        proteinG: (j['proteinG'] as num?)?.toInt() ?? 0,
        carbsG: (j['carbsG'] as num?)?.toInt() ?? 0,
        fatG: (j['fatG'] as num?)?.toInt() ?? 0,
        defaultSlot: _validSlot((j['defaultSlot'] ?? 'snack').toString()),
      );

  static String _validSlot(String s) {
    const allowed = {'breakfast', 'lunch', 'dinner', 'snack'};
    final lower = s.toLowerCase();
    return allowed.contains(lower) ? lower : 'snack';
  }
}
