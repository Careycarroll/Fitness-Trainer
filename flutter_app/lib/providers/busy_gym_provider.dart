import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'feature_providers.dart';

class BusyGymLockoutNotifier extends StateNotifier<Set<String>> {
  BusyGymLockoutNotifier() : super(const {});

  void toggle(String equipmentId) {
    final next = Set<String>.from(state);
    if (!next.remove(equipmentId)) {
      next.add(equipmentId);
    }
    state = next;
  }

  void lockAll(Iterable<String> equipmentIds) {
    state = {...state, ...equipmentIds};
  }

  void unlockAll(Iterable<String> equipmentIds) {
    final next = Set<String>.from(state)..removeAll(equipmentIds);
    state = next;
  }

  void clear() => state = const {};
}

final busyGymLockoutProvider =
    StateNotifierProvider.family<BusyGymLockoutNotifier, Set<String>, String>(
  (ref, sessionId) => BusyGymLockoutNotifier(),
);

/// Active gym profile equipment minus current session lockouts (always keeps 'bodyweight').
final effectiveSessionEquipmentProvider =
    Provider.family<Set<String>, String>((ref, sessionId) {
  final base = ref.watch(activeEquipmentSetProvider);
  final locked = ref.watch(busyGymLockoutProvider(sessionId));
  return {...base.difference(locked), 'bodyweight'};
});
