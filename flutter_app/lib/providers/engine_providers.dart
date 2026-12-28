import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../data/models/backup_payload.dart';
import '../engine/engine_defs.dart';
import 'app_providers.dart';

final engineDefsProvider = FutureProvider<EngineDefs>((ref) async {
  final loader = ref.watch(staticDataLoaderProvider);
  final base = await EngineDefs.loadFromAssets(loader);
  final dbProfiles = await ref.watch(equipmentProfilesProvider.future);
  if (dbProfiles.isEmpty) return base;

  final mapped = dbProfiles
      .map((p) => BackupProfile(
            id: p.id,
            name: p.name,
            available: (jsonDecode(p.availableJson) as List<dynamic>)
                .map((e) => e.toString())
                .toList(),
            isCustom: p.isCustom,
            isActive: p.isActive,
            updatedAt: p.updatedAt,
          ))
      .toList();
  return base.copyWith(equipmentProfiles: mapped);
});
