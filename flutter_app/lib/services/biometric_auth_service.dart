import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';

/// Abstraction over OS biometric/device-passcode authentication (`#243`).
abstract class BiometricAuthService {
  /// Returns true when the device has biometrics or a passcode/PIN configured.
  Future<bool> isDeviceSupported();

  /// Prompts the user to authenticate using biometrics or OS passcode fallback.
  Future<bool> authenticate({required String reason});
}

/// Production [BiometricAuthService] backed by `local_auth`.
class LocalAuthBiometricService implements BiometricAuthService {
  LocalAuthBiometricService({LocalAuthentication? localAuth})
      : _localAuth = localAuth ?? LocalAuthentication();

  final LocalAuthentication _localAuth;

  @override
  Future<bool> isDeviceSupported() async {
    try {
      final supported = await _localAuth.isDeviceSupported();
      if (supported) return true;
      return await _localAuth.canCheckBiometrics;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<bool> authenticate({required String reason}) async {
    try {
      return await _localAuth.authenticate(
        localizedReason: reason,
        options: const AuthenticationOptions(
          biometricOnly: false,
          stickyAuth: true,
        ),
      );
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}
