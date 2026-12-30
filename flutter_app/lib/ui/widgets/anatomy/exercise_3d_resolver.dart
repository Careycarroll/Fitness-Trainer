import '../../../data/assets/exercise_def.dart';
import 'exercise_3d_templates.dart';
import 'iso_math.dart';

/// Deterministically resolves any catalog or custom [ExerciseDef] into a
/// tailored 3D [IsoExerciseSpec] with appropriate movement template, 3D prop,
/// and canonical 22-muscle primary/secondary highlights.
IsoExerciseSpec resolveExercise3dSpec(ExerciseDef exercise) {
  final templateId = _resolveTemplateId(exercise);
  final base = Exercise3dTemplates.byId[templateId] ??
      Exercise3dTemplates.byId['squat_back']!;

  final resolvedProp = _resolveProp(exercise, base.prop, templateId);
  final patternTag = exercise.pattern.replaceAll('_', ' ').toUpperCase();
  final equipSummary = exercise.equipment.isEmpty
      ? (exercise.loadType ?? 'bodyweight')
      : exercise.equipment.take(2).map((e) => e.replaceAll('_', ' ')).join(' · ');

  return base.copyWith(
    id: exercise.id,
    templateId: templateId,
    name: exercise.name,
    subtitle: '$equipSummary${exercise.unilateral ? ' · unilateral' : ''}',
    patternLabel: '$patternTag · ${_shortTemplateLabel(templateId)}',
    prop: resolvedProp,
    primaryMuscles: exercise.primaryMuscles.toSet(),
    secondaryMuscles: exercise.secondaryMuscles.toSet(),
  );
}

String _shortTemplateLabel(String templateId) {
  final parts = templateId.split('_');
  if (parts.length <= 1) return templateId.toUpperCase();
  return parts.skip(1).join(' ').toUpperCase();
}

