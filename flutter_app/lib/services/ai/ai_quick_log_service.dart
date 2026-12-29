import 'dart:convert';

import '../../data/assets/exercise_def.dart';
import '../../engine/food_staples_engine.dart';
import '../../engine/quick_log_parser.dart';
import '../../engine/saved_food.dart';
import '../../engine/workout_logic.dart';
import 'ai_client.dart';
import 'ai_models.dart';

/// Hybrid offline-first natural-language quick-logger with optional BYOK fallback (`#281`).
class AiQuickLogService {
  const AiQuickLogService({required AiClient client}) : _client = client;

  final AiClient _client;

  Future<QuickLogWorkoutDraft> parseWorkout({
    required String input,
    required Map<String, ExerciseDef> catalog,
    required ByokAiConfig config,
    String defaultUnit = 'lb',
    bool forceAi = false,
  }) async {
    final offline = QuickLogParser.parseWorkoutOffline(
      input,
      catalog,
      defaultUnit: defaultUnit,
    );
    final canCallAi = config.provider != AiProviderKind.none;
    if (!canCallAi ||
        (!forceAi &&
            offline.confidence >= 0.85 &&
            offline.unmatchedClauses.isEmpty &&
            offline.blocks.isNotEmpty)) {
      return offline;
    }

    final candidates = _topExerciseCandidates(input, catalog);
    final candidateText =
        candidates.map((e) => '${e.id}: ${e.name}').join('\n');
    final systemPrompt = '''
Convert the user's workout text into strict JSON matching:
{"title":"string","blocks":[{"exerciseId":"id from list","sets":[{"weight":number|null,"unit":"lb"|"kg","reps":number|null,"durationSec":number|null,"rir":number|null}]}]}
Use only exerciseId values from the candidate list below. Never invent IDs.
Candidates:
$candidateText
''';
    try {
      final result = await _client.complete(
        config: config,
        systemPrompt: systemPrompt,
        messages: [
          AiChatMessage(
            role: 'user',
            content: input,
            timestamp: DateTime.now().toUtc(),
          ),
        ],
        expectJson: true,
        timeout: const Duration(seconds: 20),
      );
      final parsed = _parseWorkoutJson(result.text, catalog, defaultUnit);
      if (parsed != null && parsed.blocks.isNotEmpty) {
        return parsed;
      }
      return offline;
    } on AiClientException {
      return offline;
    }
  }

  Future<QuickLogMealDraft> parseMeal({
    required String input,
    required List<SavedFood> savedFoods,
    required List<FoodStapleItem> staples,
    required ByokAiConfig config,
    DateTime? now,
    bool forceAi = false,
  }) async {
    final offline = QuickLogParser.parseMealOffline(
      input,
      savedFoods: savedFoods,
      staples: staples,
      now: now,
    );
    final canCallAi = config.provider != AiProviderKind.none;
    if (!canCallAi ||
        (!forceAi &&
            offline.confidence >= 0.85 &&
            offline.unmatchedClauses.isEmpty &&
            offline.items.isNotEmpty)) {
      return offline;
    }

    final savedLines = savedFoods
        .take(25)
        .map((f) =>
            '- ${f.name} (aliases: ${f.aliases.join(", ")}) = ${f.calories} kcal, ${f.proteinG}g P, ${f.carbsG}g C, ${f.fatG}g F per ${f.servingLabel}')
        .join('\n');
    final systemPrompt = '''
Convert the user's meal text into strict JSON matching:
{"mealSlot":"breakfast"|"lunch"|"dinner"|"snack","items":[{"name":"string","servingLabel":"string","calories":int,"proteinG":int,"carbsG":int,"fatG":int,"fromSavedFood":bool}]}
Ground matches to the user's Saved Foods when applicable; otherwise estimate realistic macros.
Saved Foods:
$savedLines
''';
    try {
      final result = await _client.complete(
        config: config,
        systemPrompt: systemPrompt,
        messages: [
          AiChatMessage(
            role: 'user',
            content: input,
            timestamp: DateTime.now().toUtc(),
          ),
        ],
        expectJson: true,
        timeout: const Duration(seconds: 20),
      );
      final parsed = _parseMealJson(result.text, offline.mealSlot);
      if (parsed != null && parsed.items.isNotEmpty) {
        return parsed;
      }
      return offline;
    } on AiClientException {
      return offline;
    }
  }

