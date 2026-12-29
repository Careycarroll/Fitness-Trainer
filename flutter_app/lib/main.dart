import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'services/diagnostic_log_service.dart';

Future<void> main() async {
  await runZonedGuarded(() async {
    WidgetsFlutterBinding.ensureInitialized();
    await DiagnosticLogService.instance.init();

    FlutterError.onError = (details) {
      FlutterError.presentError(details);
      unawaited(
        DiagnosticLogService.instance.recordError(
          'FlutterError',
          details.exception,
          details.stack,
        ),
      );
    };

    PlatformDispatcher.instance.onError = (error, stack) {
      unawaited(
        DiagnosticLogService.instance.recordError('PlatformError', error, stack),
      );
      return true;
    };

    runApp(const ProviderScope(child: FitnessTrainerApp()));
  }, (error, stack) {
    unawaited(
      DiagnosticLogService.instance.recordError('ZoneError', error, stack),
    );
  });
}
