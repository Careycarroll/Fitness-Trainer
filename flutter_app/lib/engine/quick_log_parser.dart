import '../data/assets/exercise_def.dart';
import 'food_staples_engine.dart';
import 'saved_food.dart';
import 'workout_logic.dart';

class ParsedSetEntry {
  final double? weightKg;
  final int? reps;
  final int? durationSec;
  final double? rir;

  const ParsedSetEntry({
    this.weightKg,
    this.reps,
    this.durationSec,
    this.rir,
  });

  ParsedSetEntry copyWith({
    double? weightKg,
    bool clearWeight = false,
    int? reps,
    bool clearReps = false,
    int? durationSec,
    double? rir,
    bool clearRir = false,
  }) =>
      ParsedSetEntry(
        weightKg: clearWeight ? null : (weightKg ?? this.weightKg),
        reps: clearReps ? null : (reps ?? this.reps),
        durationSec: durationSec ?? this.durationSec,
        rir: clearRir ? null : (rir ?? this.rir),
      );
}

class ParsedExerciseBlock {
  final String exerciseId;
  final String exerciseName;
  final List<ParsedSetEntry> sets;
  final double matchConfidence;

  const ParsedExerciseBlock({
    required this.exerciseId,
    required this.exerciseName,
    required this.sets,
    this.matchConfidence = 1.0,
  });

  ParsedExerciseBlock copyWith({
    String? exerciseId,
    String? exerciseName,
    List<ParsedSetEntry>? sets,
    double? matchConfidence,
  }) =>
      ParsedExerciseBlock(
        exerciseId: exerciseId ?? this.exerciseId,
        exerciseName: exerciseName ?? this.exerciseName,
        sets: sets ?? this.sets,
        matchConfidence: matchConfidence ?? this.matchConfidence,
      );
}

class QuickLogWorkoutDraft {
  final String suggestedTitle;
  final List<ParsedExerciseBlock> blocks;
  final double confidence;
  final List<String> unmatchedClauses;
  final bool aiAssisted;

  const QuickLogWorkoutDraft({
    this.suggestedTitle = 'Quick Log Workout',
    required this.blocks,
    required this.confidence,
    this.unmatchedClauses = const [],
    this.aiAssisted = false,
  });
}

enum ParsedMealSource { savedFood, staple, aiEstimate }

class ParsedMealItem {
  final String name;
  final int calories;
  final int proteinG;
  final int carbsG;
  final int fatG;
  final String mealSlot;
  final String servingLabel;
  final ParsedMealSource source;
  final bool saveAsCustomFood;

  const ParsedMealItem({
    required this.name,
    required this.calories,
    required this.proteinG,
    required this.carbsG,
    required this.fatG,
    required this.mealSlot,
    this.servingLabel = '1 serving',
    required this.source,
    this.saveAsCustomFood = false,
  });

  ParsedMealItem copyWith({
    String? name,
    int? calories,
    int? proteinG,
    int? carbsG,
    int? fatG,
    String? mealSlot,
    String? servingLabel,
    ParsedMealSource? source,
    bool? saveAsCustomFood,
  }) =>
      ParsedMealItem(
        name: name ?? this.name,
        calories: calories ?? this.calories,
        proteinG: proteinG ?? this.proteinG,
        carbsG: carbsG ?? this.carbsG,
        fatG: fatG ?? this.fatG,
        mealSlot: mealSlot ?? this.mealSlot,
        servingLabel: servingLabel ?? this.servingLabel,
        source: source ?? this.source,
        saveAsCustomFood: saveAsCustomFood ?? this.saveAsCustomFood,
      );
}

class QuickLogMealDraft {
  final String mealSlot;
  final List<ParsedMealItem> items;
  final double confidence;
  final List<String> unmatchedClauses;
  final bool aiAssisted;

  const QuickLogMealDraft({
    required this.mealSlot,
    required this.items,
    required this.confidence,
    this.unmatchedClauses = const [],
    this.aiAssisted = false,
  });
}

/// Deterministic, 100% offline natural-language parser for workouts & meals (`#281`).
abstract final class QuickLogParser {
  static const Map<String, String> _abbreviations = <String, String>{
    'bp': 'barbell bench press',
    'bench': 'barbell bench press',
    'ohp': 'overhead press',
    'rdl': 'romanian deadlift',
    'dl': 'deadlift',
    'sq': 'squat',
    'bss': 'bulgarian split squat',
    'cgbp': 'close grip bench press',
    'db': 'dumbbell',
    'bb': 'barbell',
    'kb': 'kettlebell',
    'pullups': 'pull up',
    'pull-ups': 'pull up',
    'chinups': 'chin up',
    'chin-ups': 'chin up',
    'pushups': 'push up',
    'push-ups': 'push up',
  };

