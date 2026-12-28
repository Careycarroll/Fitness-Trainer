import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/db/app_database.dart';
import '../data/repositories/data_repository.dart';
import 'app_providers.dart';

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
