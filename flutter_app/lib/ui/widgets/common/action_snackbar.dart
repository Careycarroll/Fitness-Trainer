import 'package:flutter/material.dart';

/// Shows an auto-dismissing action [SnackBar] (e.g., Undo or quick navigation).
///
/// Explicitly sets `persist: false` so Flutter 3.38+ does not pin action
/// snackbars indefinitely, includes a close icon (`×`), and clears any stale
/// queued snackbars before showing.
ScaffoldFeatureController<SnackBar, SnackBarClosedReason> showActionSnackBar(
  ScaffoldMessengerState messenger, {
  required String message,
  required String actionLabel,
  required VoidCallback onAction,
  Duration duration = const Duration(seconds: 5),
}) {
  messenger.clearSnackBars();
  return messenger.showSnackBar(
    SnackBar(
      persist: false,
      showCloseIcon: true,
      duration: duration,
      content: Text(message),
      action: SnackBarAction(
        label: actionLabel,
        onPressed: onAction,
      ),
    ),
  );
}
