import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/biometric_auth_service.dart';
import '../services/secure_secret_store.dart';
import 'settings_provider.dart';

/// Single OS keychain boundary provider for all sensitive credentials (`#242`).
final secureSecretStoreProvider = Provider<SecureSecretStore>(
  (ref) => KeychainSecretStore(),
);

/// Device biometric/passcode authentication provider (`#243`).
final biometricAuthServiceProvider = Provider<BiometricAuthService>(
  (ref) => LocalAuthBiometricService(),
);

/// Whether the current device supports biometrics or passcode authentication.
final deviceSupportsLockProvider = FutureProvider<bool>(
  (ref) => ref.watch(biometricAuthServiceProvider).isDeviceSupported(),
);

class AppLockState {
  final bool isLocked;
  final bool isAuthenticating;
  final String? lastError;
  final DateTime? backgroundedAt;

  const AppLockState({
    this.isLocked = false,
    this.isAuthenticating = false,
    this.lastError,
    this.backgroundedAt,
  });

  AppLockState copyWith({
    bool? isLocked,
    bool? isAuthenticating,
    String? lastError,
    bool clearError = false,
    DateTime? backgroundedAt,
    bool clearBackgroundedAt = false,
  }) =>
      AppLockState(
        isLocked: isLocked ?? this.isLocked,
        isAuthenticating: isAuthenticating ?? this.isAuthenticating,
        lastError: clearError ? null : (lastError ?? this.lastError),
        backgroundedAt:
            clearBackgroundedAt ? null : (backgroundedAt ?? this.backgroundedAt),
      );
}

/// Manages cold-start lock, background grace timer, and OS auth prompts (`#243`).
class AppLockController extends StateNotifier<AppLockState> {
  AppLockController({
    required BiometricAuthService auth,
    required bool Function() readEnabled,
    required int Function() readGraceSec,
    required Future<void> Function(bool enabled) writeEnabled,
    bool initialLocked = false,
    Future<void>? waitUntilReady,
    bool autoPromptOnInit = true,
  })  : _auth = auth,
        _readEnabled = readEnabled,
        _readGraceSec = readGraceSec,
        _writeEnabled = writeEnabled,
        _autoPromptOnInit = autoPromptOnInit,
        super(AppLockState(isLocked: initialLocked)) {
    _init(waitUntilReady);
  }

  final BiometricAuthService _auth;
  final bool Function() _readEnabled;
  final int Function() _readGraceSec;
  final Future<void> Function(bool enabled) _writeEnabled;
  final bool _autoPromptOnInit;

  bool _unlockedThisLaunch = false;

  Future<void> _init(Future<void>? waitUntilReady) async {
    if (waitUntilReady != null) {
      await waitUntilReady;
    }
    if (!mounted) return;
    if (_readEnabled() && !_unlockedThisLaunch) {
      state = state.copyWith(isLocked: true, clearError: true);
      if (_autoPromptOnInit) {
        unawaited(unlock());
      }
    }
  }

  void onAppPaused(DateTime now) {
    if (!_readEnabled() || state.isLocked) return;
    state = state.copyWith(backgroundedAt: now);
  }

  void onAppResumed(DateTime now) {
    if (!_readEnabled()) return;
    if (state.isLocked) {
      if (!state.isAuthenticating) {
        unawaited(unlock());
      }
      return;
    }
    final bgAt = state.backgroundedAt;
    if (bgAt == null) return;
    final elapsedSec = now.difference(bgAt).inSeconds;
    if (elapsedSec >= _readGraceSec()) {
      state = state.copyWith(
        isLocked: true,
        clearBackgroundedAt: true,
        clearError: true,
      );
      unawaited(unlock());
    } else {
      state = state.copyWith(clearBackgroundedAt: true);
    }
  }

  Future<bool> unlock() async {
    if (state.isAuthenticating) return false;
    state = state.copyWith(isAuthenticating: true, clearError: true);
    try {
      final ok = await _auth.authenticate(reason: 'Unlock Fitness Trainer');
      if (!mounted) return ok;
      if (ok) {
        _unlockedThisLaunch = true;
        state = state.copyWith(
          isLocked: false,
          isAuthenticating: false,
          clearError: true,
          clearBackgroundedAt: true,
        );
        return true;
      }
      state = state.copyWith(
        isLocked: true,
        isAuthenticating: false,
        lastError: 'Authentication cancelled or failed. Tap Unlock to try again.',
      );
      return false;
    } catch (_) {
      if (!mounted) return false;
      state = state.copyWith(
        isLocked: true,
        isAuthenticating: false,
        lastError: 'Unable to verify identity. Tap Unlock to try again.',
      );
      return false;
    }
  }

  Future<bool> enableLock() async {
    final supported = await _auth.isDeviceSupported();
    if (!supported) {
      if (mounted) {
        state = state.copyWith(lastError: 'No device lock screen configured.');
      }
      return false;
    }
    final ok = await _auth.authenticate(
      reason: 'Confirm identity to enable App Lock',
    );
    if (!ok || !mounted) return false;
    _unlockedThisLaunch = true;
    await _writeEnabled(true);
    if (mounted) {
      state = state.copyWith(
        isLocked: false,
        clearError: true,
        clearBackgroundedAt: true,
      );
    }
    return true;
  }

  Future<bool> disableLock() async {
    final ok = await _auth.authenticate(
      reason: 'Confirm identity to disable App Lock',
    );
    if (!ok || !mounted) return false;
    await _writeEnabled(false);
    if (mounted) {
      state = state.copyWith(
        isLocked: false,
        clearError: true,
        clearBackgroundedAt: true,
      );
    }
    return true;
  }
}

final appLockControllerProvider =
    StateNotifierProvider<AppLockController, AppLockState>((ref) {
  final prefsNotifier = ref.read(appPreferencesProvider.notifier);
  return AppLockController(
    auth: ref.watch(biometricAuthServiceProvider),
    readEnabled: () => ref.read(appPreferencesProvider).appLockEnabled,
    readGraceSec: () => ref.read(appPreferencesProvider).appLockGraceSec,
    writeEnabled: prefsNotifier.setAppLockEnabled,
    initialLocked: ref.read(appPreferencesProvider).appLockEnabled,
    waitUntilReady: prefsNotifier.ready,
  );
});
