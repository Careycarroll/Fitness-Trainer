import '../data/assets/exercise_def.dart';
import 'plate_inventory.dart';
import 'workout_logic.dart';

enum LoadTranslationSource {
  priorHistory,
  modalityRatio,
  unchanged,
  none,
}

class TranslatedLoadResult {
  final double? weightKg;
  final LoadTranslationSource source;
  final String badgeLabel;
  final String rationale;

  const TranslatedLoadResult({
    required this.weightKg,
    required this.source,
    required this.badgeLabel,
    required this.rationale,
  });
}

enum _Modality { barbell, smith, dumbbell, kettlebell, cable, machine, bodyweight }

/// Pure-Dart load translator for exercise swaps and Busy Gym rerouting (`#290`).
abstract final class LoadTranslationEngine {
  static _Modality _modalityOf(ExerciseDef ex) {
    final lt = (ex.loadType ?? '').toLowerCase();
    final eq = ex.equipment.map((e) => e.toLowerCase()).toSet();
    if (eq.isEmpty || (eq.length == 1 && eq.contains('bodyweight')) || lt == 'bodyweight') {
      return _Modality.bodyweight;
    }
    if (eq.contains('smith_machine') || lt == 'smith_machine') {
      return _Modality.smith;
    }
    if (lt == 'dumbbell' || eq.contains('dumbbell')) {
      return _Modality.dumbbell;
    }
    if (lt == 'kettlebell' || eq.contains('kettlebell')) {
      return _Modality.kettlebell;
    }
    if (lt == 'barbell' ||
        eq.contains('barbell') ||
        eq.contains('ez_bar') ||
        eq.contains('trap_bar') ||
        eq.contains('safety_bar') ||
        eq.contains('swiss_bar')) {
      return _Modality.barbell;
    }
    if (lt == 'cable' || eq.contains('cable')) {
      return _Modality.cable;
    }
    return _Modality.machine;
  }

  static bool _isUnilateral(ExerciseDef ex) {
    if (ex.unilateral) return true;
    final lower = ex.name.toLowerCase();
    return lower.contains('single') ||
        lower.contains('one-arm') ||
        lower.contains('one arm') ||
        lower.contains('split') ||
        lower.contains('bulgarian') ||
        lower.contains('unilateral');
  }

  static bool _isLegPress(ExerciseDef ex) =>
      ex.equipment.contains('leg_press') ||
      ex.name.toLowerCase().contains('leg press');

  static bool _isBarbell(ExerciseDef ex) =>
      _modalityOf(ex) == _Modality.barbell;

  static double _roundToStep(double value, double step) {
    final safeStep = step > 0 ? step : 2.5;
    final rounded = (value / safeStep).round() * safeStep;
    return rounded < 0 ? 0.0 : rounded;
  }

