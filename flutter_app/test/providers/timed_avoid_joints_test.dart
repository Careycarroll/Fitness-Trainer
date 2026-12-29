import 'dart:convert';

import 'package:drift/native.dart';
import 'package:fitness_trainer/data/db/app_database.dart';
import 'package:fitness_trainer/data/repositories/drift_data_repository.dart';
import 'package:fitness_trainer/providers/settings_provider.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('flagJointTwinge with days includes joint through expiry day and excludes day after', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = DriftDataRepository(db);
    final notifier = AppPreferencesNotifier(repo);
    final base = DateTime(2026, 12, 29);

    await notifier.flagJointTwinge('shoulder', days: 7, now: base);

    expect(notifier.state.effectiveAvoidJointsAt(base), contains('shoulder'));
    expect(
      notifier.state.effectiveAvoidJointsAt(base.add(const Duration(days: 7))),
      contains('shoulder'),
    );
    expect(
      notifier.state.effectiveAvoidJointsAt(base.add(const Duration(days: 8))),
      isNot(contains('shoulder')),
    );
  });

  test('flagJointTwinge with null days persists permanent avoidJoints entry', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = DriftDataRepository(db);
    final notifier = AppPreferencesNotifier(repo);

    await notifier.flagJointTwinge('knee', days: 3);
    expect(notifier.state.timedAvoidJoints.containsKey('knee'), isTrue);

    await notifier.flagJointTwinge('knee', days: null);
    expect(notifier.state.avoidJoints, contains('knee'));
    expect(notifier.state.timedAvoidJoints.containsKey('knee'), isFalse);
    expect(
      notifier.state.effectiveAvoidJointsAt(DateTime.now().add(const Duration(days: 365))),
      contains('knee'),
    );
  });

  test('clearJointTwinge removes timed entry immediately', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = DriftDataRepository(db);
    final notifier = AppPreferencesNotifier(repo);

    await notifier.flagJointTwinge('shoulder', days: 7);
    expect(notifier.state.effectiveAvoidJoints, contains('shoulder'));

    await notifier.clearJointTwinge('shoulder');
    expect(notifier.state.effectiveAvoidJoints, isNot(contains('shoulder')));
    expect(notifier.state.timedAvoidJoints.containsKey('shoulder'), isFalse);
  });

  test('toPrefsJson round-trip preserves active timed flags and prunes expired ones on load', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = DriftDataRepository(db);

    final today = DateTime.now();
    final future = today.add(const Duration(days: 5));
    final past = today.subtract(const Duration(days: 2));
    String iso(DateTime d) =>
        '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

    final initial = AppPreferencesState(
      timedAvoidJoints: {
        'elbow': iso(future),
        'wrist': iso(past),
      },
    );
    await repo.setSetting('app_preferences', jsonEncode(initial.toPrefsJson()));

    final reloaded = AppPreferencesNotifier(repo);
    await Future<void>.delayed(const Duration(milliseconds: 50));

    expect(reloaded.state.timedAvoidJoints.containsKey('elbow'), isTrue);
    expect(reloaded.state.timedAvoidJoints.containsKey('wrist'), isFalse);
    expect(reloaded.state.effectiveAvoidJoints, contains('elbow'));
    expect(reloaded.state.effectiveAvoidJoints, isNot(contains('wrist')));
  });
}
