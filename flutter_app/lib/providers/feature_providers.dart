import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db/app_database.dart';
import '../data/repositories/data_repository.dart';
import 'app_providers.dart';
import 'session_providers.dart';
import 'settings_provider.dart';

class ProfileSummary {
  final int completedWorkoutsCount;
  final double? latestBodyweightKg;
  final int known1RmCount;
  final String activeGymName;
  final int activeEquipmentCount;

  const ProfileSummary({
    required this.completedWorkoutsCount,
    this.latestBodyweightKg,
    required this.known1RmCount,
    required this.activeGymName,
    required this.activeEquipmentCount,
  });
}

final profileSummaryProvider = Provider<ProfileSummary>((ref) {
  final sessions = ref.watch(recentSessionsProvider).valueOrNull ?? const <WorkoutSession>[];
  final completedCount = sessions.where((s) => s.status == 'completed').length;
  final metrics = ref.watch(bodyMetricsProvider).valueOrNull ?? const <BodyMetric>[];
  final latestBw = metrics.isNotEmpty ? metrics.last.weightKg : null;
  final maxes = ref.watch(knownMaxesProvider);
  final active = ref.watch(activeProfileProvider);
  final equip = ref.watch(activeEquipmentSetProvider);
  return ProfileSummary(
    completedWorkoutsCount: completedCount,
    latestBodyweightKg: latestBw,
    known1RmCount: maxes.length,
    activeGymName: active?.name ?? 'Default',
    activeEquipmentCount: equip.length,
  );
});

final completedSetsWithDateProvider =
    StreamProvider<List<CompletedSetWithDate>>((ref) {
  return ref.watch(dataRepositoryProvider).watchCompletedSetsWithDate();
});

final templatesProvider = StreamProvider<List<WorkoutTemplate>>((ref) {
  return ref.watch(dataRepositoryProvider).watchTemplates();
});

final bodyMetricsProvider = StreamProvider<List<BodyMetric>>((ref) {
  return ref.watch(dataRepositoryProvider).watchBodyMetrics();
});

final mealsByDateProvider =
    StreamProvider.family<List<MealLog>, String>((ref, isoDate) {
  return ref.watch(dataRepositoryProvider).watchMealsByDate(isoDate);
});

final activeProfileProvider = Provider<EquipmentProfile?>((ref) {
  final profiles = ref.watch(equipmentProfilesProvider).valueOrNull;
  if (profiles == null || profiles.isEmpty) return null;
  return profiles.firstWhere((p) => p.isActive, orElse: () => profiles.first);
});

final activeEquipmentSetProvider = Provider<Set<String>>((ref) {
  final active = ref.watch(activeProfileProvider);
  if (active == null) return const {};
  try {
    return (jsonDecode(active.availableJson) as List<dynamic>)
        .map((e) => e.toString())
        .toSet();
  } catch (_) {
    return const {};
  }
});
