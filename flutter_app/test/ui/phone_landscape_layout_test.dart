import 'package:drift/native.dart';
import 'package:fitness_trainer/data/assets/exercise_def.dart';
import 'package:fitness_trainer/data/db/app_database.dart';
import 'package:fitness_trainer/providers/app_providers.dart';
import 'package:fitness_trainer/providers/security_providers.dart';
import 'package:fitness_trainer/services/secure_secret_store.dart';
import 'package:fitness_trainer/ui/screens/log_home_screen.dart';
import 'package:fitness_trainer/ui/screens/meals_screen.dart';
import 'package:fitness_trainer/ui/screens/settings_screen.dart';
import 'package:fitness_trainer/ui/shell/app_shell.dart';
import 'package:fitness_trainer/ui/theme/layout_breakpoints.dart';
import 'package:fitness_trainer/ui/widgets/logger/distance_mode_view.dart';
import 'package:fitness_trainer/ui/widgets/logger/focus_mode_view.dart';
import 'package:fitness_trainer/ui/widgets/logger/timer_mode_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

const _benchDef = ExerciseDef(
  id: 'barbell-bench-press',
  name: 'Barbell Bench Press',
  pattern: 'push_h',
  primaryMuscles: ['chest'],
  equipment: ['barbell', 'bench'],
  selectable: true,
);

const _strengthBlock = WorkoutBlock(
  id: 'blk_1',
  sessionId: 'sess_1',
  orderIndex: 0,
  blockType: 'straight',
);

const _wodBlock = WorkoutBlock(
  id: 'blk_wod',
  sessionId: 'sess_1',
  orderIndex: 0,
  blockType: 'amrap',
  title: 'Cindy',
  timeCapSec: 1200,
);

const _sets = <LoggedSet>[
  LoggedSet(
    id: 'set_1',
    sessionId: 'sess_1',
    blockId: 'blk_1',
    exerciseId: 'barbell-bench-press',
    orderIndex: 0,
    setType: 'working',
    weightKg: 83.91,
    reps: 8,
    restSec: 90,
    isComplete: 0,
    isPr: 0,
    updatedAt: '',
  ),
  LoggedSet(
    id: 'set_2',
    sessionId: 'sess_1',
    blockId: 'blk_1',
    exerciseId: 'barbell-bench-press',
    orderIndex: 1,
    setType: 'working',
    weightKg: 83.91,
    reps: 8,
    restSec: 90,
    isComplete: 0,
    isPr: 0,
    updatedAt: '',
  ),
];

const _wodSets = <LoggedSet>[
  LoggedSet(
    id: 'ws_1',
    sessionId: 'sess_1',
    blockId: 'blk_wod',
    exerciseId: 'barbell-bench-press',
    orderIndex: 0,
    setType: 'working',
    reps: 10,
    restSec: 0,
    isComplete: 0,
    isPr: 0,
    updatedAt: '',
  ),
];

Widget _wrapWithCutout(
  AppDatabase db,
  Widget child, {
  EdgeInsets padding = EdgeInsets.zero,
}) {
  return ProviderScope(
    overrides: [
      appDatabaseProvider.overrideWithValue(db),
      secureSecretStoreProvider.overrideWithValue(InMemorySecretStore()),
    ],
    child: MaterialApp(
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(padding: padding),
          child: Scaffold(body: child),
        ),
      ),
    ),
  );
}

