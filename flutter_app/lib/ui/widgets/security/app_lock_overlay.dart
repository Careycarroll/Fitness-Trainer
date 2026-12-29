import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/security_providers.dart';

/// Full-screen opaque overlay covering sensitive app data when locked (`#243`).
///
/// Obscures workouts, bodyweight, and meal logs in both the live UI and
/// Android/macOS app-switcher snapshots, and blocks pointer/focus leakage.
class AppLockOverlay extends ConsumerWidget {
  const AppLockOverlay({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lock = ref.watch(appLockControllerProvider);
    final scheme = Theme.of(context).colorScheme;

    return Stack(
      children: [
        ExcludeSemantics(
          excluding: lock.isLocked,
          child: AbsorbPointer(
            absorbing: lock.isLocked,
            child: child,
          ),
        ),
        if (lock.isLocked)
          Positioned.fill(
            child: FocusScope(
              autofocus: true,
              child: Material(
                key: const ValueKey('app_lock_overlay'),
                color: scheme.surface,
                child: SafeArea(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 360),
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 72,
                              height: 72,
                              decoration: BoxDecoration(
                                color: scheme.primaryContainer,
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.lock_outline,
                                size: 36,
                                color: scheme.onPrimaryContainer,
                              ),
                            ),
                            const SizedBox(height: 20),
                            Text(
                              'Fitness Trainer Locked',
                              textAlign: TextAlign.center,
                              style: Theme.of(context)
                                  .textTheme
                                  .headlineSmall
                                  ?.copyWith(fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              'Authenticate with biometrics or your device passcode to continue.',
                              textAlign: TextAlign.center,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodyMedium
                                  ?.copyWith(color: scheme.onSurfaceVariant),
                            ),
                            if (lock.lastError != null) ...[
                              const SizedBox(height: 16),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  color: scheme.errorContainer,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  lock.lastError!,
                                  textAlign: TextAlign.center,
                                  style: Theme.of(context)
                                      .textTheme
                                      .bodySmall
                                      ?.copyWith(color: scheme.onErrorContainer),
                                ),
                              ),
                            ],
                            const SizedBox(height: 24),
                            FilledButton.icon(
                              icon: lock.isAuthenticating
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.lock_open),
                              label: Text(
                                lock.isAuthenticating ? 'Unlocking…' : 'Unlock',
                              ),
                              onPressed: lock.isAuthenticating
                                  ? null
                                  : () => ref
                                      .read(appLockControllerProvider.notifier)
                                      .unlock(),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
