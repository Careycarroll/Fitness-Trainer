import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:fitness_trainer/data/assets/exercise_def.dart';
import 'package:fitness_trainer/data/db/app_database.dart';
import 'package:fitness_trainer/providers/app_providers.dart';
import 'package:fitness_trainer/providers/security_providers.dart';
import 'package:fitness_trainer/services/secure_secret_store.dart';
import 'package:fitness_trainer/ui/screens/settings_screen.dart';
import 'package:fitness_trainer/ui/widgets/settings/settings_category.dart';
import 'package:fitness_trainer/ui/widgets/settings/settings_search_index.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, ExerciseDef> _buildLargeCatalog() {
  final map = <String, ExerciseDef>{};
  for (var i = 1; i <= 55; i++) {
    final padded = i.toString().padLeft(2, '0');
    map['ex-$padded'] = ExerciseDef(
      id: 'ex-$padded',
      name: 'Alpha Cable Movement $padded',
      pattern: 'push_h',
      primaryMuscles: const ['chest'],
      selectable: true,
    );
  }
  // Alphabetically well past the first 50 entries.
  map['romanian-deadlift'] = const ExerciseDef(
    id: 'romanian-deadlift',
    name: 'Romanian Deadlift',
    pattern: 'hinge',
    primaryMuscles: ['hamstrings', 'glutes'],
    selectable: true,
  );
  return map;
}

Widget _wrapSettings(
  AppDatabase db, {
  SettingsCategory? initialCategory,
  Map<String, ExerciseDef>? catalog,
  List<Override> extraOverrides = const [],
}) {
  return ProviderScope(
    overrides: [
      appDatabaseProvider.overrideWithValue(db),
      secureSecretStoreProvider.overrideWithValue(InMemorySecretStore()),
      if (catalog != null)
        mergedExerciseCatalogProvider.overrideWithValue(catalog),
      ...extraOverrides,
    ],
    child: MaterialApp(
      home: SettingsScreen(initialCategory: initialCategory),
    ),
  );
}

Widget _wrapProfile(
  AppDatabase db, {
  SettingsCategory? initialCategory,
  Map<String, ExerciseDef>? catalog,
  List<Override> extraOverrides = const [],
}) {
  return ProviderScope(
    overrides: [
      appDatabaseProvider.overrideWithValue(db),
      secureSecretStoreProvider.overrideWithValue(InMemorySecretStore()),
      if (catalog != null)
        mergedExerciseCatalogProvider.overrideWithValue(catalog),
      ...extraOverrides,
    ],
    child: MaterialApp(
      home: ProfileScreen(initialCategory: initialCategory),
    ),
  );
}

