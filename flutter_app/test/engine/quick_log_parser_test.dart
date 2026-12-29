import 'package:fitness_trainer/data/assets/exercise_def.dart';
import 'package:fitness_trainer/engine/food_staples_engine.dart';
import 'package:fitness_trainer/engine/quick_log_parser.dart';
import 'package:fitness_trainer/engine/saved_food.dart';
import 'package:fitness_trainer/services/ai/ai_client.dart';
import 'package:fitness_trainer/services/ai/ai_models.dart';
import 'package:fitness_trainer/services/ai/ai_quick_log_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAiClient implements AiClient {
  _FakeAiClient(this.reply);
  final String reply;
  int calls = 0;

  @override
  Future<AiCompletionResult> complete({
    required ByokAiConfig config,
    required String systemPrompt,
    required List<AiChatMessage> messages,
    bool expectJson = false,
    Duration timeout = const Duration(seconds: 30),
  }) async {
    calls++;
    return AiCompletionResult(text: reply, model: config.effectiveModel);
  }

  @override
  Future<String> testConnection(ByokAiConfig config) async => 'OK';
}

void main() {
  final catalog = <String, ExerciseDef>{
    'bb_bench': const ExerciseDef(
      id: 'bb_bench',
      name: 'Barbell Bench Press',
      pattern: 'push_h',
      primaryMuscles: ['chest'],
      selectable: true,
    ),
    'rdl': const ExerciseDef(
      id: 'rdl',
      name: 'Romanian Deadlift',
      pattern: 'hinge',
      primaryMuscles: ['hamstrings'],
      selectable: true,
    ),
    'plank': const ExerciseDef(
      id: 'plank',
      name: 'Plank',
      pattern: 'core',
      primaryMuscles: ['abs'],
      selectable: true,
    ),
  };

  final savedFoods = [
    const SavedFood(
      id: 'sf_1',
      name: 'Optimum Nutrition Whey',
      aliases: ['my whey', 'protein shake'],
      servingLabel: '1 scoop (30g)',
      servingGrams: 30,
      calories: 120,
      proteinG: 24,
      carbsG: 3,
      fatG: 1,
      defaultSlot: 'snack',
    ),
  ];

  final staples = [
    const FoodStapleItem(
      id: 'egg',
      name: 'Whole Egg (Large)',
      category: 'protein',
      servingLabel: '1 egg (50g)',
      servingGrams: 50,
      calories: 72,
      proteinG: 6,
      carbsG: 0,
      fatG: 5,
    ),
    const FoodStapleItem(
      id: 'chicken',
      name: 'Chicken Breast (Cooked)',
      category: 'protein',
      servingLabel: '100g',
      servingGrams: 100,
      calories: 165,
      proteinG: 31,
      carbsG: 0,
      fatG: 4,
    ),
  ];

  group('QuickLogParser offline workouts', () {
    test('parses standard, multi-set pairs, timed sets, and lb→kg conversion', () {
      final draft = QuickLogParser.parseWorkoutOffline(
        'bench press 3x8 @ 185lb rir 2\nrdl 135x10, 155x8\nplank 3x60s',
        catalog,
        defaultUnit: 'lb',
      );
      expect(draft.blocks, hasLength(3));
      expect(draft.unmatchedClauses, isEmpty);
      expect(draft.confidence, greaterThanOrEqualTo(0.85));

      final bench = draft.blocks[0];
      expect(bench.exerciseId, 'bb_bench');
      expect(bench.sets, hasLength(3));
      expect(bench.sets.first.reps, 8);
      expect(bench.sets.first.rir, 2.0);
      expect(bench.sets.first.weightKg!, closeTo(185 * 0.45359237, 0.2));

      final rdl = draft.blocks[1];
      expect(rdl.exerciseId, 'rdl');
      expect(rdl.sets, hasLength(2));
      expect(rdl.sets[0].reps, 10);
      expect(rdl.sets[1].reps, 8);

      final plank = draft.blocks[2];
      expect(plank.exerciseId, 'plank');
      expect(plank.sets, hasLength(3));
      expect(plank.sets.first.durationSec, 60);
    });
  });

  group('QuickLogParser offline meals & SavedFood scaling', () {
    test('prioritizes SavedFood aliases and scales servings + grams', () {
      final draft = QuickLogParser.parseMealOffline(
        'breakfast: 2 scoops my whey + 2 eggs + 200g chicken breast',
        savedFoods: savedFoods,
        staples: staples,
      );
      expect(draft.mealSlot, 'breakfast');
      expect(draft.items, hasLength(3));
      expect(draft.unmatchedClauses, isEmpty);

      final whey = draft.items[0];
      expect(whey.source, ParsedMealSource.savedFood);
      expect(whey.calories, 240);
      expect(whey.proteinG, 48);

      final eggs = draft.items[1];
      expect(eggs.source, ParsedMealSource.staple);
      expect(eggs.calories, 144);
      expect(eggs.proteinG, 12);

      final chicken = draft.items[2];
      expect(chicken.calories, 330);
      expect(chicken.proteinG, 62);
    });
  });

  group('AiQuickLogService', () {
    test('skips LLM call when offline confidence is high', () async {
      final fake = _FakeAiClient('{}');
      final svc = AiQuickLogService(client: fake);
      final draft = await svc.parseWorkout(
        input: 'Barbell Bench Press 3x8 @ 185lb',
        catalog: catalog,
        config: const ByokAiConfig(provider: AiProviderKind.gemini),
      );
      expect(fake.calls, 0);
      expect(draft.aiAssisted, isFalse);
      expect(draft.blocks, hasLength(1));
    });

    test('invokes AI on unmatched clauses and clamps malformed macros safely', () async {
      final fake = _FakeAiClient('''
```json
{
  "mealSlot": "dinner",
  "items": [
    {"name": "Mystery Homemade Chili", "servingLabel": "1 bowl", "calories": 99999, "proteinG": 32, "carbsG": -5, "fatG": 14, "fromSavedFood": false}
  ]
}
```
''');
      final svc = AiQuickLogService(client: fake);
      final draft = await svc.parseMeal(
        input: 'a bowl of grandma chili',
        savedFoods: savedFoods,
        staples: staples,
        config: const ByokAiConfig(provider: AiProviderKind.openai),
      );
      expect(fake.calls, 1);
      expect(draft.aiAssisted, isTrue);
      expect(draft.mealSlot, 'dinner');
      expect(draft.items.first.source, ParsedMealSource.aiEstimate);
      expect(draft.items.first.calories, 5000);
      expect(draft.items.first.carbsG, 0);
    });
  });
}
