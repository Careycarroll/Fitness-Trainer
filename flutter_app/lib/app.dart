import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'providers/app_providers.dart';
import 'providers/settings_provider.dart';
import 'ui/screens/catalog_screen.dart';
import 'ui/screens/log_home_screen.dart';
import 'ui/screens/meals_screen.dart';
import 'ui/screens/planner_screen.dart';
import 'ui/screens/settings_screen.dart';
import 'ui/screens/templates_screen.dart';
import 'ui/screens/trends_screen.dart';
import 'ui/screens/workout_logger_screen.dart';
import 'ui/shell/app_shell.dart';
import 'ui/theme/app_theme.dart';
import 'ui/widgets/command_palette_dialog.dart';

final _rootNavigatorKey = GlobalKey<NavigatorState>();

final _routerProvider = Provider<GoRouter>((ref) {
  return GoRouter(
    navigatorKey: _rootNavigatorKey,
    initialLocation: '/',
    routes: [
      ShellRoute(
        builder: (context, state, child) => AppShell(
          location: state.uri.path,
          child: child,
        ),
        routes: [
          GoRoute(path: '/', builder: (_, __) => const LogHomeScreen()),
          GoRoute(path: '/plan', builder: (_, __) => const PlannerScreen()),
          GoRoute(path: '/trends', builder: (_, __) => const TrendsScreen()),
          GoRoute(path: '/settings', builder: (_, __) => const SettingsScreen()),
          GoRoute(path: '/catalog', builder: (_, __) => const CatalogScreen()),
          GoRoute(path: '/templates', builder: (_, __) => const TemplatesScreen()),
          GoRoute(path: '/meals', builder: (_, __) => const MealsScreen()),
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

  void _goAndClosePalette(GoRouter router, String route) {
    final navCtx = _rootNavigatorKey.currentContext;
    if (isCommandPaletteOpen && navCtx != null) {
      Navigator.of(navCtx, rootNavigator: true).maybePop();
    }
    router.go(route);
  }

  void _togglePalette(GoRouter router) {
    final navCtx = _rootNavigatorKey.currentContext;
    if (navCtx != null) {
      showCommandPalette(navCtx, router: router);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(seedBootstrapProvider);
    final prefs = ref.watch(appPreferencesProvider);
    final router = ref.watch(_routerProvider);

    const menuRoutes = <(LogicalKeyboardKey, String)>[
      (LogicalKeyboardKey.digit1, '/'),
      (LogicalKeyboardKey.digit2, '/plan'),
      (LogicalKeyboardKey.digit3, '/trends'),
      (LogicalKeyboardKey.digit4, '/catalog'),
      (LogicalKeyboardKey.digit5, '/templates'),
      (LogicalKeyboardKey.digit6, '/meals'),
      (LogicalKeyboardKey.digit7, '/settings'),
    ];

    final bindings = <ShortcutActivator, VoidCallback>{
      const SingleActivator(LogicalKeyboardKey.keyK, meta: true): () => _togglePalette(router),
      const SingleActivator(LogicalKeyboardKey.keyK, control: true): () => _togglePalette(router),
      for (final (key, route) in menuRoutes) ...{
        SingleActivator(key, meta: true): () => _goAndClosePalette(router, route),
        SingleActivator(key, control: true): () => _goAndClosePalette(router, route),
      },
    };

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
          child: CallbackShortcuts(
            bindings: bindings,
            child: Focus(
              autofocus: true,
              child: child ?? const SizedBox.shrink(),
            ),
          ),
        );
      },
    );
  }
}
