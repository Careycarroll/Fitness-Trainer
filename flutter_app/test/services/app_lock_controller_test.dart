import 'package:fitness_trainer/providers/security_providers.dart';
import 'package:fitness_trainer/services/biometric_auth_service.dart';
import 'package:fitness_trainer/ui/widgets/security/app_lock_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeBiometricAuth implements BiometricAuthService {
  bool supported;
  bool nextResult;
  int authCalls = 0;

  _FakeBiometricAuth({this.supported = true, this.nextResult = true});

  @override
  Future<bool> isDeviceSupported() async => supported;

  @override
  Future<bool> authenticate({required String reason}) async {
    authCalls++;
    return nextResult;
  }
}

void main() {
  test('disabled lock never locks on start, pause, or resume', () async {
    final auth = _FakeBiometricAuth();
    final ctrl = AppLockController(
      auth: auth,
      readEnabled: () => false,
      readGraceSec: () => 0,
      writeEnabled: (_) async {},
    );
    addTearDown(ctrl.dispose);

    expect(ctrl.state.isLocked, isFalse);
    ctrl.onAppPaused(DateTime(2026, 12, 29, 10, 0, 0));
    ctrl.onAppResumed(DateTime(2026, 12, 29, 12, 0, 0));
    expect(ctrl.state.isLocked, isFalse);
    expect(auth.authCalls, 0);
  });

  test('enabled lock starts locked, handles failure & success, and honors grace period', () async {
    final auth = _FakeBiometricAuth(nextResult: false);
    var enabled = true;
    var graceSec = 60;
    final ctrl = AppLockController(
      auth: auth,
      readEnabled: () => enabled,
      readGraceSec: () => graceSec,
      writeEnabled: (v) async => enabled = v,
      initialLocked: true,
      autoPromptOnInit: false,
    );
    addTearDown(ctrl.dispose);

    expect(ctrl.state.isLocked, isTrue);

    // Failed auth keeps screen locked and surfaces error.
    final failOk = await ctrl.unlock();
    expect(failOk, isFalse);
    expect(ctrl.state.isLocked, isTrue);
    expect(ctrl.state.lastError, isNotNull);

    // Successful auth unlocks.
    auth.nextResult = true;
    final passOk = await ctrl.unlock();
    expect(passOk, isTrue);
    expect(ctrl.state.isLocked, isFalse);
    expect(ctrl.state.lastError, isNull);

    // Resume within grace period (< 60s) stays unlocked.
    final t0 = DateTime(2026, 12, 29, 10, 0, 0);
    ctrl.onAppPaused(t0);
    ctrl.onAppResumed(t0.add(const Duration(seconds: 30)));
    expect(ctrl.state.isLocked, isFalse);

    // Resume past grace period (>= 60s) re-locks and prompts auth.
    final callsBefore = auth.authCalls;
    ctrl.onAppPaused(t0);
    auth.nextResult = false;
    ctrl.onAppResumed(t0.add(const Duration(seconds: 60)));
    await Future<void>.delayed(Duration.zero);
    expect(auth.authCalls, callsBefore + 1);
    expect(ctrl.state.isLocked, isTrue);
  });

  test('enableLock requires supported device and live verification', () async {
    final unsupported = _FakeBiometricAuth(supported: false);
    var enabled = false;
    final ctrl = AppLockController(
      auth: unsupported,
      readEnabled: () => enabled,
      readGraceSec: () => 60,
      writeEnabled: (v) async => enabled = v,
    );
    addTearDown(ctrl.dispose);

    expect(await ctrl.enableLock(), isFalse);
    expect(enabled, isFalse);
    expect(unsupported.authCalls, 0);

    unsupported.supported = true;
    unsupported.nextResult = true;
    expect(await ctrl.enableLock(), isTrue);
    expect(enabled, isTrue);
    expect(unsupported.authCalls, 1);
  });

  testWidgets('AppLockOverlay obscures child when locked and unlocks on tap', (tester) async {
    final auth = _FakeBiometricAuth(nextResult: false);
    final ctrl = AppLockController(
      auth: auth,
      readEnabled: () => true,
      readGraceSec: () => 60,
      writeEnabled: (_) async {},
      initialLocked: true,
      autoPromptOnInit: false,
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appLockControllerProvider.overrideWith((_) => ctrl),
        ],
        child: const MaterialApp(
          home: AppLockOverlay(
            child: Scaffold(body: Text('Sensitive Workout Log')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('app_lock_overlay')), findsOneWidget);
    expect(find.text('Fitness Trainer Locked'), findsOneWidget);

    // Tapping Unlock while auth returns false keeps overlay locked.
    await tester.tap(find.text('Unlock'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('app_lock_overlay')), findsOneWidget);
    expect(auth.authCalls, 1);

    // Next attempt succeeds and removes overlay.
    auth.nextResult = true;
    await tester.tap(find.text('Unlock'));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('app_lock_overlay')), findsNothing);
    expect(find.text('Sensitive Workout Log'), findsOneWidget);
  });
}