void main() {
  test('searchSettings matches synonyms and ranks exact keywords cleanly', () {
    final ollama = searchSettings('ollama');
    expect(ollama, isNotEmpty);
    expect(ollama.first.category, SettingsCategory.aiCoach);

    final twinge = searchSettings('twinge');
    expect(twinge.any((e) => e.id == 'joint_safety_planner'), isTrue);

    final trash = searchSettings('trash');
    expect(trash.any((e) => e.id == 'recovery_trash'), isTrue);

    final checklist = searchSettings('checklist');
    expect(checklist.any((e) => e.id == 'setup_checklist'), isTrue);
  });

  testWidgets('Wide ProfileScreen switches all 3 My Profile categories without errors', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(_wrapProfile(db));
    await tester.pumpAndSettle();

    expect(find.text('My Profile'), findsWidgets);
    for (final cat in SettingsCategory.profileCategories) {
      expect(find.text(cat.title), findsWidgets);
    }

    await tester.tap(find.text('Training & Logger').first);
    await tester.pumpAndSettle();
    expect(find.text('Units & Bar Math'), findsOneWidget);
    expect(find.text('Logger HUD & Ergonomics'), findsOneWidget);
    expect(find.text('Joint Safety & Planner Defaults'), findsOneWidget);

    await tester.tap(find.text('Coaching, 1RMs & Landmarks').first);
    await tester.pumpAndSettle();
    expect(find.text('Smart Coaching & Alerts'), findsOneWidget);
    expect(find.text('Known 1RM Maxes'), findsOneWidget);
    expect(find.text('Volume Landmarks (Weekly Sets)'), findsOneWidget);

    await tester.tap(find.text('Gyms & Equipment').first);
    await tester.pumpAndSettle();
    expect(find.text('Gym Profiles'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('Wide SettingsScreen switches all 4 app settings categories and shows Setup Guide', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(_wrapSettings(db));
    await tester.pumpAndSettle();

    expect(find.text('Setup Guide'), findsOneWidget);
    for (final cat in SettingsCategory.appSettingsCategories) {
      expect(find.text(cat.title), findsWidgets);
    }

    expect(find.text('Workout Reminder'), findsOneWidget);
    expect(find.text('Meal Logging Reminders'), findsOneWidget);
    expect(find.text('Global Timer & Audio Cues'), findsOneWidget);
    expect(find.text('Haptics & Alerts'), findsOneWidget);

    await tester.tap(find.text('AI Coach (BYOK)').first);
    await tester.pumpAndSettle();
    expect(find.text('BYOK AI Coach (Optional)'), findsOneWidget);

    await tester.tap(find.text('Appearance & Accessibility').first);
    await tester.pumpAndSettle();
    expect(find.text('Theme & Colors'), findsOneWidget);
    expect(find.text('Readability & Accessibility'), findsOneWidget);

    await tester.tap(find.text('Data, Sync & Security').first);
    await tester.pumpAndSettle();
    expect(find.text('Privacy & Security'), findsOneWidget);
    expect(find.text('Cross-Device Folder Sync'), findsOneWidget);
    expect(find.text('Recovery & Reference'), findsOneWidget);
    expect(find.text('Setup Guide & Checklist'), findsOneWidget);
    expect(find.text('Training Guide & Glossary'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('Compact phone Profile hub pushes category detail page with back navigation', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(_wrapProfile(db));
    await tester.pumpAndSettle();

    expect(find.text('My Profile'), findsWidgets);
    await tester.tap(find.text('Training & Logger'));
    await tester.pumpAndSettle();

    expect(find.text('Units & Bar Math'), findsOneWidget);
    expect(find.text('Logger HUD & Ergonomics'), findsOneWidget);
    expect(find.text('Joint Safety & Planner Defaults'), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('My Profile'), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('Instant search navigates across Settings and My Profile hubs', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(_wrapSettings(db));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField).first, 'ollama');
    await tester.pumpAndSettle();
    expect(find.text('Local Ollama / BYOK API Key'), findsOneWidget);

    await tester.tap(find.text('Local Ollama / BYOK API Key'));
    await tester.pumpAndSettle();
    expect(find.text('BYOK AI Coach (Optional)'), findsOneWidget);

    await tester.enterText(find.byType(TextField).first, 'trash');
    await tester.pumpAndSettle();
    expect(find.text('Recently Deleted (30-Day Trash)'), findsOneWidget);
    await tester.tap(find.text('Recently Deleted (30-Day Trash)'));
    await tester.pumpAndSettle();
    expect(find.text('Recovery & Reference'), findsOneWidget);

    // Cross-hub search from Settings into a My Profile section.
    await tester.enterText(find.byType(TextField).first, 'twinge');
    await tester.pumpAndSettle();
    expect(find.text('Joint Safety & Timed Twinge Flags'), findsOneWidget);
    await tester.tap(find.text('Joint Safety & Timed Twinge Flags'));
    await tester.pumpAndSettle();
    expect(find.text('Joint Safety & Planner Defaults'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('Searchable 1RM picker finds exercise past index 50 and saves it', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    final catalog = _buildLargeCatalog();
    await tester.pumpWidget(
      _wrapProfile(
        db,
        initialCategory: SettingsCategory.coaching,
        catalog: catalog,
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('+ Add'));
    await tester.pumpAndSettle();

    final searchField = find.widgetWithText(TextField, 'Search Exercise (56 total)');
    expect(searchField, findsOneWidget);
    await tester.enterText(searchField, 'Romanian Deadlift');
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ListTile, 'Romanian Deadlift'));
    await tester.pumpAndSettle();

    await tester.enterText(find.widgetWithText(TextField, 'Weight (lb)'), '315');
    await tester.pumpAndSettle();

    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.widgetWithText(FilledButton, 'Save'),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Romanian Deadlift'), findsOneWidget);
    expect(find.text('315 lb'), findsOneWidget);

    final savedRow = await tester.runAsync(
      () => (db.select(db.userSettings)
            ..where((t) => t.key.equals('known_1rms')))
          .getSingleOrNull(),
    );
    expect(savedRow?.valueJson, contains('romanian-deadlift'));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('initialCategory deep link opens AI Coach directly', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(
      _wrapSettings(db, initialCategory: SettingsCategory.aiCoach),
    );
    await tester.pumpAndSettle();

    expect(find.text('BYOK AI Coach (Optional)'), findsOneWidget);
    expect(find.textContaining('Local-First Privacy:'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('Narrow short window falls back to compact hub without ExpansionTile overflow', (tester) async {
    tester.view.physicalSize = const Size(400, 350);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await tester.runAsync(
      () => db.into(db.equipmentProfiles).insert(
            EquipmentProfilesCompanion.insert(
              id: 'commercial-gym',
              name: 'Commercial Gym',
              availableJson: const Value('["barbell","dumbbell"]'),
              isActive: const Value(true),
            ),
          ),
    );

    await tester.pumpWidget(_wrapProfile(db));
    await tester.pumpAndSettle();

    expect(find.text('My Profile'), findsWidgets);
    await tester.tap(find.text('Gyms & Equipment'));
    await tester.pumpAndSettle();

    await tester.scrollUntilVisible(
      find.text('Free Weights & Bars'),
      200,
      scrollable: find.byType(Scrollable).last,
    );
    expect(find.text('Free Weights & Bars'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
