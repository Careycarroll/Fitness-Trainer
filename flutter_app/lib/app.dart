import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'providers/app_providers.dart';
import 'providers/settings_provider.dart';
import 'ui/screens/catalog_placeholder.dart';
import 'ui/screens/log_home_screen.dart';
import 'ui/screens/meals_placeholder.dart';
import 'ui/screens/planner_placeholder.dart';
import 'ui/screens/settings_screen.dart';
import 'ui/screens/templates_placeholder.dart';
import 'ui/screens/trends_placeholder.dart';
import 'ui/screens/workout_logger_screen.dart';
import 'ui/shell/app_shell.dart';
import 'ui/theme/app_theme.dart';

final _routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    initialLocation: '/',
    routes: [
      ShellRoute(
        builder: (context, state, child) => AppShell(
          location: state.uri.path,
          child: child,
        ),
        routes: [
          GoRoute(path: '/', builder: (_, __) => const LogHomeScreen()),
          GoRoute(path: '/plan', builder: (_, __) => const PlannerPlaceholder()),
          GoRoute(path: '/trends', builder: (_, __) => const TrendsPlaceholder()),
          GoRoute(path: '/settings', builder: (_, __) => const SettingsScreen()),
          GoRoute(path: '/catalog', builder: (_, __) => const CatalogPlaceholder()),
          GoRoute(path: '/templates', builder: (_, __) => const TemplatesPlaceholder()),
          GoRoute(path: '/meals', builder: (_, __) => const MealsPlaceholder()),
        ],
      ),
      GoRoute(
        path: '/session/:sessionId',
        builder: (_, state) => WorkoutLoggerScreen(
          sessionId: state.pathParameters['sessionId']!,
        ),
      ),
    ],
  );
});

class FitnessTrainerApp extends ConsumerWidget {
  const FitnessTrainerApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(seedBootstrapProvider);
    final prefs = ref.watch(appPreferencesProvider);
    final router = ref.watch(_routerProvider);

    return MaterialApp.router(
      title: 'Fitness Trainer',
      debugShowCheckedModeBanner: false,
      themeMode: prefs.themeMode.toFlutterThemeMode(),
      theme: AppTheme.light(accent: prefs.accentColor),
      darkTheme: AppTheme.dark(
        palette: prefs.colorTheme,
        accent: prefs.accentColor,
      ),
      routerConfig: router,
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        return MediaQuery(
          data: mq.copyWith(textScaler: TextScaler.linear(prefs.uiScale)),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