String _resolveTemplateId(ExerciseDef ex) {
  final pat = ex.pattern.toLowerCase();
  final fam = (ex.exerciseFamily ?? '').toLowerCase();
  final name = ex.name.toLowerCase();
  final pos = (ex.position ?? '').toLowerCase();

  switch (pat) {
    case 'hinge':
      if (name.contains('sumo')) return 'hinge_sumo_deadlift';
      if (fam == 'hip_thrust' ||
          name.contains('hip thrust') ||
          name.contains('glute bridge') ||
          name.contains('frog pump')) {
        return 'hinge_hip_thrust';
      }
      if (fam == 'good_morning' || name.contains('good morning')) {
        return 'hinge_good_morning';
      }
      if (fam == 'back_extension' ||
          fam == 'hip_extension' ||
          name.contains('extension') ||
          name.contains('hyper')) {
        return 'hinge_back_extension';
      }
      if (fam == 'single_leg_hinge' ||
          (ex.unilateral && (name.contains('rdl') || name.contains('romanian') || name.contains('single-leg')))) {
        return 'hinge_single_leg_rdl';
      }
      if (fam == 'romanian_deadlift' ||
          fam == 'stiff_leg_deadlift' ||
          name.contains('romanian') ||
          name.contains('stiff-leg') ||
          name.contains('rdl')) {
        return 'hinge_rdl';
      }
      if (fam == 'pull_through' || name.contains('swing') || name.contains('pull-through')) {
        return 'hinge_kettlebell_swing';
      }
      if (fam == 'nordic_curl') return 'iso_leg_curl';
      return 'hinge_conventional_deadlift';

    case 'squat':
      if (fam == 'leg_press' || name.contains('leg press')) {
        return 'squat_leg_press';
      }
      if (fam == 'single_leg_squat' ||
          name.contains('pistol') ||
          name.contains('single-leg')) {
        return 'squat_pistol';
      }
      if (fam == 'lateral_squat' ||
          name.contains('cossack') ||
          name.contains('lateral')) {
        return 'squat_lateral';
      }
      if (name.contains('front') ||
          name.contains('goblet') ||
          name.contains('zercher') ||
          name.contains('sissy')) {
        return 'squat_front_goblet';
      }
      return 'squat_back';

    case 'lunge':
      if (fam == 'step_up' || name.contains('step-up') || name.contains('step-down')) {
        return 'lunge_step_up';
      }
      return 'lunge_split_squat';

    case 'push_h':
      if (fam == 'push_up' ||
          fam == 'bodyweight_extension' ||
          name.contains('push-up') ||
          name.contains('push up')) {
        return 'push_h_pushup';
      }
      if (fam == 'dip' || name.contains('dip')) {
        return 'push_h_dip';
      }
      if (fam == 'fly' || name.contains('fly') || name.contains('pec deck')) {
        return 'push_h_fly';
      }
      if (name.contains('incline')) {
        return 'push_h_incline_bench';
      }
      if (name.contains('decline')) {
        return 'push_h_decline_bench';
      }
      if (fam == 'cable_press' ||
          fam == 'machine_press' ||
          fam == 'plate_press' ||
          name.contains('standing') ||
          name.contains('machine')) {
        return 'push_h_standing_press';
      }
      return 'push_h_flat_bench';

    case 'push_v':
      if (fam == 'pike_push_up' ||
          name.contains('pike') ||
          name.contains('handstand')) {
        return 'push_v_pike_pushup';
      }
      if (name.contains('seated') ||
          fam == 'machine_shoulder_press' ||
          pos == 'seated') {
        return 'push_v_overhead_seated';
      }
      return 'push_v_overhead_standing';

    case 'pull_h':
      if (fam == 'face_pull' || name.contains('face pull') || name.contains('pull-apart')) {
        return 'pull_h_face_pull';
      }
      if (fam == 'reverse_fly' || name.contains('reverse fly') || name.contains('rear delt fly')) {
        return 'pull_h_reverse_fly';
      }
      if (fam == 'cable_row' ||
          fam == 'machine_row' ||
          name.contains('seated') ||
          name.contains('machine') ||
          pos == 'seated') {
        return 'pull_h_seated_row';
      }
      if (ex.unilateral || name.contains('single-arm') || name.contains('one-arm')) {
        return 'pull_h_single_arm_row';
      }
      return 'pull_h_bent_row';

    case 'pull_v':
      if (fam == 'pull_up' ||
          name.contains('pull-up') ||
          name.contains('chin-up') ||
          name.contains('muscle-up')) {
        return 'pull_v_pullup';
      }
      if (fam == 'pulldown' || name.contains('pulldown')) {
        return 'pull_v_lat_pulldown';
      }
      if (fam == 'pullover' || name.contains('pullover') || name.contains('straight-arm')) {
        return 'pull_v_pullover';
      }
      if (fam == 'upright_row' || name.contains('upright row')) {
        return 'pull_v_upright_row';
      }
      return 'pull_v_lat_pulldown';

    case 'isolation':
      if (fam.contains('curl') &&
          !fam.contains('leg') &&
          !fam.contains('nordic') &&
          !fam.contains('sliding') &&
          !fam.contains('wrist') &&
          !name.contains('leg curl') &&
          !name.contains('wrist') &&
          !name.contains('neck')) {
        return 'iso_biceps_curl';
      }
      if (fam == 'pushdown' || name.contains('pushdown')) {
        return 'iso_triceps_pushdown';
      }
      if (fam == 'overhead_extension' ||
          (name.contains('overhead') && name.contains('extension'))) {
        return 'iso_overhead_triceps';
      }
      if (fam == 'skullcrusher' ||
          name.contains('skullcrusher') ||
          name.contains('lying triceps')) {
        return 'iso_skullcrusher';
      }
      if (fam == 'bodyweight_extension' ||
          (fam == 'kickback' && name.contains('tricep'))) {
        return 'iso_triceps_pushdown';
      }
      if (fam == 'lateral_raise' || name.contains('lateral raise')) {
        return 'iso_lateral_raise';
      }
      if (fam == 'front_raise' || name.contains('front raise')) {
        return 'iso_front_raise';
      }
      if (fam == 'shrug' || name.contains('shrug')) {
        return 'iso_shrug';
      }
      if (fam == 'wrist_curl' ||
          fam == 'wrist_roller' ||
          fam == 'forearm_rotation' ||
          fam == 'grip') {
        return 'iso_wrist_curl';
      }
      if (fam == 'external_rotation') {
        return 'pull_h_face_pull';
      }
      if (fam == 'leg_extension' || fam == 'tke') {
        return 'iso_leg_extension';
      }
      if (fam == 'leg_curl' || fam == 'sliding_curl' || fam == 'nordic') {
        return 'iso_leg_curl';
      }
      if (fam == 'sissy_squat') {
        return 'squat_front_goblet';
      }
      if (fam.contains('calf') || fam == 'tibialis_raise') {
        return 'iso_calf_raise';
      }
      if (fam == 'glute_kickback' ||
          fam == 'kickback' ||
          fam == 'hip_flexor') {
        return 'iso_glute_kickback';
      }
      if (fam == 'hip_abduction' ||
          fam == 'hip_adduction' ||
          fam == 'band_walk' ||
          fam == 'copenhagen') {
        return 'iso_hip_abduction';
      }
      if (fam == 'hip_thrust') {
        return 'hinge_hip_thrust';
      }
      if (fam == 'back_extension') {
        return 'hinge_back_extension';
      }
      if (fam == 'neck') {
        return 'core_crunch';
      }
      return 'iso_biceps_curl';

    case 'core':
      if (fam == 'leg_raise' || fam == 'hip_flexor' || name.contains('hanging')) {
        return 'core_hanging_leg_raise';
      }
      if (fam == 'rotation' || fam == 'anti_rotation' || name.contains('woodchop') || name.contains('pallof')) {
        return 'core_rotation';
      }
      if (fam == 'side_flexion' || name.contains('side bend') || name.contains('side plank')) {
        return 'core_side_flexion';
      }
      if (fam == 'spinal_flexion' || name.contains('crunch') || name.contains('sit-up')) {
        return 'core_crunch';
      }
      return 'core_plank';

    case 'explosive':
      if (fam == 'swing' || fam == 'kettlebell_ballistic' || name.contains('swing')) {
        return 'hinge_kettlebell_swing';
      }
      if (fam == 'jump' || fam == 'squat' || fam == 'kneeling_squat' || name.contains('jump')) {
        return 'explosive_jump';
      }
      if (fam == 'throw' || name.contains('slam') || name.contains('throw') || name.contains('pass')) {
        return 'explosive_med_ball_slam';
      }
      if (fam == 'pull_up' || name.contains('muscle-up')) {
        return 'pull_v_pullup';
      }
      if (fam == 'push_up') {
        return 'push_h_pushup';
      }
      if (fam == 'shrug') {
        return 'iso_shrug';
      }
      return 'explosive_clean_snatch';

    case 'carry':
      if (fam == 'sled' || name.contains('sled')) {
        return 'locomotion_sled_push';
      }
      if (fam == 'grip_hold' && name.contains('hang')) {
        return 'pull_v_pullup';
      }
      return 'carry_farmers';

    case 'locomotion':
      if (fam == 'crawl' || name.contains('crawl') || name.contains('climber')) {
        return 'locomotion_crawl';
      }
      return 'locomotion_sled_push';

    case 'mobility':
      if (fam == 'yoga_extension' || fam == 'spine_mobility' || fam == 'yoga_recovery') {
        return 'mobility_cobra_dog';
      }
      if (fam == 'yoga_lunge' || fam == 'hip_mobility') {
        return 'mobility_warrior_lunge';
      }
      if (fam == 'yoga_plank') {
        return 'core_plank';
      }
      if (fam == 'pilates_core') {
        return 'core_crunch';
      }
      if (fam == 'thoracic_rotation') {
        return 'core_rotation';
      }
      return 'mobility_forward_fold';

    case 'monostructural':
      if (fam == 'cycle' || name.contains('bike') || name.contains('cycl')) {
        return 'cardio_cycle';
      }
      if (fam == 'rowing_machine' || name.contains('row')) {
        return 'cardio_rower';
      }
      if (fam == 'boxing' || name.contains('box')) {
        return 'cardio_boxing';
      }
      if (fam == 'jump_rope' || name.contains('jump rope')) {
        return 'explosive_jump';
      }
      if (fam == 'battle_rope') {
        return 'pull_v_pullover';
      }
      return 'cardio_run_walk';

    default:
      return 'squat_back';
  }
}

