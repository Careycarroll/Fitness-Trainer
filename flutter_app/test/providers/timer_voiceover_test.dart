import 'package:fitness_trainer/providers/session_providers.dart';
import 'package:fitness_trainer/providers/settings_provider.dart';
import 'package:fitness_trainer/providers/wod_timer_provider.dart';
import 'package:fitness_trainer/services/audio_cue_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _SpokenCall {
  final String text;
  final bool flush;
  final bool buzz;

  const _SpokenCall(this.text, this.flush, this.buzz);
}

class _FakeAudioCueService implements AudioCueService {
  final spoken = <_SpokenCall>[];
  final ongoingTitles = <String>[];
  final alerts = <String>[];
  int clearCount = 0;
  int stopCount = 0;

  @override
  Stream<String> get onNotificationAction => const Stream.empty();

  @override
  Future<void> speak(
    String text, {
    bool flush = false,
    bool buzz = false,
    double rate = 1.05,
  }) async {
    spoken.add(_SpokenCall(text, flush, buzz));
  }

  @override
  Future<void> stopSpeech() async {
    stopCount++;
  }

  @override
  Future<void> showOngoingTimerNotification({
    required String title,
    required String body,
    required int remainingSec,
    required bool isRunning,
  }) async {
    ongoingTitles.add(title);
  }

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

  test('sanitizeForSpeech converts 30s and 1s into spoken seconds', () {
    expect(sanitizeForSpeech('30s Mountain Climbers'), '30 seconds Mountain Climbers');
    expect(sanitizeForSpeech('1s Pause Squat'), '1 second Pause Squat');
    expect(sanitizeForSpeech('Rest (10s) → 45s Plank'), 'Rest, 10 seconds, 45 seconds Plank');
  });

  test('nextCueTriggerSec scales lead time conservatively with spoken length', () {
    final shortTrigger = nextCueTriggerSec('Next: Back Squat', phaseDurationSec: 60);
    final longTrigger = nextCueTriggerSec(
      'Next: 30s Single-Arm Dumbbell Overhead Walking Lunge',
      phaseDurationSec: 60,
    );
    expect(shortTrigger, 7);
    expect(longTrigger, greaterThanOrEqualTo(10));
    expect(
      nextCueTriggerSec(
        'Next: Burpees',
        phaseDurationSec: 10,
        skipIfPhaseJustAnnounced: true,
      ),
      -1,
    );
  });

