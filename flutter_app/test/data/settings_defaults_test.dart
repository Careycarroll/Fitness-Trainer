import 'dart:convert';

import 'package:drift/native.dart';
import 'package:fitness_trainer/data/db/app_database.dart';
import 'package:fitness_trainer/data/repositories/data_repository.dart';
import 'package:fitness_trainer/data/repositories/drift_data_repository.dart';
import 'package:fitness_trainer/providers/settings_provider.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('known_1rms persists and syncFromHistory keeps highest Epley e1RM', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = DriftDataRepository(db);

    final notifier = KnownMaxesNotifier(repo);
    await notifier.setKnownMax('back-squat', 140.0);
    expect(notifier.state['back-squat'], 140.0);

    final synced = await notifier.syncFromHistory([
      CompletedSetWithDate(
        sessionDate: '2026-12-28',
        sessionTitle: 'Legs',
        set: const LoggedSet(
          id: 's1',
          sessionId: 'sess1',
          blockId: 'b1',
          exerciseId: 'back-squat',
          orderIndex: 0,
          setType: 'working',
          weightKg: 130.0,
          reps: 5, // ~151.67 kg e1RM
          isComplete: 1,
          isPr: 0,
          updatedAt: '',
        ),
      ),
    ]);
    expect(synced, 1);
    expect(notifier.state['back-squat']!, closeTo(151.67, 0.1));
  });

  test('planner_defaults tolerates partial Kotlin JSON', () {
    final pd = PlannerDefaultsState.fromJson(jsonDecode('{"skillLevel": 3}') as Map<String, dynamic>);
    expect(pd.skillLevel, 3);
    expect(pd.styleId, 'hypertrophy');
    expect(pd.daysPerWeek, 4);
    expect(pd.blockWeeks, 4);
    expect(pd.availableDays, [1, 2, 3, 4, 5, 6, 7]);
  });

  test('volume_landmarks saves and resets cleanly', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = DriftDataRepository(db);

    final notifier = VolumeLandmarksNotifier(repo);
    await notifier.saveLandmark('chest', const MuscleLandmark(mv: 6, mev: 10, mav: 16, mrv: 22));
    expect(notifier.state['chest']?.mrv, 22);

    await notifier.resetLandmark('chest');
    expect(notifier.state.containsKey('chest'), isFalse);
  });

  test('showWallboardRirStrip and rirAdaptiveRestEnabled default true and round-trip', () async {
    const defaults = AppPreferencesState();
    expect(defaults.showWallboardRirStrip, isTrue);
    expect(defaults.rirAdaptiveRestEnabled, isTrue);

    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = DriftDataRepository(db);

    final notifier = AppPreferencesNotifier(repo);
    await notifier.setShowWallboardRirStrip(false);
    await notifier.setRirAdaptiveRestEnabled(false);

    final reloaded = AppPreferencesNotifier(repo);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(reloaded.state.showWallboardRirStrip, isFalse);
    expect(reloaded.state.rirAdaptiveRestEnabled, isFalse);
  });
}