  static final RegExp _rirPattern = RegExp(
    r'\brir\s*[:=]?\s*(\d+(?:\.\d+)?)',
    caseSensitive: false,
  );
  static final RegExp _setsRepsTimePattern = RegExp(
    r'(\d+)\s*[x×]\s*(\d+)\s*(s|sec|secs|seconds?)\b',
    caseSensitive: false,
  );
  static final RegExp _setsRepsPattern = RegExp(
    r'\b(\d+)\s*[x×]\s*(\d+)\b',
    caseSensitive: false,
  );
  static final RegExp _multiSetPairPattern = RegExp(
    r'(\d+(?:\.\d+)?)\s*(lb|lbs|kg|kgs)?\s*[x×]\s*(\d+)\b',
    caseSensitive: false,
  );
  static final RegExp _weightPattern = RegExp(
    r'(?:@|at\s+)?(\d+(?:\.\d+)?)\s*(lb|lbs|kg|kgs)\b',
    caseSensitive: false,
  );
  static final RegExp _atWeightPattern = RegExp(
    r'@\s*(\d+(?:\.\d+)?)\b',
    caseSensitive: false,
  );
  static final RegExp _trailingWeightPattern = RegExp(
    r'\b(\d{2,3}(?:\.\d+)?)\s*$',
  );
  static final RegExp _leadingQtyUnitPattern = RegExp(
    r'^(\d+(?:\.\d+)?)\s*(g|grams?|oz|ounces?|scoops?|cups?|tbsp|tsp|slices?|servings?|x)?\s+(.+)$',
    caseSensitive: false,
  );

  static QuickLogWorkoutDraft parseWorkoutOffline(
    String input,
    Map<String, ExerciseDef> catalog, {
    String defaultUnit = 'lb',
  }) {
    final clauses = _splitWorkoutClauses(input);
    if (clauses.isEmpty) {
      return const QuickLogWorkoutDraft(blocks: [], confidence: 0.0);
    }

    final blocks = <ParsedExerciseBlock>[];
    final unmatched = <String>[];
    var scoreSum = 0.0;

    for (final clause in clauses) {
      final parsed = _parseWorkoutClause(clause, catalog, defaultUnit);
      if (parsed == null) {
        unmatched.add(clause);
      } else {
        blocks.add(parsed);
        scoreSum += parsed.matchConfidence;
      }
    }

    final total = clauses.length;
    final avgMatch = blocks.isEmpty ? 0.0 : scoreSum / total;
    final title = blocks.length == 1
        ? blocks.first.exerciseName
        : blocks.isEmpty
            ? 'Quick Log Workout'
            : '${blocks.first.exerciseName} + ${blocks.length - 1}';

    return QuickLogWorkoutDraft(
      suggestedTitle: title,
      blocks: blocks,
      confidence: avgMatch.clamp(0.0, 1.0),
      unmatchedClauses: unmatched,
      aiAssisted: false,
    );
  }

  static List<String> _splitWorkoutClauses(String input) {
    final lines = input.split(RegExp(r'[\n;]+'));
    final out = <String>[];
    for (final rawLine in lines) {
      final trimmed = rawLine.trim();
      if (trimmed.isEmpty) continue;
      // Keep comma-separated per-set pairs (e.g. "rdl 135x10, 155x8") in one clause.
      final parts = trimmed.split(',');
      final hasContinuationPairs = parts.length > 1 &&
          parts.skip(1).every((p) => RegExp(r'^\s*\d+(?:\.\d+)?\s*(?:lb|lbs|kg|kgs)?\s*[x×]\s*\d+', caseSensitive: false).hasMatch(p));
      if (hasContinuationPairs || parts.length == 1) {
        out.add(trimmed);
      } else {
        for (final p in parts) {
          final cp = p.trim();
          if (cp.isNotEmpty) out.add(cp);
        }
      }
    }
    return out;
  }

