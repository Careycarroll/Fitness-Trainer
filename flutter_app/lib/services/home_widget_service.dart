import 'dart:async';

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Deep-link action launched from an Android home-screen widget tap.
class HomeWidgetAction {
  final String action;
  final String? sessionId;
  final String? isoDate;

  const HomeWidgetAction({
    required this.action,
    this.sessionId,
    this.isoDate,
  });

  static HomeWidgetAction? fromMap(Map<dynamic, dynamic>? raw) {
    if (raw == null) return null;
    final action = raw['action']?.toString().trim();
    if (action == null || action.isEmpty) return null;
    final sessionId = raw['sessionId']?.toString().trim();
    final isoDate = raw['isoDate']?.toString().trim();
    return HomeWidgetAction(
      action: action,
      sessionId: (sessionId == null || sessionId.isEmpty) ? null : sessionId,
      isoDate: (isoDate == null || isoDate.isEmpty) ? null : isoDate,
    );
  }
}

/// Identifiers for Android `AppWidgetProvider` pinning requests.
enum AndroidWidgetKind {
  todayWorkout('today_workout', "Today's Workout"),
  weeklyProgress('weekly_progress', 'Weekly Progress'),
  todayMacros('today_macros', "Today's Macros"),
  volumeLandmarks('volume_landmarks', 'MEV–MRV & Deload'),
  bodyweight('bodyweight', 'Bodyweight Weigh-In');

  const AndroidWidgetKind(this.id, this.label);
  final String id;
  final String label;
}

/// Native platform channel bridge for Android Home-Screen Widgets (`#263`).
/// Gracefully no-ops on macOS, Web, and unit/widget tests.
class HomeWidgetService {
  HomeWidgetService() {
    _channel.setMethodCallHandler(_handleNativeCall);
  }

  static const _channel =
      MethodChannel('com.careycarroll.fitness_trainer/home_widget');

  final _actionController = StreamController<HomeWidgetAction>.broadcast();

  Stream<HomeWidgetAction> get onWidgetAction => _actionController.stream;

  bool get isSupported =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Future<dynamic> _handleNativeCall(MethodCall call) async {
    if (call.method == 'onWidgetAction') {
      final args = call.arguments;
      if (args is Map) {
        final action = HomeWidgetAction.fromMap(args);
        if (action != null && !_actionController.isClosed) {
          _actionController.add(action);
        }
      }
    }
    return null;
  }

  Future<void> updateSnapshot(String jsonPayload) async {
    if (!isSupported) return;
    try {
      await _channel.invokeMethod<void>('updateSnapshot', {
        'json': jsonPayload,
      });
    } on MissingPluginException {
      // No-op in tests or unsupported platforms.
    } catch (_) {}
  }

  Future<HomeWidgetAction?> getInitialAction() async {
    if (!isSupported) return null;
    try {
      final res =
          await _channel.invokeMethod<Map<dynamic, dynamic>>('getInitialAction');
      return HomeWidgetAction.fromMap(res);
    } on MissingPluginException {
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<bool> canPinWidgets() async {
    if (!isSupported) return false;
    try {
      return (await _channel.invokeMethod<bool>('canPinWidgets')) ?? false;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> requestPinWidget(AndroidWidgetKind kind) async {
    if (!isSupported) return false;
    try {
      return (await _channel.invokeMethod<bool>('requestPinWidget', {
            'widgetType': kind.id,
          })) ??
          false;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }

  void dispose() {
    _actionController.close();
  }
}

final homeWidgetServiceProvider = Provider<HomeWidgetService>((ref) {
  final service = HomeWidgetService();
  ref.onDispose(service.dispose);
  return service;
});
