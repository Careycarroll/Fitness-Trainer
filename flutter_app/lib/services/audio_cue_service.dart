import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Platform-agnostic interface for hands-free timer voiceover (TTS),
/// beep/vibration cues, and ongoing/alert notifications.
abstract class AudioCueService {
  Future<void> speak(
    String text, {
    bool flush = false,
    bool buzz = false,
    double rate = 1.05,
  });

  Future<void> stopSpeech();

  Future<void> showOngoingTimerNotification({
    required String title,
    required String body,
    required int remainingSec,
    required bool isRunning,
  });

  Future<void> showAlertNotification({
    required String title,
    required String body,
  });

  Future<void> clearTimerNotification();

  Future<bool> requestNotificationPermission();
}

class PlatformAudioCueService implements AudioCueService {
  static const _channel = MethodChannel('com.careycarroll.fitness_trainer/audio_cues');

  @override
  Future<void> speak(
    String text, {
    bool flush = false,
    bool buzz = false,
    double rate = 1.05,
  }) async {
    try {
      await _channel.invokeMethod<void>('speak', {
        'text': text,
        'flush': flush,
        'buzz': buzz,
        'rate': rate,
      });
    } on MissingPluginException {
      // No-op in tests or unsupported platforms
    } catch (_) {}
  }

  @override
  Future<void> stopSpeech() async {
    try {
      await _channel.invokeMethod<void>('stopSpeech');
    } on MissingPluginException {
      // No-op
    } catch (_) {}
  }

  @override
  Future<void> showOngoingTimerNotification({
    required String title,
    required String body,
    required int remainingSec,
    required bool isRunning,
  }) async {
    try {
      await _channel.invokeMethod<void>('showOngoingTimerNotification', {
        'title': title,
        'body': body,
        'remainingSec': remainingSec,
        'isRunning': isRunning,
      });
    } on MissingPluginException {
      // No-op
    } catch (_) {}
  }

  @override
  Future<void> showAlertNotification({
    required String title,
    required String body,
  }) async {
    try {
      await _channel.invokeMethod<void>('showAlertNotification', {
        'title': title,
        'body': body,
      });
    } on MissingPluginException {
      // No-op
    } catch (_) {}
  }

  @override
  Future<void> clearTimerNotification() async {
    try {
      await _channel.invokeMethod<void>('clearTimerNotification');
    } on MissingPluginException {
      // No-op
    } catch (_) {}
  }

  @override
  Future<bool> requestNotificationPermission() async {
    try {
      final granted = await _channel.invokeMethod<bool>('requestNotificationPermission');
      return granted ?? false;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }
}

final audioCueServiceProvider = Provider<AudioCueService>((ref) {
  return PlatformAudioCueService();
});