IsoPropType _resolveProp(
  ExerciseDef ex,
  IsoPropType templateDefault,
  String templateId,
) {
  final load = (ex.loadType ?? '').toLowerCase();
  final eq = ex.equipment.map((e) => e.toLowerCase()).toSet();
  final name = ex.name.toLowerCase();

  final isBarbell = load == 'barbell' ||
      eq.contains('barbell') ||
      eq.contains('ez_bar') ||
      eq.contains('trap_bar') ||
      eq.contains('safety_bar') ||
      eq.contains('smith_machine');
  final isDumbbell = load == 'dumbbell' || eq.contains('dumbbell');
  final isKettlebell = load == 'kettlebell' || eq.contains('kettlebell');
  final isCable = load == 'cable' || eq.contains('cable') || eq.contains('lat_pulldown');
  final isBodyweight = load == 'bodyweight' || load == 'none';
  final isMedBall = eq.contains('med_ball') || name.contains('med ball');

  // Bench press variants adapt barbell vs dumbbell cleanly
  if (templateId == 'push_h_flat_bench') {
    if (isDumbbell) return IsoPropType.flatBenchDumbbells;
    return IsoPropType.flatBenchBarbell;
  }
  if (templateId == 'push_h_incline_bench') {
    if (isBarbell) return IsoPropType.inclineBenchBarbell;
    return IsoPropType.inclineBenchDumbbells;
  }
  if (templateId == 'push_h_decline_bench') {
    if (isDumbbell) return IsoPropType.declineBenchDumbbells;
    return IsoPropType.declineBenchBarbell;
  }
  if (templateId == 'push_v_overhead_seated') {
    if (isBarbell) return IsoPropType.seatedBenchBarbell;
    if (isBodyweight) return IsoPropType.seatedBenchNone;
    return IsoPropType.seatedBenchDumbbells;
  }
  if (templateId == 'iso_skullcrusher') {
    if (isDumbbell) return IsoPropType.flatBenchDumbbells;
    return IsoPropType.flatBenchBarbell;
  }
  if (templateId == 'squat_back') {
    if (isBodyweight) return IsoPropType.none;
    if (isDumbbell) return IsoPropType.dumbbellsBoth;
    if (isKettlebell) return IsoPropType.kettlebellBothHands;
    return IsoPropType.barbellBack;
  }
  if (templateId == 'squat_front_goblet') {
    if (isBodyweight) return IsoPropType.none;
    if (isKettlebell || name.contains('goblet')) {
      return IsoPropType.kettlebellBothHands;
    }
    if (isDumbbell) return IsoPropType.dumbbellsBoth;
    return IsoPropType.barbellFrontRack;
  }
  if (templateId == 'hinge_hip_thrust') {
    if (isBodyweight) return IsoPropType.none;
    return IsoPropType.hipThrustBenchBarbell;
  }
  if (templateId == 'squat_leg_press') {
    return IsoPropType.seatedBenchNone;
  }

  // Keep structural environment props intact
  if (templateDefault == IsoPropType.pullupBar ||
      templateDefault == IsoPropType.dipBars ||
      templateDefault == IsoPropType.plyoBox ||
      templateDefault == IsoPropType.sled) {
    return templateDefault;
  }

  if (isMedBall) return IsoPropType.medBall;
  if (isCable) {
    if (templateDefault == IsoPropType.cableHigh ||
        templateDefault == IsoPropType.cableMid ||
        templateDefault == IsoPropType.cableLow) {
      return templateDefault;
    }
    return IsoPropType.cableLow;
  }
  if (isKettlebell) {
    return ex.unilateral
        ? IsoPropType.kettlebellRightOnly
        : IsoPropType.kettlebellBothHands;
  }
  if (isDumbbell) {
    if (ex.unilateral && templateId == 'pull_h_single_arm_row') {
      return IsoPropType.dumbbellRightOnly;
    }
    return IsoPropType.dumbbellsBoth;
  }
  if (isBarbell) {
    return IsoPropType.barbellHands;
  }
  if (isBodyweight &&
      templateDefault != IsoPropType.seatedBenchNone &&
      templateDefault != IsoPropType.none) {
    return IsoPropType.none;
  }
  return templateDefault;
}
