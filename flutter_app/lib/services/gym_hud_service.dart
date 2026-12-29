import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Platform bridge for Gym HUD ergonomics (#211):
/// - Keep screen awake (Android FLAG_KEEP_SCREEN_ON / macOS IOKit display assertion)
/// - Optional Android hardware volume-down key capture to complete the focused set
class GymHudService {
  GymHudService() {
    _channel.setMethodCallHandler(_handleNativeCall);
  }

  static const _channel = MethodChannel('com.careycarroll.fitness_trainer/gym_hud');
  final _volumeKeyController = StreamController<String>.broadcast();

  Stream<String> get volumeKeyEvents => _volumeKeyController.stream;

  Future<dynamic> _handleNativeCall(MethodCall call) async {
    if (call.method == 'onVolumeKey') {
      final key = call.arguments?.toString() ?? 'volume_down';
      if (!_volumeKeyController.isClosed) {
        _volumeKeyController.add(key);
      }
    }
    return null;
  }

  Future<void> setKeepScreenOn(bool enabled) async {
    try {
      await _channel.invokeMethod<void>('setKeepScreenOn', {'enabled': enabled});
    } on MissingPluginException {
      // No-op in unit/widget tests or unsupported platforms
    } catch (_) {}
  }

  Future<void> setVolumeKeyCapture(bool enabled) async {
    try {
      await _channel.invokeMethod<void>('setVolumeKeyCapture', {'enabled': enabled});
    } on MissingPluginException {
      // No-op
    } catch (_) {}
  }

  void dispose() {
    _volumeKeyController.close();
  }
}

final gymHudServiceProvider = Provider<GymHudService>((ref) {
  final service = GymHudService();
  ref.onDispose(service.dispose);
  return service;
});
