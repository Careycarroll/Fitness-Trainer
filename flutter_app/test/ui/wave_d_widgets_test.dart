import 'dart:async';

import 'package:drift/native.dart';
import 'package:fitness_trainer/data/assets/exercise_def.dart';
import 'package:fitness_trainer/data/db/app_database.dart';
import 'package:fitness_trainer/data/repositories/drift_data_repository.dart';
import 'package:fitness_trainer/engine/food_staples_engine.dart';
import 'package:fitness_trainer/engine/weekly_digest_engine.dart';
import 'package:fitness_trainer/providers/ai_providers.dart';
import 'package:fitness_trainer/providers/app_providers.dart';
import 'package:fitness_trainer/providers/nutrition_providers.dart';
import 'package:fitness_trainer/providers/security_providers.dart';
import 'package:fitness_trainer/providers/weekly_digest_provider.dart';
import 'package:fitness_trainer/services/ai/ai_client.dart';
import 'package:fitness_trainer/services/ai/ai_models.dart';
import 'package:fitness_trainer/services/audio_cue_service.dart';
import 'package:fitness_trainer/services/secure_secret_store.dart';
import 'package:fitness_trainer/ui/widgets/ai/ai_coach_drawer.dart';
import 'package:fitness_trainer/ui/widgets/dashboard/weekly_digest_card.dart';
import 'package:fitness_trainer/ui/widgets/quick_log/quick_log_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeAiClient implements AiClient {
  _FakeAiClient(this.reply);
  final String reply;

  @override
  Future<AiCompletionResult> complete({
    required ByokAiConfig config,
    required String systemPrompt,
    required List<AiChatMessage> messages,
    bool expectJson = false,
    Duration timeout = const Duration(seconds: 30),
  }) async {
    return AiCompletionResult(text: reply, model: config.effectiveModel);
  }

  @override
  Future<String> testConnection(ByokAiConfig config) async => 'Connected OK';
}

class _FakeAudioCueService implements AudioCueService {
  int alertCount = 0;
  String? lastTitle;
  String? lastBody;
  final _ctrl = StreamController<String>.broadcast();

  @override
  Stream<String> get onNotificationAction => _ctrl.stream;

  @override
  Future<void> clearTimerNotification() async {}

  @override
  Future<bool> requestNotificationPermission() async => true;

  @override
  Future<void> showAlertNotification({
    required String title,
    required String body,
  }) async {
    alertCount++;
    lastTitle = title;
    lastBody = body;
  }

  @override
  Future<void> showOngoingTimerNotification({
    required String title,
    required String body,
    required int remainingSec,
    required bool isRunning,
  }) async {}

  @override
  Future<void> speak(
    String text, {
    bool flush = false,
    bool buzz = false,
    double rate = 1.05,
  }) async {}

  @override
  Future<void> stopSpeech() async {}
}

void main() {
  testWidgets('AiCoachDrawer shows unconfigured privacy state when provider is none', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          secureSecretStoreProvider.overrideWithValue(InMemorySecretStore()),
        ],
        child: const MaterialApp(
          home: Scaffold(body: AiCoachDrawer()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Private BYOK AI Coach'), findsOneWidget);
    expect(find.text('Configure in Settings'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('AiCoachDrawer renders chat turns and context inspection dialog', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    final store = InMemorySecretStore();
    await store.write(SecretKeys.geminiApiKey, 'AIzaSyFakeKeyValue1234567890');
    final repo = DriftDataRepository(db);
    await repo.setSetting(
      ByokAiConfigNotifier.storageKey,
      '{"provider":"gemini","model":"gemini-2.5-flash"}',
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          secureSecretStoreProvider.overrideWithValue(store),
          aiClientProvider.overrideWithValue(_FakeAiClient('Focus on controlled eccentrics.')),
        ],
        child: const MaterialApp(
          home: Scaffold(body: AiCoachDrawer()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Review my last 7 days'));
    await tester.pumpAndSettle();
    expect(find.text('Focus on controlled eccentrics.'), findsOneWidget);

    await tester.tap(find.byTooltip('Inspect Context'));
    await tester.pumpAndSettle();
    expect(find.text('Context Sent to AI'), findsOneWidget);

    await tester.tap(find.text('Close').last);
    await tester.pumpAndSettle();

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('QuickLogSheet parses offline workout and saves only after tapping Save', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    const bench = ExerciseDef(
      id: 'bb_bench',
      name: 'Barbell Bench Press',
      pattern: 'push_h',
      primaryMuscles: ['chest'],
      selectable: true,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          mergedExerciseCatalogProvider.overrideWithValue({'bb_bench': bench}),
          foodStaplesCatalogProvider.overrideWith((_) async => const <FoodStapleItem>[]),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => showQuickLogSheet(
                  ctx,
                  initialMode: QuickLogMode.workout,
                  targetDateIso: '2026-12-29',
                ),
                child: const Text('Open Quick Log'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open Quick Log'));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byType(TextField).first,
      'bench press 3x8 @ 185lb rir 2',
    );
    await tester.tap(find.text('Parse'));
    await tester.pumpAndSettle();

    expect(find.widgetWithText(Card, 'Barbell Bench Press'), findsOneWidget);
    final beforeSessions = await tester.runAsync(
      () => db.select(db.workoutSessions).get(),
    );
    expect(beforeSessions, isEmpty);

    await tester.ensureVisible(find.text('Save to Log'));
    await tester.tap(find.text('Save to Log'));
    await tester.pumpAndSettle();

    final savedSessions = await tester.runAsync(
      () => db.select(db.workoutSessions).get(),
    );
    expect(savedSessions, hasLength(1));
    final savedSets = await tester.runAsync(
      () => db.select(db.loggedSets).get(),
    );
    expect(savedSets, hasLength(3));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('WeeklyDigestCard renders KPIs, dismisses, and notifies once per week', (tester) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = DriftDataRepository(db);
    final audio = _FakeAudioCueService();

    const digest = WeeklyDigest(
      weekKey: '2026-W52',
      startDateIso: '2026-12-21',
      endDateIso: '2026-12-27',
      sessionsCompleted: 4,
      sessionsTarget: 4,
      totalTonnageKg: 10000,
      priorWeekTonnageDeltaPct: 6.0,
      totalWorkingSets: 64,
      focusBullets: ['Steady volume (+6% vs last week).'],
    );

    final first = await WeeklyDigestNotificationCoordinator.notifyIfDue(
      repo: repo,
      audioCues: audio,
      digest: digest,
      enabled: true,
    );
    final second = await WeeklyDigestNotificationCoordinator.notifyIfDue(
      repo: repo,
      audioCues: audio,
      digest: digest,
      enabled: true,
    );
    expect(first, isTrue);
    expect(second, isFalse);
    expect(audio.alertCount, 1);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          latestCompletedWeekDigestProvider.overrideWithValue(digest),
        ],
        child: const MaterialApp(
          home: Scaffold(body: WeeklyDigestCard()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('Weekly Digest'), findsOneWidget);
    expect(find.text('Sessions: 4/4'), findsOneWidget);
    expect(find.text('Tonnage: +6%'), findsOneWidget);

    await tester.tap(find.byTooltip('Dismiss digest'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Weekly Digest'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