  /// Translates load from [fromExercise] to [toExercise].
  ///
  /// Prior working-set history on [toExercise] always takes precedence over
  /// biomechanical modality ratios.
  static TranslatedLoadResult translate({
    required ExerciseDef fromExercise,
    required ExerciseDef toExercise,
    required double? currentWeightKg,
    int? targetReps,
    double? priorTargetWeightKg,
    String unit = 'lb',
    double? step,
    bool? fromCountBoth,
    bool? toCountBoth,
    GymPlateInventory? plateInventory,
  }) {
    final resolvedStep = step ??
        WorkoutLogic.weightStepFor(
          toExercise,
          unit,
          defaultPlateIncrement: unit == 'kg' ? 2.5 : 5.0,
        );
    final toHeader = WorkoutLogic.weightHeaderLabel(toExercise, unit);
    final toBoth = toCountBoth ?? WorkoutLogic.defaultCountBoth(toExercise);
    final fromBoth = fromCountBoth ?? WorkoutLogic.defaultCountBoth(fromExercise);

    // Rule 1: Prior target exercise history wins.
    if (priorTargetWeightKg != null && priorTargetWeightKg > 0) {
      final disp = _roundToStep(
        WorkoutLogic.kgToDisplay(priorTargetWeightKg, unit),
        resolvedStep,
      );
      final dispStr = WorkoutLogic.formatNum(disp);
      final labelSuffix = toBoth ? ' $unit/hand' : ' $unit';
      return TranslatedLoadResult(
        weightKg: WorkoutLogic.displayToKg(disp, unit),
        source: LoadTranslationSource.priorHistory,
        badgeLabel: 'Last: $dispStr$labelSuffix',
        rationale: 'Using recent logged weight ($dispStr $toHeader)',
      );
    }

    final toMod = _modalityOf(toExercise);
    if (toMod == _Modality.bodyweight) {
      return const TranslatedLoadResult(
        weightKg: null,
        source: LoadTranslationSource.none,
        badgeLabel: 'Bodyweight',
        rationale: 'Target movement is bodyweight',
      );
    }

    if (fromExercise.id == toExercise.id) {
      if (currentWeightKg == null || currentWeightKg <= 0) {
        return const TranslatedLoadResult(
          weightKg: null,
          source: LoadTranslationSource.none,
          badgeLabel: '—',
          rationale: 'No baseline load',
        );
      }
      final disp = WorkoutLogic.kgToDisplay(currentWeightKg, unit);
      return TranslatedLoadResult(
        weightKg: currentWeightKg,
        source: LoadTranslationSource.unchanged,
        badgeLabel: '${WorkoutLogic.formatNum(disp)} $unit',
        rationale: 'Same exercise',
      );
    }

    if (currentWeightKg == null || currentWeightKg <= 0) {
      return const TranslatedLoadResult(
        weightKg: null,
        source: LoadTranslationSource.none,
        badgeLabel: 'Set load',
        rationale: 'No prior load or baseline weight',
      );
    }

    final fromMod = _modalityOf(fromExercise);
    final fromUni = _isUnilateral(fromExercise);
    final toUni = _isUnilateral(toExercise);

    // Rule 2: Normalize source load to total external load (both hands when DB/KB pair).
    var totalKg = currentWeightKg * (fromBoth ? 2.0 : 1.0);

    // Special-case Barbell Squat <-> Leg Press
    final ratio = _computeRatio(
      fromMod: fromMod,
      toMod: toMod,
      fromExercise: fromExercise,
      toExercise: toExercise,
      fromUni: fromUni,
      toUni: toUni,
    );

    totalKg *= ratio;

    // Convert back to per-hand when destination counts both implements.
    var targetKg = toBoth ? totalKg / 2.0 : totalKg;
    if (targetKg < 0) targetKg = 0.0;

    var disp = _roundToStep(
      WorkoutLogic.kgToDisplay(targetKg, unit),
      resolvedStep,
    );

    // Snap barbell targets to bounded plate inventory when provided.
    if (_isBarbell(toExercise) &&
        plateInventory != null &&
        !plateInventory.isUnlimited &&
        disp > 0) {
      final bar = plateInventory.barWeightFor(toExercise.equipment, unit);
      final solved = PlateInventoryEngine.solveLoad(
        targetWeight: disp,
        barWeight: bar,
        inventory: plateInventory,
        unit: unit,
      );
      disp = solved.resolvedWeight;
    }

    final finalKg = WorkoutLogic.displayToKg(disp, unit);
    final dispStr = WorkoutLogic.formatNum(disp);
    final labelSuffix = toBoth ? ' $unit/hand' : ' $unit';
    final pct = (ratio * 100).round();

    return TranslatedLoadResult(
      weightKg: finalKg,
      source: LoadTranslationSource.modalityRatio,
      badgeLabel: 'Est. $dispStr$labelSuffix',
      rationale: 'Scaled ~$pct% (${fromMod.name} → ${toMod.name})',
    );
  }

  static double _computeRatio({
    required _Modality fromMod,
    required _Modality toMod,
    required ExerciseDef fromExercise,
    required ExerciseDef toExercise,
    required bool fromUni,
    required bool toUni,
  }) {
    var ratio = 1.0;

    if (fromMod == _Modality.barbell && _isLegPress(toExercise)) {
      ratio = 1.75;
    } else if (_isLegPress(fromExercise) && toMod == _Modality.barbell) {
      ratio = 0.55;
    } else {
      final fromFree = fromMod == _Modality.dumbbell || fromMod == _Modality.kettlebell;
      final toFree = toMod == _Modality.dumbbell || toMod == _Modality.kettlebell;
      final fromCableMach = fromMod == _Modality.cable || fromMod == _Modality.machine;
      final toCableMach = toMod == _Modality.cable || toMod == _Modality.machine;

      if (fromMod == _Modality.barbell && toFree) {
        ratio = 0.80;
      } else if (fromFree && toMod == _Modality.barbell) {
        ratio = 1.18;
      } else if (fromMod == _Modality.barbell && toMod == _Modality.smith) {
        ratio = 1.05;
      } else if (fromMod == _Modality.smith && toMod == _Modality.barbell) {
        ratio = 0.95;
      } else if (fromMod == _Modality.barbell && toCableMach) {
        ratio = 1.10;
      } else if (fromCableMach && toMod == _Modality.barbell) {
        ratio = 0.90;
      } else if (fromFree && toCableMach) {
        ratio = 1.20;
      } else if (fromCableMach && toFree) {
        ratio = 0.82;
      } else if (fromMod == _Modality.smith && toFree) {
        ratio = 0.78;
      } else if (fromFree && toMod == _Modality.smith) {
        ratio = 1.22;
      }
    }

    // Apply bilateral <-> unilateral factor when laterality differs.
    if (!fromUni && toUni) {
      ratio = fromMod == _Modality.barbell &&
              (toMod == _Modality.dumbbell || toMod == _Modality.kettlebell)
          ? 0.38
          : ratio * 0.45;
    } else if (fromUni && !toUni) {
      ratio = (fromMod == _Modality.dumbbell || fromMod == _Modality.kettlebell) &&
              toMod == _Modality.barbell
          ? 2.40
          : ratio * 2.15;
    }

    return ratio;
  }
}