void main() {
  test('LayoutBreakpoints classifies phone landscape, tablet, and portrait accurately', () {
    expect(
      LayoutBreakpoints.fromSize(const Size(832, 384)),
      AppLayoutClass.shortLandscape,
    );
    expect(
      LayoutBreakpoints.fromSize(const Size(915, 412)),
      AppLayoutClass.shortLandscape,
    );
    expect(
      LayoutBreakpoints.fromSize(const Size(640, 360)),
      AppLayoutClass.shortLandscape,
    );
    expect(
      LayoutBreakpoints.fromSize(const Size(900, 480)),
      AppLayoutClass.shortLandscape,
    );
    expect(
      LayoutBreakpoints.fromSize(const Size(1280, 800)),
      AppLayoutClass.wideTabletOrDesktop,
    );
    expect(
      LayoutBreakpoints.fromSize(const Size(390, 844)),
      AppLayoutClass.portrait,
    );
    // Narrow short window (e.g. split-screen or resized desktop) stays portrait
    // so 2-pane landscape views never crush their detail pane.
    expect(
      LayoutBreakpoints.fromSize(const Size(400, 350)),
      AppLayoutClass.portrait,
    );
  });

  group('S25 Ultra phone landscape (832x384 + left camera cutout)', () {
    const size = Size(832, 384);
    const cutout = EdgeInsets.only(left: 30);

    testWidgets('AppShell renders scrollable NavigationRail without NavigationBar', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      await tester.pumpWidget(
        _wrapWithCutout(
          db,
          const AppShell(location: '/', child: Center(child: Text('Body'))),
          padding: cutout,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(NavigationRail), findsOneWidget);
      expect(find.byType(NavigationBar), findsNothing);
      final rail = tester.widget<NavigationRail>(find.byType(NavigationRail));
      expect(rail.scrollable, isTrue);
      expect(rail.labelType, NavigationRailLabelType.none);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });

    testWidgets('FocusModeView renders 2-column layout with interactive controls', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      var focusIdx = 0;
      var completed = 0;
      await tester.pumpWidget(
        _wrapWithCutout(
          db,
          FocusModeView(
            blocks: const [_strengthBlock],
            sets: _sets,
            exercises: const {'barbell-bench-press': _benchDef},
            focusedIndex: focusIdx,
            unit: 'lb',
            onChangeFocus: (i) => focusIdx = i,
            onStepWeight: (_, __) {},
            onSetWeight: (_, __) {},
            onStepReps: (_, __) {},
            onSetReps: (_, __) {},
            onSetDuration: (_, __) {},
            onSetRir: (_, __) {},
            onToggleComplete: (_) => completed++,
            onOpenSetSettings: (_, __) {},
            onOpenPlateCalculator: (_) {},
          ),
          padding: cutout,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Barbell Bench Press'), findsOneWidget);
      await tester.tap(find.text('Next >'));
      await tester.pumpAndSettle();
      expect(focusIdx, 1);

      await tester.tap(find.text('Complete Set'));
      await tester.pumpAndSettle();
      expect(completed, 1);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });

    testWidgets('TimerModeView renders 2-column WOD & strength layouts', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      await tester.pumpWidget(
        _wrapWithCutout(
          db,
          TimerModeView(
            blocks: const [_wodBlock],
            sets: _wodSets,
            exercises: const {'barbell-bench-press': _benchDef},
            focusedIndex: 0,
            unit: 'lb',
            defaultRestSec: 90,
            prepSec: 5,
            onChangeFocus: (_) {},
            onToggleComplete: (_) {},
            onSaveWodScore: (_, __, ___, ____) {},
          ),
          padding: cutout,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('NOW'), findsOneWidget);
      expect(find.text('Round (0)'), findsOneWidget);
      await tester.tap(find.text('Round (0)'));
      await tester.pumpAndSettle();
      expect(find.text('Round (1)'), findsOneWidget);

      await tester.pumpWidget(
        _wrapWithCutout(
          db,
          TimerModeView(
            blocks: const [_strengthBlock],
            sets: _sets,
            exercises: const {'barbell-bench-press': _benchDef},
            focusedIndex: 0,
            unit: 'lb',
            defaultRestSec: 90,
            prepSec: 5,
            onChangeFocus: (_) {},
            onToggleComplete: (_) {},
            onSaveWodScore: (_, __, ___, ____) {},
          ),
          padding: cutout,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Rest 90s'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });

    testWidgets('DistanceModeView renders 2-column 10ft display cleanly', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      var exited = false;
      await tester.pumpWidget(
        _wrapWithCutout(
          db,
          DistanceModeView(
            sessionId: 'sess_1',
            blocks: const [_strengthBlock],
            sets: _sets,
            exercises: const {'barbell-bench-press': _benchDef},
            focusedIndex: 0,
            unit: 'lb',
            defaultRestSec: 90,
            prepSec: 5,
            onChangeFocus: (_) {},
            onToggleComplete: (_) {},
            onExit: () => exited = true,
          ),
          padding: cutout,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Exit'));
      await tester.pumpAndSettle();
      expect(exited, isTrue);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });

    testWidgets('LogHomeScreen, MealsScreen, and SettingsScreen render 2-column cleanly', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      await tester.pumpWidget(_wrapWithCutout(db, const LogHomeScreen(), padding: cutout));
      await tester.pumpAndSettle();
      expect(find.text('Workout Log'), findsOneWidget);

      await tester.pumpWidget(_wrapWithCutout(db, const MealsScreen(), padding: cutout));
      await tester.pumpAndSettle();
      expect(find.text('Meal Tracker'), findsOneWidget);

      await tester.pumpWidget(_wrapWithCutout(db, const SettingsScreen(), padding: cutout));
      await tester.pumpAndSettle();
      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('Notifications, Timers & Haptics'), findsNWidgets(2));

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });
  });

  group('Compact 16:9 phone landscape (640x360)', () {
    const size = Size(640, 360);

    testWidgets('AppShell, FocusModeView, and TimerModeView render without overflow', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      await tester.pumpWidget(
        _wrapWithCutout(db, const AppShell(location: '/', child: SizedBox.shrink())),
      );
      await tester.pumpAndSettle();
      expect(find.byType(NavigationRail), findsOneWidget);

      await tester.pumpWidget(
        _wrapWithCutout(
          db,
          FocusModeView(
            blocks: const [_strengthBlock],
            sets: _sets,
            exercises: const {'barbell-bench-press': _benchDef},
            focusedIndex: 0,
            unit: 'lb',
            onChangeFocus: (_) {},
            onStepWeight: (_, __) {},
            onSetWeight: (_, __) {},
            onStepReps: (_, __) {},
            onSetReps: (_, __) {},
            onSetDuration: (_, __) {},
            onSetRir: (_, __) {},
            onToggleComplete: (_) {},
            onOpenSetSettings: (_, __) {},
            onOpenPlateCalculator: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.pumpWidget(
        _wrapWithCutout(
          db,
          TimerModeView(
            blocks: const [_wodBlock],
            sets: _wodSets,
            exercises: const {'barbell-bench-press': _benchDef},
            focusedIndex: 0,
            unit: 'lb',
            defaultRestSec: 90,
            prepSec: 5,
            onChangeFocus: (_) {},
            onToggleComplete: (_) {},
            onSaveWodScore: (_, __, ___, ____) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpAndSettle();
    });
  });
}
