import 'dart:convert';
import 'dart:io';

import 'package:fitness_trainer/engine/engine_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('static_programs.json has 26 valid programs with Top 12 Classic presets',
      () {
    final seedRaw = jsonDecode(
      File('assets/data/exercises.seed.json').readAsStringSync(),
    );
    final seedList = seedRaw is Map<String, dynamic> && seedRaw['exercises'] != null
        ? seedRaw['exercises'] as List<dynamic>
        : seedRaw as List<dynamic>;
    final exIds = seedList.map((e) => (e as Map<String, dynamic>)['id'] as String).toSet();

    final programsRaw = jsonDecode(
      File('assets/data/static_programs.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final programsList = programsRaw['programs'] as List<dynamic>;
    final programs = programsList
        .map((e) => StaticProgramDef.fromJson(e as Map<String, dynamic>))
        .toList();

    expect(programs.length, 26);

    final seenIds = <String>{};
    for (final p in programs) {
      expect(seenIds.add(p.id), isTrue, reason: 'Duplicate program id: ${p.id}');
      for (final w in p.weeks) {
        for (final s in w.sessions) {
          for (final b in s.blocks) {
            for (final item in b.items) {
              expect(
                exIds.contains(item.exerciseId),
                isTrue,
                reason: '${p.id} references unknown exerciseId ${item.exerciseId}',
              );
            }
          }
        }
      }
    }

    const top12 = [
      'classic_gzclp',
      'classic_phul',
      'classic_phat',
      'classic_arnold',
      'classic_bw_rr',
      'classic_531_bbb',
      'classic_sl_5x5',
      'classic_starting_strength',
      'classic_nsuns_531_lp',
      'classic_reddit_ppl',
      'classic_lyle_gbr',
      'classic_texas_method',
    ];
    for (final id in top12) {
      expect(seenIds.contains(id), isTrue, reason: 'Missing Top 12 preset: $id');
    }

    final w531 = programs.firstWhere((p) => p.id == 'classic_531_bbb');
    expect(w531.weeks.length, 4);
    expect(w531.weeks[3].isDeload, isTrue);
    expect(w531.trainingMaxFactor, closeTo(0.9, 0.001));
    expect(w531.weeks[0].sessions[0].blocks[0].items[0].setRamps.length, 3);
    expect(w531.weeks[0].sessions[0].blocks[0].items[0].setRamps.last.isAmrap, isTrue);

    final nsuns = programs.firstWhere((p) => p.id == 'classic_nsuns_531_lp');
    expect(nsuns.weeks[0].sessions[0].blocks[0].items[0].setRamps.length, 9);
    expect(
      nsuns.weeks[0].sessions[0].blocks[0].items[0].setRamps.any((r) => r.isAmrap),
      isTrue,
    );

    final gzclp = programs.firstWhere((p) => p.id == 'classic_gzclp');
    final hasAmrap = gzclp.weeks.any((w) => w.sessions.any(
          (s) => s.blocks.any((b) => b.items.any((i) => i.isAmrap)),
        ));
    expect(hasAmrap, isTrue);
  });
}
