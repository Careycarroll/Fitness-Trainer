import '../data/assets/exercise_def.dart';
import '../data/db/app_database.dart';
import '../data/repositories/data_repository.dart';
import 'engine_models.dart';
import 'readiness_engine.dart';
import 'workout_logic.dart';

enum FatigueZone { fresh, productive, nearCap, overBudget }

enum LiveMrvZone { belowMev, productive, nearMrv, overMrv }

class ExerciseFatigueContribution {
  final String exerciseId;
  final String exerciseName;
  final double completedFatigue;
  final double projectedRemainingFatigue;
  final int completedWorkingSets;
  final int remainingWorkingSets;

  const ExerciseFatigueContribution({
    required this.exerciseId,
    required this.exerciseName,
    required this.completedFatigue,
    required this.projectedRemainingFatigue,
    required this.completedWorkingSets,
    required this.remainingWorkingSets,
  });

  double get totalFatigue => completedFatigue + projectedRemainingFatigue;
}

class LiveMuscleMrvStatus {
  final String muscle;
  final double prior7DaySets;
  final double sessionCompletedSets;
  final double sessionRemainingSets;
  final int mv;
  final int mev;
  final int mav;
  final int mrv;
  final LiveMrvZone currentZone;
  final LiveMrvZone projectedZone;

  const LiveMuscleMrvStatus({
    required this.muscle,
    required this.prior7DaySets,
    required this.sessionCompletedSets,
    required this.sessionRemainingSets,
    required this.mv,
    required this.mev,
    required this.mav,
    required this.mrv,
    required this.currentZone,
    required this.projectedZone,
  });

  double get currentTotal => prior7DaySets + sessionCompletedSets;
  double get projectedTotal => currentTotal + sessionRemainingSets;
  bool get willExceedMrv => currentTotal <= mrv && projectedTotal > mrv;
}

class LiveFatigueSnapshot {
  final double baseBudget;
  final double readinessMultiplier;
  final double nutritionMultiplier;
  final String? nutritionNote;
  final double effectiveBudget;
  final double completedFatigue;
  final double projectedRemainingFatigue;
  final FatigueZone currentZone;
  final FatigueZone projectedZone;
  final ReadinessTier? readinessTier;
  final List<LiveMuscleMrvStatus> muscles;
  final List<ExerciseFatigueContribution> exerciseBreakdown;

  const LiveFatigueSnapshot({
    required this.baseBudget,
    required this.readinessMultiplier,
    this.nutritionMultiplier = 1.0,
    this.nutritionNote,
    required this.effectiveBudget,
    required this.completedFatigue,
    required this.projectedRemainingFatigue,
    required this.currentZone,
    required this.projectedZone,
    this.readinessTier,
    required this.muscles,
    required this.exerciseBreakdown,
  });

  double get projectedTotalFatigue =>
      completedFatigue + projectedRemainingFatigue;
  double get usedRatio =>
      effectiveBudget > 0 ? completedFatigue / effectiveBudget : 0.0;
  double get projectedRatio =>
      effectiveBudget > 0 ? projectedTotalFatigue / effectiveBudget : 0.0;
  int get overMrvCount =>
      muscles.where((m) => m.currentZone == LiveMrvZone.overMrv).length;
  int get willExceedMrvCount => muscles.where((m) => m.willExceedMrv).length;
  int get nearMrvCount =>
      muscles.where((m) => m.currentZone == LiveMrvZone.nearMrv).length;
  bool get hasTrimRecommendation =>
      currentZone == FatigueZone.overBudget ||
      projectedZone == FatigueZone.overBudget ||
      overMrvCount > 0 ||
      willExceedMrvCount > 0;
}

class FatigueBudgetEngine {
  static double rirMultiplier(double? rir) {
    if (rir == null) return 1.00;
    if (rir <= 0.5) return 1.20;
    if (rir <= 1.5) return 1.10;
    if (rir <= 2.5) return 1.00;
    return 0.85;
  }

  static double readinessBudgetMultiplier(ReadinessTier? tier) =>
      switch (tier) {
        ReadinessTier.peak => 1.10,
        ReadinessTier.normal || null => 1.00,
        ReadinessTier.fatigued => 0.85,
        ReadinessTier.recovery => 0.70,
      };