  static ParsedExerciseBlock? _parseWorkoutClause(
    String clause,
    Map<String, ExerciseDef> catalog,
    String defaultUnit,
  ) {
    var working = clause.trim();
    double? rir;
    final rirMatch = _rirPattern.firstMatch(working);
    if (rirMatch != null) {
      rir = double.tryParse(rirMatch.group(1)!)?.clamp(0.0, 5.0);
      working = working.replaceRange(rirMatch.start, rirMatch.end, ' ');
    }

    // 1. Timed sets: "plank 3x60s"
    final timedMatch = _setsRepsTimePattern.firstMatch(working);
    if (timedMatch != null) {
      final setCount = int.tryParse(timedMatch.group(1)!)?.clamp(1, 20) ?? 3;
      final durationSec = int.tryParse(timedMatch.group(2)!)?.clamp(5, 3600) ?? 30;
      final namePart = working.replaceRange(timedMatch.start, timedMatch.end, ' ').trim();
      final match = matchExercise(namePart, catalog);
      if (match == null) return null;
      return ParsedExerciseBlock(
        exerciseId: match.def.id,
        exerciseName: match.def.name,
        matchConfidence: match.score,
        sets: [
          for (var i = 0; i < setCount; i++)
            ParsedSetEntry(durationSec: durationSec, rir: rir),
        ],
      );
    }

    // 2. Comma-separated multi-set pairs: "rdl 135x10, 155x8" or "incline db 70x10, 70x9"
    if (working.contains(',')) {
      final parts = working.split(',').map((e) => e.trim()).where((e) => e.isNotEmpty).toList();
      final firstPair = _multiSetPairPattern.firstMatch(parts.first);
      if (firstPair != null) {
        final namePart = parts.first.substring(0, firstPair.start).trim();
        final match = matchExercise(namePart, catalog);
        if (match == null) return null;
        final sets = <ParsedSetEntry>[];
        for (final p in parts) {
          final pm = _multiSetPairPattern.firstMatch(p);
          if (pm == null) continue;
          final rawW = double.tryParse(pm.group(1)!);
          final unitToken = pm.group(2)?.toLowerCase();
          final unit = unitToken != null
              ? (unitToken.startsWith('kg') ? 'kg' : 'lb')
              : defaultUnit;
          final reps = int.tryParse(pm.group(3)!)?.clamp(1, 200);
          sets.add(
            ParsedSetEntry(
              weightKg: rawW != null ? WorkoutLogic.displayToKg(rawW, unit) : null,
              reps: reps,
              rir: rir,
            ),
          );
        }
        if (sets.isEmpty) return null;
        return ParsedExerciseBlock(
          exerciseId: match.def.id,
          exerciseName: match.def.name,
          matchConfidence: match.score,
          sets: sets,
        );
      }
    }

    // 3. Standard sets x reps with optional weight: "3x8 bench press 185lb" / "bench 3x8 @ 185"
    final srMatch = _setsRepsPattern.firstMatch(working);
    if (srMatch != null) {
      final a = int.tryParse(srMatch.group(1)!) ?? 0;
      final b = int.tryParse(srMatch.group(2)!) ?? 0;
      final withoutSr = working.replaceRange(srMatch.start, srMatch.end, ' ').trim();

      double? weightVal;
      String weightUnit = defaultUnit;
      var namePart = withoutSr;

      final wm = _weightPattern.firstMatch(namePart);
      if (wm != null) {
        weightVal = double.tryParse(wm.group(1)!);
        weightUnit = wm.group(2)!.toLowerCase().startsWith('kg') ? 'kg' : 'lb';
        namePart = namePart.replaceRange(wm.start, wm.end, ' ').trim();
      } else {
        final am = _atWeightPattern.firstMatch(namePart);
        if (am != null) {
          weightVal = double.tryParse(am.group(1)!);
          namePart = namePart.replaceRange(am.start, am.end, ' ').trim();
        } else {
          final tm = _trailingWeightPattern.firstMatch(namePart);
          if (tm != null) {
            weightVal = double.tryParse(tm.group(1)!);
            namePart = namePart.replaceRange(tm.start, tm.end, ' ').trim();
          }
        }
      }

      // Heuristic: if a > 20 and b <= 25 and no separate weight, treat as "weight x reps" (e.g. "bench 185x8")
      int setCount = a;
      int reps = b;
      if (weightVal == null && a > 20 && b > 0 && b <= 30) {
        weightVal = a.toDouble();
        setCount = 1;
        reps = b;
      } else {
        setCount = setCount.clamp(1, 20);
        reps = reps.clamp(1, 200);
      }

      final match = matchExercise(namePart, catalog);
      if (match == null) return null;
      final weightKg = weightVal != null ? WorkoutLogic.displayToKg(weightVal, weightUnit) : null;
      return ParsedExerciseBlock(
        exerciseId: match.def.id,
        exerciseName: match.def.name,
        matchConfidence: match.score,
        sets: [
          for (var i = 0; i < setCount; i++)
            ParsedSetEntry(weightKg: weightKg, reps: reps, rir: rir),
        ],
      );
    }

    return null;
  }