  List<ExerciseDef> _topExerciseCandidates(
    String input,
    Map<String, ExerciseDef> catalog,
  ) {
    final tokens = input
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9\s]'), ' ')
        .split(RegExp(r'\s+'))
        .where((t) => t.length >= 2)
        .toSet();
    final scored = <({ExerciseDef ex, int score})>[];
    for (final ex in catalog.values) {
      final name = ex.name.toLowerCase();
      var score = ex.selectable ? 1 : 0;
      for (final t in tokens) {
        if (name.contains(t)) score += 3;
      }
      if (score > 1) scored.add((ex: ex, score: score));
    }
    scored.sort((a, b) => b.score.compareTo(a.score));
    final list = scored.take(35).map((e) => e.ex).toList();
    if (list.isEmpty) {
      return catalog.values.where((e) => e.selectable).take(30).toList();
    }
    return list;
  }

  QuickLogWorkoutDraft? _parseWorkoutJson(
    String raw,
    Map<String, ExerciseDef> catalog,
    String defaultUnit,
  ) {
    final decoded = _extractJsonObject(raw);
    if (decoded == null) return null;
    final rawBlocks = decoded['blocks'] as List<dynamic>? ?? const [];
    final blocks = <ParsedExerciseBlock>[];
    for (final rb in rawBlocks) {
      if (rb is! Map) continue;
      final id = rb['exerciseId']?.toString() ?? '';
      final def = catalog[id];
      if (def == null) continue;
      final rawSets = rb['sets'] as List<dynamic>? ?? const [];
      final sets = <ParsedSetEntry>[];
      for (final rs in rawSets) {
        if (rs is! Map) continue;
        final rawW = (rs['weight'] as num?)?.toDouble();
        final unitRaw = rs['unit']?.toString().toLowerCase();
        final unit = unitRaw == 'kg' ? 'kg' : defaultUnit;
        final reps = (rs['reps'] as num?)?.toInt();
        final dur = (rs['durationSec'] as num?)?.toInt();
        final rir = (rs['rir'] as num?)?.toDouble();
        sets.add(
          ParsedSetEntry(
            weightKg: rawW != null && rawW >= 0 && rawW <= 1000
                ? WorkoutLogic.displayToKg(rawW, unit)
                : null,
            reps: reps?.clamp(1, 200),
            durationSec: dur?.clamp(5, 3600),
            rir: rir?.clamp(0.0, 5.0),
          ),
        );
      }
      if (sets.isNotEmpty) {
        blocks.add(
          ParsedExerciseBlock(
            exerciseId: def.id,
            exerciseName: def.name,
            sets: sets,
            matchConfidence: 0.9,
          ),
        );
      }
    }
    if (blocks.isEmpty) return null;
    final title = decoded['title']?.toString().trim();
    return QuickLogWorkoutDraft(
      suggestedTitle:
          title != null && title.isNotEmpty ? title : blocks.first.exerciseName,
      blocks: blocks,
      confidence: 0.9,
      aiAssisted: true,
    );
  }

  QuickLogMealDraft? _parseMealJson(String raw, String fallbackSlot) {
    final decoded = _extractJsonObject(raw);
    if (decoded == null) return null;
    final slotRaw = (decoded['mealSlot'] ?? fallbackSlot).toString().toLowerCase();
    const allowedSlots = {'breakfast', 'lunch', 'dinner', 'snack'};
    final slot = allowedSlots.contains(slotRaw) ? slotRaw : fallbackSlot;
    final rawItems = decoded['items'] as List<dynamic>? ?? const [];
    final items = <ParsedMealItem>[];
    for (final ri in rawItems) {
      if (ri is! Map) continue;
      final name = ri['name']?.toString().trim() ?? '';
      if (name.isEmpty) continue;
      final fromSaved = ri['fromSavedFood'] == true;
      items.add(
        ParsedMealItem(
          name: name,
          servingLabel: (ri['servingLabel'] ?? '1 serving').toString(),
          calories: ((ri['calories'] as num?)?.round() ?? 0).clamp(0, 5000),
          proteinG: ((ri['proteinG'] as num?)?.round() ?? 0).clamp(0, 400),
          carbsG: ((ri['carbsG'] as num?)?.round() ?? 0).clamp(0, 600),
          fatG: ((ri['fatG'] as num?)?.round() ?? 0).clamp(0, 300),
          mealSlot: slot,
          source: fromSaved
              ? ParsedMealSource.savedFood
              : ParsedMealSource.aiEstimate,
        ),
      );
    }
    if (items.isEmpty) return null;
    return QuickLogMealDraft(
      mealSlot: slot,
      items: items,
      confidence: 0.9,
      aiAssisted: true,
    );
  }

  Map<String, dynamic>? _extractJsonObject(String raw) {
    var trimmed = raw.trim();
    if (trimmed.startsWith('```')) {
      final firstNewline = trimmed.indexOf('\n');
      final lastFence = trimmed.lastIndexOf('```');
      if (firstNewline > 0 && lastFence > firstNewline) {
        trimmed = trimmed.substring(firstNewline + 1, lastFence).trim();
      }
    }
    try {
      final decoded = jsonDecode(trimmed);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {
      final start = trimmed.indexOf('{');
      final end = trimmed.lastIndexOf('}');
      if (start >= 0 && end > start) {
        try {
          final decoded = jsonDecode(trimmed.substring(start, end + 1));
          if (decoded is Map<String, dynamic>) return decoded;
        } catch (_) {}
      }
    }
    return null;
  }
}