  static FatigueZone classifyFatigueZone(double fatigue, double budget) {
    if (budget <= 0) return FatigueZone.fresh;
    final ratio = fatigue / budget;
    if (ratio > 1.00) return FatigueZone.overBudget;
    if (ratio >= 0.90) return FatigueZone.nearCap;
    if (ratio >= 0.65) return FatigueZone.productive;
    return FatigueZone.fresh;
  }

  static LiveMrvZone classifyMrvZone({
    required double totalSets,
    required int mev,
    required int mav,
    required int mrv,
  }) {
    if (totalSets > mrv) return LiveMrvZone.overMrv;
    if (totalSets > mav) return LiveMrvZone.nearMrv;
    if (totalSets >= mev) return LiveMrvZone.productive;
    return LiveMrvZone.belowMev;
  }

  static LiveFatigueSnapshot evaluate({
    required String sessionId,
    required List<LoggedSet> sessionSets,
    required List<CompletedSetWithDate> allCompletedSetsWithDate,
    required Map<String, ExerciseDef> exercises,
    Map<String, ({int mv, int mev, int mav, int mrv})> userLandmarks = const {},
    Map<String, VolumeLandmarkDef> defaultLandmarks = const {},
    double baseBudget = 18.0,
    ReadinessTier? readinessTier,
    double nutritionMultiplier = 1.0,
    String? nutritionNote,
    DateTime? now,
  }) {
    final safeBaseBudget = baseBudget > 0 ? baseBudget : 18.0;
    final readyMult = readinessBudgetMultiplier(readinessTier);
    final safeNutrMult = nutritionMultiplier.clamp(0.75, 1.15);
    final effectiveBudget = safeBaseBudget * readyMult * safeNutrMult;

    final refNow = now ?? DateTime.now();
    final todayDate = DateTime(refNow.year, refNow.month, refNow.day);
    final cutoffDate = todayDate.subtract(const Duration(days: 6));

    // 1. Per-session fatigue and muscle contributions
    double completedFatigue = 0.0;
    double projectedRemainingFatigue = 0.0;

    final sessionCompletedByMuscle = <String, double>{};
    final sessionRemainingByMuscle = <String, double>{};
    final targetMuscles = <String>{};

    final exCompletedFatigue = <String, double>{};
    final exRemainingFatigue = <String, double>{};
    final exCompletedSets = <String, int>{};
    final exRemainingSets = <String, int>{};
    final exNames = <String, String>{};

    for (final s in sessionSets) {
      final ex = exercises[s.exerciseId];
      final eff = WorkoutLogic.effectiveSetWeight(
        s.setType,
        s.rir,
        hasParent: s.parentSetId != null,
      );
      final fatigueCost = (ex?.fatigueCost ?? 2).toDouble();
      final setFatigue =
          eff > 0 ? (fatigueCost / 3.0) * eff * rirMultiplier(s.rir) : 0.0;

      final isDone = s.isComplete == 1;
      if (isDone) {
        completedFatigue += setFatigue;
      } else {
        projectedRemainingFatigue += setFatigue;
      }

      if (ex != null && eff > 0) {
        exNames[ex.id] = ex.name;
        if (isDone) {
          exCompletedFatigue[ex.id] =
              (exCompletedFatigue[ex.id] ?? 0.0) + setFatigue;
          exCompletedSets[ex.id] = (exCompletedSets[ex.id] ?? 0) + 1;
        } else {
          exRemainingFatigue[ex.id] =
              (exRemainingFatigue[ex.id] ?? 0.0) + setFatigue;
          exRemainingSets[ex.id] = (exRemainingSets[ex.id] ?? 0) + 1;
        }

        final target =
            isDone ? sessionCompletedByMuscle : sessionRemainingByMuscle;
        for (final m in ex.primaryMuscles) {
          targetMuscles.add(m);
          target[m] = (target[m] ?? 0.0) + eff;
        }
        for (final m in ex.secondaryMuscles) {
          targetMuscles.add(m);
          target[m] = (target[m] ?? 0.0) + (eff * 0.5);
        }
      }
    }

    // 2. Prior 7-day rolling completed sets (excluding current sessionId)
    final priorByMuscle = <String, double>{};
    for (final item in allCompletedSetsWithDate) {
      if (item.set.sessionId == sessionId) continue;
      final dt = DateTime.tryParse(item.sessionDate);
      if (dt == null) continue;
      final dayOnly = DateTime(dt.year, dt.month, dt.day);
      if (dayOnly.isBefore(cutoffDate)) continue;

      final ex = exercises[item.set.exerciseId];
      if (ex == null) continue;
      final eff = WorkoutLogic.effectiveSetWeight(
        item.set.setType,
        item.set.rir,
        hasParent: item.set.parentSetId != null,
      );
      if (eff <= 0) continue;

      for (final m in ex.primaryMuscles) {
        priorByMuscle[m] = (priorByMuscle[m] ?? 0.0) + eff;
      }
      for (final m in ex.secondaryMuscles) {
        priorByMuscle[m] = (priorByMuscle[m] ?? 0.0) + (eff * 0.5);
      }
    }

    // 3. Build muscle status list
    final muscles = <LiveMuscleMrvStatus>[];
    for (final m in targetMuscles) {
      final prior = priorByMuscle[m] ?? 0.0;
      final curAdd = sessionCompletedByMuscle[m] ?? 0.0;
      final remAdd = sessionRemainingByMuscle[m] ?? 0.0;
      final userLm = userLandmarks[m];
      final defLm = defaultLandmarks[m];
      final mv = userLm?.mv ?? defLm?.mv ?? 4;
      final mev = userLm?.mev ?? defLm?.mev ?? 8;
      final mav = userLm?.mav ?? defLm?.mav ?? 14;
      final mrv = userLm?.mrv ?? defLm?.mrv ?? 20;

      final curTotal = prior + curAdd;
      final projTotal = curTotal + remAdd;
      muscles.add(LiveMuscleMrvStatus(
        muscle: m,
        prior7DaySets: prior,
        sessionCompletedSets: curAdd,
        sessionRemainingSets: remAdd,
        mv: mv,
        mev: mev,
        mav: mav,
        mrv: mrv,
        currentZone: classifyMrvZone(
          totalSets: curTotal,
          mev: mev,
          mav: mav,
          mrv: mrv,
        ),
        projectedZone: classifyMrvZone(
          totalSets: projTotal,
          mev: mev,
          mav: mav,
          mrv: mrv,
        ),
      ));
    }

    muscles.sort((a, b) {
      final aAlert = a.currentZone == LiveMrvZone.overMrv
          ? 0
          : (a.willExceedMrv ? 1 : 2);
      final bAlert = b.currentZone == LiveMrvZone.overMrv
          ? 0
          : (b.willExceedMrv ? 1 : 2);
      if (aAlert != bAlert) return aAlert.compareTo(bAlert);
      return b.currentTotal.compareTo(a.currentTotal);
    });

    // 4. Exercise breakdown sorted by total fatigue desc
    final breakdown = exNames.keys
        .map((id) => ExerciseFatigueContribution(
              exerciseId: id,
              exerciseName: exNames[id] ?? id,
              completedFatigue: exCompletedFatigue[id] ?? 0.0,
              projectedRemainingFatigue: exRemainingFatigue[id] ?? 0.0,
              completedWorkingSets: exCompletedSets[id] ?? 0,
              remainingWorkingSets: exRemainingSets[id] ?? 0,
            ))
        .toList()
      ..sort((a, b) => b.totalFatigue.compareTo(a.totalFatigue));

    return LiveFatigueSnapshot(
      baseBudget: safeBaseBudget,
      readinessMultiplier: readyMult,
      nutritionMultiplier: safeNutrMult,
      nutritionNote: nutritionNote,
      effectiveBudget: effectiveBudget,
      completedFatigue: completedFatigue,
      projectedRemainingFatigue: projectedRemainingFatigue,
      currentZone: classifyFatigueZone(completedFatigue, effectiveBudget),
      projectedZone: classifyFatigueZone(
        completedFatigue + projectedRemainingFatigue,
        effectiveBudget,
      ),
      readinessTier: readinessTier,
      muscles: muscles,
      exerciseBreakdown: breakdown,
    );
  }
}