  group('WodTimerNotifier voiceover & notification cues', () {
    test('separates exercise announcement from crisp countdown ticks and pronounces seconds', () {
      final audio = _FakeAudioCueService();
      const prefs = AppPreferencesState(
        timerVoiceEnabled: true,
        timerBuzzerEnabled: true,
        timerNotificationsEnabled: true,
        wodPrepSec: 5,
      );
      final notifier = WodTimerNotifier(audio, () => prefs);
      const ctx = WodCueContext(
        blockTitle: 'EMOM 2',
        blockType: 'emom',
        roundsTarget: 2,
        movements: ['30s Burpees', '45s Air Squats'],
        roundLabels: ['30s Burpees', '45s Air Squats'],
      );

      // First speak the exercise name, wait for it to finish, then count full 5-4-3-2-1, Begin
      final introDelay = notifier.triggerPrepIntroForTest(cueContext: ctx, prepRemaining: 5);
      expect(introDelay, greaterThanOrEqualTo(2));
      for (var p = 5; p >= 1; p--) {
        notifier.processCueTickForTest(
          blockId: 'blk_1',
          cueContext: ctx,
          prepRemaining: p,
        );
      }

      // Start of Round 1 (elapsed = 0)
      notifier.processCueTickForTest(
        blockId: 'blk_1',
        cueContext: ctx,
        elapsedSec: 0,
      );

      expect(
        audio.spoken.map((c) => c.text).toList(),
        ['30 seconds Burpees', '5', '4', '3', '2', '1', 'Begin'],
      );

      // Near end of Round 1: elapsed 52 (8s left) announces Next, then 55..59 (5..1) counts down cleanly
      audio.spoken.clear();
      for (var e = 52; e <= 59; e++) {
        notifier.processCueTickForTest(
          blockId: 'blk_1',
          cueContext: ctx,
          elapsedSec: e,
        );
      }
      // Transition into Round 2 (elapsed = 60)
      notifier.processCueTickForTest(
        blockId: 'blk_1',
        cueContext: ctx,
        elapsedSec: 60,
      );

      expect(
        audio.spoken.map((c) => c.text).toList(),
        ['Next: 45 seconds Air Squats', '5', '4', '3', '2', '1', 'Round 2. 45 seconds Air Squats'],
      );

      // Completion (elapsed = 120)
      audio.spoken.clear();
      notifier.processCueTickForTest(
        blockId: 'blk_1',
        cueContext: ctx,
        elapsedSec: 120,
      );

      expect(audio.spoken.map((c) => c.text).toList(), ['Workout complete']);
      expect(audio.alerts, hasLength(1));
      expect(audio.alerts.first, contains('WOD Complete'));
      expect(audio.clearCount, greaterThanOrEqualTo(1));

      notifier.dispose();
    });

    test('silences TTS when timerVoiceEnabled is false', () {
      final audio = _FakeAudioCueService();
      const prefs = AppPreferencesState(
        timerVoiceEnabled: false,
        timerBuzzerEnabled: false,
        timerNotificationsEnabled: false,
      );
      final notifier = WodTimerNotifier(audio, () => prefs);
      const ctx = WodCueContext(
        blockTitle: 'Tabata',
        blockType: 'tabata',
        roundsTarget: 2,
        movements: ['Push-Ups'],
      );

      for (var p = 5; p >= 1; p--) {
        notifier.processCueTickForTest(blockId: 'b1', cueContext: ctx, prepRemaining: p);
      }
      notifier.processCueTickForTest(blockId: 'b1', cueContext: ctx, elapsedSec: 0);

      expect(audio.spoken, isEmpty);
      expect(audio.ongoingTitles, isEmpty);
      notifier.dispose();
    });

    test('circuit work-to-rest cue does not repeat duration for Rest (30s) -> 30s Next', () {
      final audio = _FakeAudioCueService();
      const prefs = AppPreferencesState(
        timerVoiceEnabled: true,
        timerBuzzerEnabled: true,
        timerNotificationsEnabled: false,
      );
      final notifier = WodTimerNotifier(audio, () => prefs);
      const ctx = WodCueContext(
        blockTitle: 'Circuit',
        blockType: 'circuit',
        roundsTarget: 2,
        movements: ['30s Mountain Climbers', '30s Burpees'],
        intervalWorkSec: 30,
        intervalRestSec: 30,
      );

      // Start at elapsed 0
      notifier.processCueTickForTest(blockId: 'c1', cueContext: ctx, elapsedSec: 0);
      audio.spoken.clear();

      // 8s left in 30s work phase -> elapsed 22
      notifier.processCueTickForTest(blockId: 'c1', cueContext: ctx, elapsedSec: 22);
      // Enter 30s rest phase -> elapsed 30
      notifier.processCueTickForTest(blockId: 'c1', cueContext: ctx, elapsedSec: 30);

      expect(
        audio.spoken.map((c) => c.text).toList(),
        ['Next: Rest, 30 seconds', 'Rest. Next: 30 seconds Burpees'],
      );
      notifier.dispose();
    });
  });

  group('RestTimerNotifier voiceover & notifications', () {
    test('announces next exercise at 8s, counts down 5..1 cleanly, says Go, and alerts on finish', () {
      final audio = _FakeAudioCueService();
      const prefs = AppPreferencesState(
        timerVoiceEnabled: true,
        timerBuzzerEnabled: true,
        timerNotificationsEnabled: true,
      );
      final notifier = RestTimerNotifier(audio, () => prefs);

      notifier.start(9, nextLabel: 'Back Squat');
      // Tick down from 9 -> 8 -> 7 -> 6 -> 5 -> 4 -> 3 -> 2 -> 1 -> 0
      for (var i = 0; i < 9; i++) {
        notifier.tickOnceForTest();
      }

      expect(
        audio.spoken.map((c) => c.text).toList(),
        ['Next: Back Squat', '5', '4', '3', '2', '1', 'Go'],
      );
      expect(audio.ongoingTitles, isNotEmpty);
      expect(audio.alerts, hasLength(1));
      expect(audio.alerts.first, contains('Rest Complete'));
      expect(audio.alerts.first, contains('Back Squat'));

      notifier.dispose();
    });
  });
}