  static ({ExerciseDef def, double score})? matchExercise(
    String rawName,
    Map<String, ExerciseDef> catalog,
  ) {
    final cleaned = rawName
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s\-]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (cleaned.isEmpty || catalog.isEmpty) return null;

    // Exact id or exact name
    if (catalog.containsKey(cleaned)) {
      return (def: catalog[cleaned]!, score: 1.0);
    }
    for (final ex in catalog.values) {
      if (ex.name.toLowerCase() == cleaned) {
        return (def: ex, score: 1.0);
      }
    }

    // Expand abbreviations
    final expandedTokens = cleaned
        .split(' ')
        .expand((t) => (_abbreviations[t] ?? t).split(' '))
        .where((t) => t.isNotEmpty)
        .toSet();
    final expandedPhrase = cleaned
        .split(' ')
        .map((t) => _abbreviations[t] ?? t)
        .join(' ');

    ExerciseDef? best;
    var bestScore = 0.0;

    for (final ex in catalog.values) {
      final exName = ex.name.toLowerCase();
      final exClean = exName.replaceAll(RegExp(r'[^a-z0-9\s]'), ' ').trim();
      if (exClean == expandedPhrase) {
        return (def: ex, score: 0.98);
      }
      final exTokens = exClean
          .split(RegExp(r'\s+'))
          .where((t) => t.isNotEmpty)
          .toSet();
      if (exTokens.isEmpty) continue;

      final overlap = expandedTokens.intersection(exTokens).length;
      if (overlap == 0) continue;

      var score = (overlap / expandedTokens.length) * 0.65 +
          (overlap / exTokens.length) * 0.30;
      if (exClean.contains(expandedPhrase)) score += 0.15;
      if (ex.selectable) score += 0.04;
      if (score > bestScore) {
        bestScore = score;
        best = ex;
      }
    }

