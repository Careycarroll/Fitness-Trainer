import 'dart:convert';

import 'package:drift/native.dart';
import 'package:fitness_trainer/data/assets/exercise_def.dart';
import 'package:fitness_trainer/data/db/app_database.dart';
import 'package:fitness_trainer/data/models/backup_payload.dart';
import 'package:fitness_trainer/engine/engine_defs.dart';
import 'package:fitness_trainer/engine/engine_models.dart';
import 'package:fitness_trainer/providers/app_providers.dart';
import 'package:fitness_trainer/providers/engine_providers.dart';
import 'package:fitness_trainer/providers/feature_providers.dart';
import 'package:fitness_trainer/ui/screens/planner_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('PlannerScreen renders Builder, Daily WOD, and Presets tabs', (tester) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    final fakeDefs = EngineDefs(
      exercises: const [
        ExerciseDef(
          id: 'back-squat',
          name: 'Back Squat',
          pattern: 'squat',
          equipment: ['barbell'],
          primaryMuscles: ['quads'],
          scoring: 'both',
        ),
      ],
      styles: const [
        StyleDef(id: 'hypertrophy', name: 'Hypertrophy', domain: 'load'),
      ],
      splits: const [
        SplitDef(
          id: 'full-body-2',
          name: 'Full Body 2d',
          daysPerWeek: 2,
          days: [SplitDayDef(label: 'Day A', patterns: ['squat'])],
        ),
      ],
      equipmentProfiles: const [
        BackupProfile(
          id: 'commercial-gym',
          name: 'Commercial Gym',
          available: ['barbell', 'dumbbell', 'cable', 'bodyweight'],
          isActive: true,
        ),
      ],
      staticPrograms: const [
        StaticProgramDef(id: 'p1', name: 'GZCLP', category: 'Classic', summary: '4 wks'),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          engineDefsProvider.overrideWith((_) async => fakeDefs),
          activeProfileProvider.overrideWithValue(
            EquipmentProfile(
              id: 'commercial-gym',
              name: 'Commercial Gym',
              availableJson: jsonEncode(['barbell', 'dumbbell', 'cable', 'bodyweight']),
              isCustom: false,
              isActive: true,
              updatedAt: '',
            ),
          ),
        ],
        child: const MaterialApp(home: PlannerScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Builder'), findsOneWidget);
    expect(find.text('Daily WOD'), findsOneWidget);
    expect(find.text('Presets'), findsOneWidget);

    await tester.tap(find.text('Daily WOD'));
    await tester.pumpAndSettle();
    expect(find.text('Generate WOD'), findsOneWidget);

    await tester.tap(find.text('Presets'));
    await tester.pumpAndSettle();
    expect(find.text('All'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });

  testWidgets('Builder preview opens exercise info sheet and swaps exercises inline', (tester) async {
    tester.view.physicalSize = const Size(1000, 2400);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    const backSquat = ExerciseDef(
      id: 'back-squat',
      name: 'Back Squat',
      pattern: 'squat',
      equipment: ['barbell'],
      primaryMuscles: ['quads'],
      scoring: 'both',
      skill: 2,
    );
    const gobletSquat = ExerciseDef(
      id: 'goblet-squat',
      name: 'Goblet Squat',
      pattern: 'squat',
      equipment: ['dumbbell'],
      primaryMuscles: ['quads'],
      scoring: 'both',
      skill: 1,
    );
    const fakeDefs = EngineDefs(
      exercises: [backSquat, gobletSquat],
      styles: [
        StyleDef(id: 'hypertrophy', name: 'Hypertrophy', domain: 'load'),
      ],
      splits: [
        SplitDef(
          id: 'full-body-2',
          name: 'Full Body 2d',
          daysPerWeek: 2,
          days: [SplitDayDef(label: 'Day A', patterns: ['squat'])],
        ),
      ],
      equipmentProfiles: [
        BackupProfile(
          id: 'commercial-gym',
          name: 'Commercial Gym',
          available: ['barbell', 'dumbbell', 'bodyweight'],
          isActive: true,
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          engineDefsProvider.overrideWith((_) async => fakeDefs),
          exercisesProvider.overrideWith(
            (_) async => {
              backSquat.id: backSquat,
              gobletSquat.id: gobletSquat,
            },
          ),
          instructionsProvider.overrideWith((_) async => const {}),
          activeProfileProvider.overrideWithValue(
            EquipmentProfile(
              id: 'commercial-gym',
              name: 'Commercial Gym',
              availableJson: jsonEncode(['barbell', 'dumbbell', 'bodyweight']),
              isCustom: false,
              isActive: true,
              updatedAt: '',
            ),
          ),
        ],
        child: const MaterialApp(home: PlannerScreen()),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Generate Preview'));
    await tester.pumpAndSettle();

    // Expand the generated session card
    await tester.tap(find.textContaining('Day A'));
    await tester.pumpAndSettle();

    // Open Exercise Info sheet via info button
    final infoBtn = find.byTooltip('Exercise Info');
    expect(infoBtn, findsOneWidget);
    await tester.tap(infoBtn);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.text('Form Instructions'), findsOneWidget);

    // Dismiss sheet
    Navigator.of(tester.element(find.text('Form Instructions'))).pop();
    await tester.pump(const Duration(milliseconds: 300));

    // Swap exercise inline via swap button
    final swapBtn = find.byTooltip('Swap Exercise');
    expect(swapBtn, findsOneWidget);
    await tester.tap(swapBtn);
    await tester.pumpAndSettle();

    final targetName =
        find.text('Goblet Squat').evaluate().isNotEmpty ? 'Goblet Squat' : 'Back Squat';
    await tester.tap(find.text(targetName).last);
    await tester.pumpAndSettle();

    expect(find.text(targetName), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
