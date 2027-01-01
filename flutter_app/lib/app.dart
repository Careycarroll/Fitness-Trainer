import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart' show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'engine/planner_engine.dart';
import 'providers/app_providers.dart';
import 'providers/engine_providers.dart';
import 'providers/home_widget_provider.dart';
import 'providers/logger_controller.dart';
import 'providers/reminder_provider.dart';
import 'providers/security_providers.dart';
import 'providers/session_providers.dart';
import 'providers/settings_provider.dart';
import 'providers/sync_provider.dart';
import 'providers/wod_timer_provider.dart';
import 'services/audio_cue_service.dart';
import 'services/home_widget_service.dart';
import 'services/reminder_service.dart';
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
import 'ui/widgets/common/bodyweight_checkin_dialog.dart';
import 'ui/widgets/logger/readiness_checkin_dialog.dart';
import 'ui/widgets/quick_log/quick_log_sheet.dart';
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
            path: '/profile',
            builder: (_, state) => ProfileScreen(
              initialCategory: SettingsCategory.fromQueryValue(
                state.uri.queryParameters['section'],
              ),
              initialSectionId: state.uri.queryParameters['highlight'],
            ),
          ),
          GoRoute(
            path: '/settings',
            redirect: (_, state) {
              final cat = SettingsCategory.fromQueryValue(
                state.uri.queryParameters['section'],
              );
              if (cat != null && cat.isProfileCategory) {
                final hl = state.uri.queryParameters['highlight'];
                final suffix = (hl != null && hl.isNotEmpty) ? '&highlight=$hl' : '';
                return '/profile?section=${cat.queryValue}$suffix';
              }
              return null;
            },
            builder: (_, state) => SettingsScreen(
              initialCategory: SettingsCategory.fromQueryValue(
                state.uri.queryParameters['section'],
              ),
              initialSectionId: state.uri.queryParameters['highlight'],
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
  StreamSubscription<HomeWidgetAction>? _widgetActionSub;
  StreamSubscription<HomeWidgetAction>? _reminderActionSub;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    Future.microtask(() async {
      if (!mounted) return;
      unawaited(ref.read(restTimerProvider.notifier).hydrate());
      unawaited(ref.read(wodTimerProvider.notifier).hydrate());
      unawaited(ref.read(dataRepositoryProvider).purgeExpiredTrash());
      unawaited(ref.read(syncProvider.notifier).syncIfDue());
      _notifActionSub = ref
          .read(audioCueServiceProvider)
          .onNotificationAction
          .listen(_handleNotificationAction);
      final widgetSvc = ref.read(homeWidgetServiceProvider);
      _widgetActionSub = widgetSvc.onWidgetAction.listen((a) {
        unawaited(_handleWidgetAction(a));
      });
      _reminderActionSub = ref
          .read(reminderServiceProvider)
          .onReminderAction
          .listen((a) {
        unawaited(_handleWidgetAction(a));
      });
      final initialAction = await widgetSvc.getInitialAction();
      if (initialAction != null && mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) unawaited(_handleWidgetAction(initialAction));
        });
      }
      await ref.read(appPreferencesProvider.notifier).ready;
      if (mounted &&
          ref.read(reminderServiceProvider).isSupported &&
          !ref.read(appPreferencesProvider).hasPromptedNotifications) {
        await ref
            .read(appPreferencesProvider.notifier)
            .markNotificationsPrompted();
        unawaited(
          ref.read(audioCueServiceProvider).requestNotificationPermission(),
        );
      }
    });
  }

  Future<void> _handleWidgetAction(HomeWidgetAction action) async {
    if (!mounted) return;
    final router = ref.read(_routerProvider);
    final todayIso = action.isoDate ?? formatIsoDate(DateTime.now());
    switch (action.action) {
      case 'open_home':
        router.go('/');
      case 'open_trends':
        router.go('/trends');
      case 'open_meals':
        router.go('/meals?date=$todayIso');
      case 'log_meal':
        router.go('/meals?date=$todayIso');
        final navCtx = _rootNavigatorKey.currentContext;
        if (navCtx != null && navCtx.mounted) {
          await showQuickLogSheet(
            navCtx,
            initialMode: QuickLogMode.meal,
            targetDateIso: todayIso,
          );
        }
      case 'log_weight':
        final navCtx = _rootNavigatorKey.currentContext;
        if (navCtx != null && navCtx.mounted) {
          await showBodyweightCheckInDialog(navCtx, ref, isoDate: todayIso);
        }
      case 'resume_session':
        if (action.sessionId != null) {
          router.push('/session/${action.sessionId}');
        } else {
          router.go('/');
        }
      case 'start_session':
        final sid = action.sessionId;
        if (sid == null) {
          router.go('/');
          return;
        }
        final sessions = await ref
            .read(dataRepositoryProvider)
            .watchRecentSessions(limit: 200)
            .first;
        final session = sessions.where((s) => s.id == sid).firstOrNull;
        if (session == null || !mounted) {
          router.go('/');
          return;
        }
        if (session.status == 'planned') {
          final prefs = ref.read(appPreferencesProvider);
          final existingCheckIn = ref.read(readinessProvider)[session.id];
          final navCtx = _rootNavigatorKey.currentContext;
          if (prefs.promptReadinessOnStart &&
              existingCheckIn == null &&
              navCtx != null &&
              navCtx.mounted) {
            final result = await showReadinessCheckInDialog(
              navCtx,
              sessionId: session.id,
              date: session.date,
            );
            if (result != null) {
              await ref
                  .read(readinessProvider.notifier)
                  .saveCheckIn(result.checkIn);
              if (result.applyScaling) {
                await ref
                    .read(loggerControllerProvider(session.id))
                    .applyReadinessScaling(result.plan);
              }
            }
          }
          await ref.read(dataRepositoryProvider).upsertSession(
                session.toCompanion(false).copyWith(
                      status: const Value('in_progress'),
                      startedAt:
                          Value(DateTime.now().toUtc().toIso8601String()),
                    ),
              );
        }
        if (mounted) {
          router.push('/session/${session.id}');
        }
      case 'quick_wod':
        try {
          final defs = await ref.read(engineDefsProvider.future);
          final prefs = ref.read(appPreferencesProvider);
          final activeProfile = defs.equipmentProfiles.firstWhere(
            (p) => p.isActive,
            orElse: () => defs.equipmentProfiles.first,
          );
          final (wodSession, _) = PlannerEngine.generateDailyWod(
            track: 'hiit',
            sessionMinutes: 30,
            benchmarkId: 'daily',
            equipmentProfileId: activeProfile.id,
            skillLevel: 2,
            seed: DateTime.now().millisecondsSinceEpoch ~/ 86400000,
            defs: defs,
            avoidJoints: prefs.effectiveAvoidJoints,
          );
          final sessId = await ref
              .read(sessionCreationServiceProvider)
              .createFromGeneratedSession(
                wodSession,
                isoDate: todayIso,
                source: 'wod',
                status: 'in_progress',
                equipmentProfileId: activeProfile.id,
              );
          if (mounted) {
            router.push('/session/$sessId');
          }
        } catch (_) {
          router.go('/');
        }
      case 'new_empty_workout':
        final activeProfileId = ref.read(activeEquipmentProfileIdProvider);
        final id = await ref
            .read(sessionCreationServiceProvider)
            .createEmptySession(
              isoDate: todayIso,
              title: 'Custom Workout',
              source: 'custom',
              equipmentProfileId: activeProfileId,
            );
        if (mounted) {
          router.push('/session/$id');
        }
      default:
        router.go('/');
    }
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
      unawaited(ref.read(homeWidgetSyncCoordinatorProvider).flushNow());
      unawaited(ref.read(reminderSyncCoordinatorProvider).flushNow());
    } else if (state == AppLifecycleState.resumed) {
      ref.read(appLockControllerProvider.notifier).onAppResumed(now);
      ref.read(restTimerProvider.notifier).syncFromWallClock();
      unawaited(ref.read(syncProvider.notifier).syncIfDue());
      unawaited(ref.read(homeWidgetSyncCoordinatorProvider).flushNow());
      unawaited(ref.read(reminderSyncCoordinatorProvider).flushNow());
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _notifActionSub?.cancel();
    _widgetActionSub?.cancel();
    _reminderActionSub?.cancel();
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
    ref.watch(homeWidgetSyncCoordinatorProvider);
    ref.watch(reminderSyncCoordinatorProvider);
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
      (LogicalKeyboardKey.digit7, '/profile'),
      (LogicalKeyboardKey.digit8, '/settings'),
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
                    label: 'Home',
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
                    label: 'My Profile',
                    shortcut: const SingleActivator(LogicalKeyboardKey.digit7, meta: true),
                    onSelected: () => _goAndClosePalette(router, '/profile'),
                  ),
                  PlatformMenuItem(
                    label: 'Settings',
                    shortcut: const SingleActivator(LogicalKeyboardKey.digit8, meta: true),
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