    if (best == null || bestScore < 0.45) return null;
    return (def: best, score: bestScore.clamp(0.0, 0.97));
  }

  static QuickLogMealDraft parseMealOffline(
    String input, {
    required List<SavedFood> savedFoods,
    required List<FoodStapleItem> staples,
    DateTime? now,
  }) {
    final lower = input.toLowerCase();
    final slot = inferMealSlot(lower, now: now);

    // Strip leading slot prefix like "breakfast: ..." or "for lunch ..."
    var stripped = input
        .replaceAll(
          RegExp(r'^(?:for\s+)?(breakfast|lunch|dinner|snack)\s*[:\-]?\s*',
              caseSensitive: false),
          '',
        )
        .trim();
    if (stripped.isEmpty) {
      return QuickLogMealDraft(mealSlot: slot, items: const [], confidence: 0.0);
    }

    final clauses = stripped
        .split(RegExp(r'[\n,+;]|\band\b', caseSensitive: false))
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    final items = <ParsedMealItem>[];
    final unmatched = <String>[];
    var matchedCount = 0;

    for (final clause in clauses) {
      double qty = 1.0;
      String? unit;
      String query = clause;

      final qm = _leadingQtyUnitPattern.firstMatch(clause);
      if (qm != null) {
        qty = double.tryParse(qm.group(1)!) ?? 1.0;
        unit = qm.group(2)?.toLowerCase();
        query = qm.group(3)!.trim();
      }

      // 1. Custom Saved Foods first (highest priority)
      final savedMatch = _findBestSavedFood(query, savedFoods);
      if (savedMatch != null) {
        final mult = _computeMultiplier(
          qty: qty,
          unit: unit,
          servingGrams: savedMatch.servingGrams,
        );
        final scaled = savedMatch.scaled(mult);
        items.add(
          ParsedMealItem(
            name: scaled.name,
            calories: scaled.calories,
            proteinG: scaled.proteinG,
            carbsG: scaled.carbsG,
            fatG: scaled.fatG,
            mealSlot: slot,
            servingLabel: scaled.servingLabel,
            source: ParsedMealSource.savedFood,
          ),
        );
        matchedCount++;
        continue;
      }

      // 2. Offline Food Staples (#214) — retry singularized tokens when plural misses (e.g. "eggs" → "egg").
      var stapleHits = FoodStaplesEngine.search(staples, query, limit: 1);
      if (stapleHits.isEmpty) {
        final singularQuery = query
            .split(RegExp(r'\s+'))
            .map((t) => (t.length > 3 && t.toLowerCase().endsWith('s'))
                ? t.substring(0, t.length - 1)
                : t)
            .join(' ');
        if (singularQuery != query) {
          stapleHits = FoodStaplesEngine.search(staples, singularQuery, limit: 1);
        }
      }
      final bestStaple = stapleHits.isNotEmpty ? stapleHits.first : null;
      if (bestStaple != null && _tokenMatchOk(query, bestStaple.name)) {
        final mult = _computeMultiplier(
          qty: qty,
          unit: unit,
          servingGrams: bestStaple.servingGrams,
        );
        final scaled = bestStaple.scale(mult);
        items.add(
          ParsedMealItem(
            name: scaled.name,
            calories: scaled.calories,
            proteinG: scaled.proteinG,
            carbsG: scaled.carbsG,
            fatG: scaled.fatG,
            mealSlot: slot,
            servingLabel: scaled.servingLabel,
            source: ParsedMealSource.staple,
          ),
        );
        matchedCount++;
        continue;
      }

      unmatched.add(clause);
    }

    final confidence = clauses.isEmpty ? 0.0 : matchedCount / clauses.length;
    return QuickLogMealDraft(
      mealSlot: slot,
      items: items,
      confidence: confidence.clamp(0.0, 1.0),
      unmatchedClauses: unmatched,
      aiAssisted: false,
    );
  }

  static SavedFood? _findBestSavedFood(String rawQuery, List<SavedFood> foods) {
    final q = rawQuery.toLowerCase().trim();
    if (q.isEmpty || foods.isEmpty) return null;
    for (final f in foods) {
      if (f.name.toLowerCase() == q || f.aliases.any((a) => a.toLowerCase() == q)) {
        return f;
      }
    }
    for (final f in foods) {
      if (f.matchesQuery(q)) return f;
    }
    final qTokens = q.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toSet();
    SavedFood? best;
    var bestOverlap = 0;
    for (final f in foods) {
      final hay = '${f.name} ${f.aliases.join(" ")}'
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ');
      final hTokens = hay.split(RegExp(r'\s+')).where((t) => t.isNotEmpty).toSet();
      final overlap = qTokens.intersection(hTokens).length;
      if (overlap > bestOverlap && overlap >= qTokens.length * 0.6) {
        bestOverlap = overlap;
        best = f;
      }
    }
    return best;
  }

  static bool _tokenMatchOk(String query, String candidateName) {
    final qTokens = query
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .split(RegExp(r'\s+'))
        .where((t) => t.length >= 2)
        .toList();
    if (qTokens.isEmpty) return false;
    final cLower = candidateName.toLowerCase();
    final hits = qTokens.where((t) {
      if (cLower.contains(t)) return true;
      if (t.endsWith('s') && t.length > 3 && cLower.contains(t.substring(0, t.length - 1))) {
        return true;
      }
      return false;
    }).length;
    return hits / qTokens.length >= 0.6;
  }

  static double _computeMultiplier({
    required double qty,
    required String? unit,
    required double? servingGrams,
  }) {
    if (unit != null && servingGrams != null && servingGrams > 0) {
      if (unit == 'g' || unit.startsWith('gram')) {
        return (qty / servingGrams).clamp(0.1, 20.0);
      }
      if (unit == 'oz' || unit.startsWith('ounce')) {
        return ((qty * 28.3495) / servingGrams).clamp(0.1, 20.0);
      }
    }
    return qty.clamp(0.1, 20.0);
  }

  static String inferMealSlot(String lowerInput, {DateTime? now}) {
    if (lowerInput.contains('breakfast')) return 'breakfast';
    if (lowerInput.contains('lunch')) return 'lunch';
    if (lowerInput.contains('dinner')) return 'dinner';
    if (lowerInput.contains('snack')) return 'snack';
    final hour = (now ?? DateTime.now()).hour;
    if (hour < 11) return 'breakfast';
    if (hour < 15) return 'lunch';
    if (hour < 21) return 'dinner';
    return 'snack';
  }
}
