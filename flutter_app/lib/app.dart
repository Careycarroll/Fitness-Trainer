import 'dart:async';

import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'providers/app_providers.dart';
import 'providers/security_providers.dart';
import 'providers/session_providers.dart';
import 'providers/settings_provider.dart';
import 'providers/sync_provider.dart';
import 'providers/wod_timer_provider.dart';
import 'services/audio_cue_service.dart';
import 'ui/screens/catalog_screen.dart';
import 'ui/screens/log_home_screen.dart';
import 'ui/screens/meals_screen.dart';
import 'ui/screens/planner_screen.dart';
import 'ui/screens/settings_screen.dart';
import 'ui/widgets/settings/settings_category.dart';
import 'ui/screens/templates_screen.dart';
import 'ui/screens/trends_screen.dart';
import 'ui/screens/workout_logger_screen.dart';
import 'ui/shell/app_shell.dart';
import 'ui/theme/app_theme.dart';
import 'ui/widgets/a11y/timer_edge_pulse_overlay.dart';
import 'ui/widgets/command_palette_dialog.dart';
import 'ui/widgets/security/app_lock_overlay.dart';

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
          GoRoute(
            path: '/settings',
            builder: (_, state) => SettingsScreen(
              initialCategory: SettingsCategory.fromQueryValue(
                state.uri.queryParameters['section'],
              ),
            ),
          ),
          GoRoute(path: '/catalog', builder: (_, __) => const CatalogScreen()),
          GoRoute(path: '/templates', builder: (_, __) => const TemplatesScreen()),
          GoRoute(
            path: '/meals',
            builder: (_, state) => MealsScreen(
              initialDate: state.uri.queryParameters['date'],
            ),
          ),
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

class FitnessTrainerApp extends ConsumerStatefulWidget {
  const FitnessTrainerApp({super.key});

  @override
  ConsumerState<FitnessTrainerApp> createState() => _FitnessTrainerAppState();
}

