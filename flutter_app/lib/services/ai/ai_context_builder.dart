import 'ai_models.dart';

class AiSessionBrief {
  final String date;
  final String title;
  final int completedSets;
  final List<String> topSets;

  const AiSessionBrief({
    required this.date,
    required this.title,
    required this.completedSets,
    this.topSets = const [],
  });
}

class AiMuscleVolumeBrief {
  final String muscle;
  final double sets7d;
  final int mrv;

  const AiMuscleVolumeBrief({
    required this.muscle,
    required this.sets7d,
    required this.mrv,
  });
}

class AiNutritionBrief {
  final int daysLogged;
  final int avgCalories;
  final int avgProteinG;
  final int? targetCalories;
  final int? targetProteinG;
  final int? estimatedTdeeKcal;

  const AiNutritionBrief({
    required this.daysLogged,
    required this.avgCalories,
    required this.avgProteinG,
    this.targetCalories,
    this.targetProteinG,
    this.estimatedTdeeKcal,
  });
}

/// Pure-Dart builder for compact, privacy-gated AI coaching context (`#278`).
abstract final class AiContextBuilder {
  static String buildSystemContext({
    required ByokAiConfig config,
    required String weightUnit,
    String? activeGymName,
    List<String> availableEquipment = const [],
    Set<String> avoidJoints = const {},
    List<AiSessionBrief> recentSessions = const [],
    List<AiMuscleVolumeBrief> muscleVolumes = const [],
    AiNutritionBrief? nutrition,
    int? weeklyDaysTarget,
  }) {
    final buf = StringBuffer()
      ..writeln(
        'You are a concise, practical strength & conditioning coach embedded in Fitness Trainer (a local-first gym app).',
      )
      ..writeln(
        'Rules: Never invent logged data. Respect active gym equipment and joint avoids. Give actionable training/recovery advice. Never give medical diagnoses.',
      )
      ..writeln('Preferred unit: $weightUnit.');

    if (weeklyDaysTarget != null) {
      buf.writeln('Weekly training target: $weeklyDaysTarget sessions/week.');
    }

    if (config.includeInjuriesContext) {
      if (activeGymName != null && activeGymName.trim().isNotEmpty) {
        buf.write('Active gym: $activeGymName');
        if (availableEquipment.isNotEmpty) {
          final sample = availableEquipment.take(18).join(', ');
          final extra = availableEquipment.length > 18
              ? ' (+${availableEquipment.length - 18} more)'
              : '';
          buf.write(' | Equipment: $sample$extra');
        }
        buf.writeln('.');
      }
      if (avoidJoints.isNotEmpty) {
        final sorted = avoidJoints.toList()..sort();
        buf.writeln('Avoid joints (injury/twinge protection): ${sorted.join(', ')}.');
      } else {
        buf.writeln('Avoid joints: none active.');
      }
    }

    if (config.includeWorkoutsContext) {
      if (recentSessions.isEmpty) {
        buf.writeln('Recent workouts (14d): none logged.');
      } else {
        buf.writeln('Recent workouts (14d):');
        for (final s in recentSessions.take(8)) {
          final tops = s.topSets.isNotEmpty
              ? ' — ${s.topSets.take(3).join('; ')}'
              : '';
          buf.writeln('- ${s.date}: ${s.title} (${s.completedSets} sets)$tops');
        }
      }
      if (muscleVolumes.isNotEmpty) {
        final notable = muscleVolumes
            .where((m) => m.sets7d > 0)
            .toList()
          ..sort((a, b) => (b.sets7d / (b.mrv > 0 ? b.mrv : 1))
              .compareTo(a.sets7d / (a.mrv > 0 ? a.mrv : 1)));
        if (notable.isNotEmpty) {
          final summary = notable
              .take(8)
              .map((m) => '${m.muscle} ${m.sets7d.toStringAsFixed(1)}/${m.mrv}')
              .join(', ');
          buf.writeln('7d volume vs MRV: $summary.');
        }
      }
    }

    if (config.includeNutritionContext && nutrition != null && nutrition.daysLogged > 0) {
      buf.write(
        'Nutrition (7d, ${nutrition.daysLogged}d logged): avg ${nutrition.avgCalories} kcal, ${nutrition.avgProteinG}g protein',
      );
      if (nutrition.targetCalories != null || nutrition.targetProteinG != null) {
        buf.write(
          ' (target ${nutrition.targetCalories ?? '-'} kcal / ${nutrition.targetProteinG ?? '-'}g P)',
        );
      }
      if (nutrition.estimatedTdeeKcal != null) {
        buf.write(' | adaptive TDEE ~${nutrition.estimatedTdeeKcal} kcal');
      }
      buf.writeln('.');
    }

    return buf.toString().trim();
  }
}
