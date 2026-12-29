import 'package:fitness_trainer/providers/session_providers.dart';
import 'package:fitness_trainer/providers/settings_provider.dart';
import 'package:fitness_trainer/providers/wod_timer_provider.dart';
import 'package:fitness_trainer/services/audio_cue_service.dart';
import 'package:fitness_trainer/ui/widgets/active_timer_mini_bar.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _SilentAudio implements AudioCueService {
  @override
  Stream<String> get onNotificationAction => const Stream.empty();
  @override
  Future<void> speak(String text, {bool flush = false, bool buzz = false, double rate = 1.05}) async {}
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
  Future<void> showAlertNotification({required String title, required String body}) async {}
  @override
  Future<void> clearTimerNotification() async {}
  @override
  Future<bool> requestNotificationPermission() async => true;
}

void main() {
  testWidgets('renders nothing when both rest and WOD timers are idle', (tester) async {
    final audio = _SilentAudio();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          audioCueServiceProvider.overrideWithValue(audio),
          inProgressSessionProvider.overrideWith((_) => Stream.value(null)),
          restTimerProvider.overrideWith((_) => RestTimerNotifier(audio, () => const AppPreferencesState())),
          wodTimerProvider.overrideWith((_) => WodTimerNotifier(audio, () => const AppPreferencesState())),
        ],
        child: const MaterialApp(home: Scaffold(body: ActiveTimerMiniBar())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.bySemanticsLabel('Active workout timer'), findsNothing);
    expect(find.text('+15s'), findsNothing);
  });

  testWidgets('renders rest timer controls and +15s / Skip mutate restTimerProvider', (tester) async {
    final audio = _SilentAudio();
    final restNotifier = RestTimerNotifier(audio, () => const AppPreferencesState());
    final wodNotifier = WodTimerNotifier(audio, () => const AppPreferencesState());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          audioCueServiceProvider.overrideWithValue(audio),
          inProgressSessionProvider.overrideWith((_) => Stream.value(null)),
          restTimerProvider.overrideWith((_) => restNotifier),
          wodTimerProvider.overrideWith((_) => wodNotifier),
        ],
        child: const MaterialApp(home: Scaffold(body: ActiveTimerMiniBar())),
      ),
    );

    restNotifier.start(60, nextLabel: 'Bench Press', sessionId: 'sess_1');
    await tester.pump();

    expect(find.textContaining('REST'), findsOneWidget);
    expect(find.text('Next: Bench Press'), findsOneWidget);
    expect(find.text('+15s'), findsOneWidget);

    await tester.tap(find.text('+15s'));
    await tester.pump();
    expect(restNotifier.state.remainingSec, greaterThanOrEqualTo(74));

    await tester.tap(find.byTooltip('Skip Rest'));
    await tester.pump();
    expect(restNotifier.state.isVisible, isFalse);
    expect(find.text('Next: Bench Press'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });

  testWidgets('renders WOD clock and Pause/Resume when WOD timer is active and rest is idle', (tester) async {
    final audio = _SilentAudio();
    final restNotifier = RestTimerNotifier(audio, () => const AppPreferencesState());
    final wodNotifier = WodTimerNotifier(audio, () => const AppPreferencesState());

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          audioCueServiceProvider.overrideWithValue(audio),
          inProgressSessionProvider.overrideWith((_) => Stream.value(null)),
          restTimerProvider.overrideWith((_) => restNotifier),
          wodTimerProvider.overrideWith((_) => wodNotifier),
        ],
        child: const MaterialApp(home: Scaffold(body: ActiveTimerMiniBar())),
      ),
    );

    wodNotifier.toggleStartPause(
      'blk_1',
      sessionId: 'sess_wod',
      prepSec: 0,
      cueContext: const WodCueContext(blockTitle: 'EMOM 12', blockType: 'emom'),
    );
    await tester.pump();

    expect(find.textContaining('WOD'), findsOneWidget);
    expect(find.text('EMOM 12'), findsOneWidget);
    expect(find.byTooltip('Pause WOD'), findsOneWidget);

    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 1100)));
    await tester.tap(find.byTooltip('Pause WOD'));
    await tester.pump();
    expect(wodNotifier.state.running, isFalse);
    expect(wodNotifier.state.accumulatedSec, greaterThanOrEqualTo(1));
    expect(find.byTooltip('Resume WOD'), findsOneWidget);

    await tester.tap(find.byTooltip('Reset WOD'));
    await tester.pump();
    expect(find.text('EMOM 12'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  });
}