class _FitnessTrainerAppState extends ConsumerState<FitnessTrainerApp>
    with WidgetsBindingObserver {
  StreamSubscription<String>? _notifActionSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(() {
      if (!mounted) return;
      unawaited(ref.read(restTimerProvider.notifier).hydrate());
      unawaited(ref.read(wodTimerProvider.notifier).hydrate());
      unawaited(ref.read(dataRepositoryProvider).purgeExpiredTrash());
      unawaited(ref.read(syncProvider.notifier).syncIfDue());
      _notifActionSub = ref
          .read(audioCueServiceProvider)
          .onNotificationAction
          .listen(_handleNotificationAction);
    });
  }

  void _handleNotificationAction(String action) {
    if (!mounted) return;
    final rest = ref.read(restTimerProvider);
    final wod = ref.read(wodTimerProvider);
    if (action == 'toggle_pause') {
      if (rest.isVisible) {
        ref.read(restTimerProvider.notifier).togglePause();
      } else if (wod.activeBlockId != null) {
        ref.read(wodTimerProvider.notifier).toggleStartPause(wod.activeBlockId!);
      }
    } else if (action == 'skip') {
      if (rest.isVisible) {
        ref.read(restTimerProvider.notifier).skip();
      } else if (wod.activeBlockId != null) {
        ref.read(wodTimerProvider.notifier).reset();
      }
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final now = DateTime.now();
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      ref.read(appLockControllerProvider.notifier).onAppPaused(now);
    } else if (state == AppLifecycleState.resumed) {
      ref.read(appLockControllerProvider.notifier).onAppResumed(now);
      ref.read(restTimerProvider.notifier).syncFromWallClock();
      unawaited(ref.read(syncProvider.notifier).syncIfDue());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _notifActionSub?.cancel();
    super.dispose();
  }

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
  Widget build(BuildContext context) {
    ref.watch(seedBootstrapProvider);
    final uiScale = ref.watch(appPreferencesProvider.select((p) => p.uiScale));
    final effTheme = ref.watch(effectiveThemeProvider);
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

    final isMacOS = !kIsWeb && defaultTargetPlatform == TargetPlatform.macOS;

    return MaterialApp.router(
      title: 'Fitness Trainer',
      debugShowCheckedModeBanner: false,
      themeMode: effTheme.themeMode.toFlutterThemeMode(),
      theme: AppTheme.light(
        accent: effTheme.accentColor,
        palette: effTheme.lightPalette,
      ),
      darkTheme: AppTheme.dark(
        palette: effTheme.darkPalette,
        accent: effTheme.accentColor,
      ),
      routerConfig: router,
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        Widget body = CallbackShortcuts(
          bindings: bindings,
          child: Focus(
            autofocus: true,
            child: AppLockOverlay(
              child: TimerEdgePulseOverlay(
                child: child ?? const SizedBox.shrink(),
              ),
            ),
          ),
        );
        if (isMacOS) {
          body = PlatformMenuBar(
            menus: [
              PlatformMenu(
                label: 'Fitness Trainer',
                menus: [
                  const PlatformMenuItemGroup(
                    members: [
                      PlatformProvidedMenuItem(type: PlatformProvidedMenuItemType.about),
                    ],
                  ),
                  PlatformMenuItemGroup(
                    members: [
                      PlatformMenuItem(
                        label: 'Preferences…',
                        shortcut: const SingleActivator(LogicalKeyboardKey.comma, meta: true),
                        onSelected: () => _goAndClosePalette(router, '/settings'),
                      ),
                    ],
                  ),
                  const PlatformMenuItemGroup(
                    members: [
                      PlatformProvidedMenuItem(type: PlatformProvidedMenuItemType.quit),
                    ],
                  ),
                ],
              ),
              PlatformMenu(
                label: 'Navigate',
                menus: [
                  PlatformMenuItem(
                    label: 'Log',
                    shortcut: const SingleActivator(LogicalKeyboardKey.digit1, meta: true),
                    onSelected: () => _goAndClosePalette(router, '/'),
                  ),
                  PlatformMenuItem(
                    label: 'Plan',
                    shortcut: const SingleActivator(LogicalKeyboardKey.digit2, meta: true),
                    onSelected: () => _goAndClosePalette(router, '/plan'),
                  ),
                  PlatformMenuItem(
                    label: 'Trends',
                    shortcut: const SingleActivator(LogicalKeyboardKey.digit3, meta: true),
                    onSelected: () => _goAndClosePalette(router, '/trends'),
                  ),
                  PlatformMenuItem(
                    label: 'Catalog',
                    shortcut: const SingleActivator(LogicalKeyboardKey.digit4, meta: true),
                    onSelected: () => _goAndClosePalette(router, '/catalog'),
                  ),
                  PlatformMenuItem(
                    label: 'Templates',
                    shortcut: const SingleActivator(LogicalKeyboardKey.digit5, meta: true),
                    onSelected: () => _goAndClosePalette(router, '/templates'),
                  ),
                  PlatformMenuItem(
                    label: 'Meals',
                    shortcut: const SingleActivator(LogicalKeyboardKey.digit6, meta: true),
                    onSelected: () => _goAndClosePalette(router, '/meals'),
                  ),
                  PlatformMenuItem(
                    label: 'Settings',
                    shortcut: const SingleActivator(LogicalKeyboardKey.digit7, meta: true),
                    onSelected: () => _goAndClosePalette(router, '/settings'),
                  ),
                  PlatformMenuItemGroup(
                    members: [
                      PlatformMenuItem(
                        label: 'Command Palette',
                        shortcut: const SingleActivator(LogicalKeyboardKey.keyK, meta: true),
                        onSelected: () => _togglePalette(router),
                      ),
                    ],
                  ),
                ],
              ),
              PlatformMenu(
                label: 'View',
                menus: [
                  PlatformMenuItem(
                    label: 'Toggle Command Palette',
                    shortcut: const SingleActivator(LogicalKeyboardKey.keyK, meta: true),
                    onSelected: () => _togglePalette(router),
                  ),
                ],
              ),
            ],
            child: body,
          );
        }
        return MediaQuery(
          data: mq.copyWith(textScaler: TextScaler.linear(uiScale)),
          child: body,
        );
      },
    );
  }
}
