import 'dart:convert';

import 'package:drift/native.dart';
import 'package:fitness_trainer/data/db/app_database.dart';
import 'package:fitness_trainer/data/repositories/drift_data_repository.dart';
import 'package:fitness_trainer/providers/session_providers.dart';
import 'package:fitness_trainer/providers/settings_provider.dart';
import 'package:fitness_trainer/providers/wod_timer_provider.dart';
import 'package:fitness_trainer/services/audio_cue_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _MockAudioCueService implements AudioCueService {
  final alerts = <String>[];
  final spoken = <String>[];
  int clearCount = 0;

  @override
  Stream<String> get onNotificationAction => const Stream.empty();

  @override
  Future<void> speak(
    String text, {
    bool flush = false,
    bool buzz = false,
    double rate = 1.05,
  }) async {
    spoken.add(text);
  }

  @override
  Future<void> stopSpeech() async {}

  @override
  Future<void> showOngoingTimerNotification({
    required String title,
    required String body,
    required int remainingSec,
    required bool isRunning,
  }) async {}

  @override
  Future<void> showAlertNotification({
    required String title,
    required String body,
  }) async {
    alerts.add('$title: $body');
  }

  @override
  Future<void> clearTimerNotification() async {
    clearCount++;
  }

  @override
  Future<bool> requestNotificationPermission() async => true;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late DriftDataRepository repo;
  late _MockAudioCueService audio;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = DriftDataRepository(db);
    audio = _MockAudioCueService();
  });

  tearDown(() => db.close());

  test('persists active running rest timer and hydrates remaining wall-clock seconds', () async {
    final first = RestTimerNotifier(audio, () => const AppPreferencesState(), repo);
    first.start(90, nextLabel: 'Bench Press', adaptiveDeltaSec: 15, sessionId: 'sess_1');
    await Future<void>.delayed(const Duration(milliseconds: 20));
    first.dispose();

    // Verify storage was NOT wiped on dispose.
    final raw = await repo.getSetting(RestTimerNotifier.storageKey);
    expect(raw, isNotNull);
    expect(raw, isNotEmpty);

    final second = RestTimerNotifier(audio, () => const AppPreferencesState(), repo);
    addTearDown(second.dispose);
    await second.hydrate();

    expect(second.state.isVisible, isTrue);
    expect(second.state.isRunning, isTrue);
    expect(second.state.remainingSec, inInclusiveRange(88, 90));
    expect(second.state.nextLabel, 'Bench Press');
    expect(second.state.adaptiveDeltaSec, 15);
    expect(second.state.sessionId, 'sess_1');
  });

  test('hydrates paused rest timer without auto-starting ticker', () async {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    await repo.setSetting(
      RestTimerNotifier.storageKey,
      jsonEncode({
        'endsAtEpochMs': null,
        'pausedRemainingSec': 42,
        'totalSec': 90,
        'isRunning': false,
        'nextLabel': 'Squat',
        'adaptiveDeltaSec': 0,
        'sessionId': 'sess_2',
        'savedAtEpochMs': nowMs,
      }),
    );

    final notifier = RestTimerNotifier(audio, () => const AppPreferencesState(), repo);
    addTearDown(notifier.dispose);
    await notifier.hydrate();

    expect(notifier.state.isVisible, isTrue);
    expect(notifier.state.isRunning, isFalse);
    expect(notifier.state.remainingSec, 42);
    expect(notifier.state.nextLabel, 'Squat');
  });

  test('clears stale (>2h) rest timer silently without firing alert', () async {
    final staleMs = DateTime.now().millisecondsSinceEpoch - (3 * 3600 * 1000);
    await repo.setSetting(
      RestTimerNotifier.storageKey,
      jsonEncode({
        'endsAtEpochMs': staleMs + 90000,
        'pausedRemainingSec': 90,
        'totalSec': 90,
        'isRunning': true,
        'savedAtEpochMs': staleMs,
      }),
    );

    final notifier = RestTimerNotifier(audio, () => const AppPreferencesState(), repo);
    addTearDown(notifier.dispose);
    await notifier.hydrate();

    expect(notifier.state.isVisible, isFalse);
    expect(audio.alerts, isEmpty);
    expect(await repo.getSetting(RestTimerNotifier.storageKey), '');
  });

  test('fires completion alert when running rest timer expired <10m ago', () async {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    await repo.setSetting(
      RestTimerNotifier.storageKey,
      jsonEncode({
        'endsAtEpochMs': nowMs - 15000,
        'pausedRemainingSec': 15,
        'totalSec': 90,
        'isRunning': true,
        'nextLabel': 'Overhead Press',
        'savedAtEpochMs': nowMs - 105000,
      }),
    );

    final notifier = RestTimerNotifier(audio, () => const AppPreferencesState(), repo);
    addTearDown(notifier.dispose);
    await notifier.hydrate();

    expect(notifier.state.isVisible, isFalse);
    expect(audio.alerts.length, 1);
    expect(audio.alerts.first, contains('Rest Complete'));
    expect(await repo.getSetting(RestTimerNotifier.storageKey), '');
  });

  test('persists and hydrates WOD timer with rounds, extra reps, sessionId & cueContext', () async {
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    const ctx = WodCueContext(
      blockTitle: 'AMRAP 10',
      blockType: 'amrap',
      timeCapSec: 600,
      movements: ['10 Burpees', '15 Air Squats'],
    );
    await repo.setSetting(
      WodTimerNotifier.storageKey,
      jsonEncode({
        'activeBlockId': 'blk_wod',
        'sessionId': 'sess_wod',
        'blockTitle': 'AMRAP 10',
        'running': true,
        'accumulatedSec': 100,
        'startedAtEpochMs': nowMs - 25000,
        'amrapRounds': 3,
        'extraReps': 4,
        'cueContext': ctx.toJson(),
        'savedAtEpochMs': nowMs - 25000,
      }),
    );

    final notifier = WodTimerNotifier(audio, () => const AppPreferencesState(), repo);
    addTearDown(notifier.dispose);
    await notifier.hydrate();

    expect(notifier.state.activeBlockId, 'blk_wod');
    expect(notifier.state.sessionId, 'sess_wod');
    expect(notifier.state.blockTitle, 'AMRAP 10');
    expect(notifier.state.running, isTrue);
    expect(notifier.state.elapsedSec, inInclusiveRange(124, 127));
    expect(notifier.state.amrapRounds, 3);
    expect(notifier.state.extraReps, 4);
  });
}
