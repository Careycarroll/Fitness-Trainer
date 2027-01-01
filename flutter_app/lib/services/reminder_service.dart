import 'dart:async';

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'home_widget_service.dart';

/// Platform channel bridge to native local reminders:
/// - Android: AlarmManager + BroadcastReceiver (`ft_workout_reminders` channel)
/// - macOS: UNUserNotificationCenter (`FT_WORKOUT_REMINDER` category + Snooze 1h)
class ReminderService {
  ReminderService() {
    if (isSupported) {
      _channel.setMethodCallHandler(_handleMethodCall);
    }
  }

  static const _channel =
      MethodChannel('com.careycarroll.fitness_trainer/reminders');

  final _actionController = StreamController<HomeWidgetAction>.broadcast();

  Stream<HomeWidgetAction> get onReminderAction => _actionController.stream;

  bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.macOS);

  Future<dynamic> _handleMethodCall(MethodCall call) async {
    if (call.method == 'onReminderAction' && call.arguments is Map) {
      final raw = Map<Object?, Object?>.from(call.arguments as Map);
      final action = raw['action']?.toString();
      if (action != null && action.isNotEmpty) {
        _actionController.add(
          HomeWidgetAction(
            action: action,
            sessionId: raw['sessionId']?.toString(),
            isoDate: raw['isoDate']?.toString(),
          ),
        );
      }
    }
    return null;
  }

  Future<void> scheduleReminders(String jsonPayload) async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<void>(
        'scheduleReminders',
        {'json': jsonPayload},
      );
    } catch (_) {}
  }

  Future<void> cancelAll() async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<void>('cancelAll');
    } catch (_) {}
  }

  Future<bool> sendTestReminder() async {
    if (!isSupported) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('sendTestReminder');
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> hasNotificationPermission() async {
    if (!isSupported) return true;
    try {
      final ok = await _channel.invokeMethod<bool>('hasNotificationPermission');
      return ok ?? true;
    } catch (_) {
      return true;
    }
  }

  Future<bool> openNotificationSettings() async {
    if (!isSupported) return false;
    try {
      final ok = await _channel.invokeMethod<bool>('openNotificationSettings');
      return ok ?? false;
    } catch (_) {
      return false;
    }
  }

  void dispose() {
    _actionController.close();
  }
}

final reminderServiceProvider = Provider<ReminderService>((ref) {
  final svc = ReminderService();
  ref.onDispose(svc.dispose);
  return svc;
});
