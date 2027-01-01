import 'package:flutter/material.dart';

import '../widgets/anatomy/gpu_mannequin_viewer.dart';


class _MovementEntry {
  const _MovementEntry({
    required this.clipName,
    required this.label,
    required this.pattern,
    required this.startPose,
    required this.peakPose,
    required this.defaultProp,
    this.primaryMuscles = const [],
    this.secondaryMuscles = const [],
  });

  final String clipName;
  final String label;
  final String pattern;
  final String startPose;
  final String peakPose;
  final MannequinProp defaultProp;
  final List<String> primaryMuscles;
  final List<String> secondaryMuscles;
}

const List<String> _kPatterns = [
  'All',
  'Squat',
  'Hinge',
  'Lunge',
  'Push H',
  'Push V',
  'Pull H',
  'Pull V',
  'Isolation',
  'Core',
  'Explosive',
  'Carry',
  'Mobility',
  'Cardio',
];

/// Complete pattern-grouped HD 3D movement catalog matching `exercise_pose_lib.py`.
const List<_MovementEntry> _kMovements = [
  // === SQUAT ===
  _MovementEntry(
    clipName: 'squat',
    label: 'Bodyweight / Goblet Squat',
    pattern: 'Squat',
    startPose: 'pose_squat_start',
    peakPose: 'pose_squat_bottom',
    defaultProp: MannequinProp.none,
    primaryMuscles: ['quads', 'glutes'],
    secondaryMuscles: ['hamstrings', 'adductors'],
  ),
  _MovementEntry(
    clipName: 'barbell_squat',
    label: 'Barbell Back Squat',
    pattern: 'Squat',
    startPose: 'pose_bb_squat_start',
    peakPose: 'pose_bb_squat_bottom',
    defaultProp: MannequinProp.barbell,
    primaryMuscles: ['quads', 'glutes'],
    secondaryMuscles: ['hamstrings', 'erectors'],
  ),
  _MovementEntry(
    clipName: 'front_squat',
    label: 'Front Squat',
    pattern: 'Squat',
    startPose: 'pose_front_squat_start',
    peakPose: 'pose_front_squat_bottom',
    defaultProp: MannequinProp.barbell,
    primaryMuscles: ['quads'],
    secondaryMuscles: ['glutes', 'abs'],
  ),
  _MovementEntry(
    clipName: 'leg_press',
    label: 'Leg Press',
    pattern: 'Squat',
    startPose: 'pose_leg_press_start',
    peakPose: 'pose_leg_press_bottom',
    defaultProp: MannequinProp.inclineBench,
    primaryMuscles: ['quads', 'glutes'],
    secondaryMuscles: ['hamstrings'],
  ),
  _MovementEntry(
    clipName: 'pistol_squat',
    label: 'Pistol Squat',
    pattern: 'Squat',
    startPose: 'pose_pistol_start',
    peakPose: 'pose_pistol_bottom',
    defaultProp: MannequinProp.none,
    primaryMuscles: ['quads', 'glutes'],
    secondaryMuscles: ['calves', 'abs'],
  ),
  _MovementEntry(
    clipName: 'lateral_squat',
    label: 'Lateral / Cossack Squat',
    pattern: 'Squat',
    startPose: 'pose_lateral_squat_start',
    peakPose: 'pose_lateral_squat_bottom',
    defaultProp: MannequinProp.none,
    primaryMuscles: ['quads', 'adductors'],
    secondaryMuscles: ['glutes'],
  ),

  // === HINGE ===
  _MovementEntry(
    clipName: 'hinge',
    label: 'DB RDL / Hip Hinge',
    pattern: 'Hinge',
    startPose: 'pose_hinge_top',
    peakPose: 'pose_hinge_bottom',
    defaultProp: MannequinProp.dumbbells,
    primaryMuscles: ['hamstrings', 'glutes'],
    secondaryMuscles: ['erectors', 'lats'],
  ),
  _MovementEntry(
    clipName: 'deadlift',
    label: 'Conventional Deadlift',
    pattern: 'Hinge',
    startPose: 'pose_deadlift_bottom',
    peakPose: 'pose_deadlift_top',
    defaultProp: MannequinProp.barbell,
    primaryMuscles: ['hamstrings', 'glutes', 'erectors'],
    secondaryMuscles: ['quads', 'traps', 'forearms'],
  ),
  _MovementEntry(
    clipName: 'sumo_deadlift',
    label: 'Sumo Deadlift',
    pattern: 'Hinge',
    startPose: 'pose_sumo_bottom',
    peakPose: 'pose_sumo_top',
    defaultProp: MannequinProp.barbell,
    primaryMuscles: ['glutes', 'adductors', 'quads'],
    secondaryMuscles: ['hamstrings', 'erectors'],
  ),
  _MovementEntry(
    clipName: 'single_leg_rdl',
    label: 'Single-Leg RDL',
    pattern: 'Hinge',
    startPose: 'pose_sl_rdl_top',
    peakPose: 'pose_sl_rdl_bottom',
    defaultProp: MannequinProp.dumbbells,
    primaryMuscles: ['hamstrings', 'glutes'],
    secondaryMuscles: ['erectors', 'abs'],
  ),
  _MovementEntry(
    clipName: 'good_morning',
    label: 'Good Morning',
    pattern: 'Hinge',
    startPose: 'pose_good_morning_top',
    peakPose: 'pose_good_morning_bottom',
    defaultProp: MannequinProp.barbell,
    primaryMuscles: ['hamstrings', 'erectors'],
    secondaryMuscles: ['glutes'],
  ),
  _MovementEntry(
    clipName: 'hip_thrust',
    label: 'Barbell Hip Thrust',
    pattern: 'Hinge',
    startPose: 'pose_hip_thrust_bottom',
    peakPose: 'pose_hip_thrust_top',
    defaultProp: MannequinProp.benchBarbell,
    primaryMuscles: ['glutes'],
    secondaryMuscles: ['hamstrings', 'quads'],
  ),
  _MovementEntry(
    clipName: 'kettlebell_swing',
    label: 'Kettlebell Swing',
    pattern: 'Hinge',
    startPose: 'pose_kb_swing_bottom',
    peakPose: 'pose_kb_swing_top',
    defaultProp: MannequinProp.kettlebellTwoHand,
    primaryMuscles: ['glutes', 'hamstrings'],
    secondaryMuscles: ['erectors', 'front_delts'],
  ),
  _MovementEntry(
    clipName: 'back_extension',
    label: 'Back Extension',
    pattern: 'Hinge',
    startPose: 'pose_back_ext_bottom',
    peakPose: 'pose_back_ext_top',
    defaultProp: MannequinProp.none,
    primaryMuscles: ['erectors', 'glutes'],
    secondaryMuscles: ['hamstrings'],
  ),

  // === LUNGE ===
  _MovementEntry(
    clipName: 'lunge',
    label: 'Split Squat / Lunge',
    pattern: 'Lunge',
    startPose: 'pose_lunge_start',
    peakPose: 'pose_lunge_bottom',
    defaultProp: MannequinProp.dumbbells,
    primaryMuscles: ['quads', 'glutes'],
    secondaryMuscles: ['hamstrings', 'adductors'],
  ),
  _MovementEntry(
    clipName: 'step_up',
    label: 'Box Step-Up',
    pattern: 'Lunge',
    startPose: 'pose_step_up_start',
    peakPose: 'pose_step_up_top',
    defaultProp: MannequinProp.plyoBox,
    primaryMuscles: ['quads', 'glutes'],
    secondaryMuscles: ['calves', 'hamstrings'],
  ),

  // === PUSH H ===
  _MovementEntry(
    clipName: 'bench_press',
    label: 'Flat Bench Press',
    pattern: 'Push H',
    startPose: 'pose_bench_press_top',
    peakPose: 'pose_bench_press_bottom',
    defaultProp: MannequinProp.benchBarbell,
    primaryMuscles: ['chest'],
    secondaryMuscles: ['front_delts', 'triceps'],
  ),
  _MovementEntry(
    clipName: 'incline_bench',
    label: 'Incline Bench Press',
    pattern: 'Push H',
    startPose: 'pose_incline_press_top',
    peakPose: 'pose_incline_press_bottom',
    defaultProp: MannequinProp.inclineBarbell,
    primaryMuscles: ['chest', 'front_delts'],
    secondaryMuscles: ['triceps'],
  ),
  _MovementEntry(
    clipName: 'decline_bench',
    label: 'Decline Bench Press',
    pattern: 'Push H',
    startPose: 'pose_decline_press_top',
    peakPose: 'pose_decline_press_bottom',
    defaultProp: MannequinProp.declineBarbell,
    primaryMuscles: ['chest'],
    secondaryMuscles: ['triceps', 'front_delts'],
  ),
  _MovementEntry(
    clipName: 'pushup',
    label: 'Push-Up',
    pattern: 'Push H',
    startPose: 'pose_pushup_top',
    peakPose: 'pose_pushup_bottom',
    defaultProp: MannequinProp.none,
    primaryMuscles: ['chest'],
    secondaryMuscles: ['triceps', 'front_delts', 'abs'],
  ),
  _MovementEntry(
    clipName: 'dip',
    label: 'Parallel Bar Dip',
    pattern: 'Push H',
    startPose: 'pose_dip_top',
    peakPose: 'pose_dip_bottom',
    defaultProp: MannequinProp.dipBars,
    primaryMuscles: ['chest', 'triceps'],
    secondaryMuscles: ['front_delts'],
  ),
  _MovementEntry(
    clipName: 'chest_fly',
    label: 'DB Chest Fly',
    pattern: 'Push H',
    startPose: 'pose_chest_fly_open',
    peakPose: 'pose_chest_fly_close',
    defaultProp: MannequinProp.benchDumbbells,
    primaryMuscles: ['chest'],
    secondaryMuscles: ['front_delts'],
  ),
  _MovementEntry(
    clipName: 'standing_chest_press',
    label: 'Standing Cable Press',
    pattern: 'Push H',
    startPose: 'pose_standing_press_start',
    peakPose: 'pose_standing_press_end',
    defaultProp: MannequinProp.cableTowerRear,
    primaryMuscles: ['chest'],
    secondaryMuscles: ['front_delts', 'triceps'],
  ),

  // === PUSH V ===
  _MovementEntry(
    clipName: 'overhead_press',
    label: 'DB Overhead Press',
    pattern: 'Push V',
    startPose: 'pose_press_db_start',
    peakPose: 'pose_press_overhead',
    defaultProp: MannequinProp.dumbbells,
    primaryMuscles: ['front_delts', 'side_delts'],
    secondaryMuscles: ['triceps', 'traps'],
  ),
  _MovementEntry(
    clipName: 'barbell_press',
    label: 'BB Overhead Press',
    pattern: 'Push V',
    startPose: 'pose_press_bb_start',
    peakPose: 'pose_press_bb_overhead',
    defaultProp: MannequinProp.barbell,
    primaryMuscles: ['front_delts', 'side_delts'],
    secondaryMuscles: ['triceps', 'traps'],
  ),
  _MovementEntry(
    clipName: 'arnold_press',
    label: 'Arnold Press',
    pattern: 'Push V',
    startPose: 'pose_press_arnold_start',
    peakPose: 'pose_press_overhead',
    defaultProp: MannequinProp.dumbbells,
    primaryMuscles: ['front_delts', 'side_delts'],
    secondaryMuscles: ['triceps'],
  ),
  _MovementEntry(
    clipName: 'seated_press',
    label: 'Seated Overhead Press',
    pattern: 'Push V',
    startPose: 'pose_seated_press_start',
    peakPose: 'pose_seated_press_top',
    defaultProp: MannequinProp.seatedDumbbells,
    primaryMuscles: ['front_delts', 'side_delts'],
    secondaryMuscles: ['triceps'],
  ),
  _MovementEntry(
    clipName: 'pike_pushup',
    label: 'Pike Push-Up',
    pattern: 'Push V',
    startPose: 'pose_pike_pushup_top',
    peakPose: 'pose_pike_pushup_bottom',
    defaultProp: MannequinProp.none,
    primaryMuscles: ['front_delts', 'triceps'],
    secondaryMuscles: ['side_delts', 'traps'],
  ),

  // === PULL H ===
  _MovementEntry(
    clipName: 'row',
    label: 'DB Bent-Over Row',
    pattern: 'Pull H',
    startPose: 'pose_row_hang',
    peakPose: 'pose_row_pull',
    defaultProp: MannequinProp.dumbbells,
    primaryMuscles: ['lats', 'mid_back'],
    secondaryMuscles: ['biceps', 'rear_delts'],
  ),
  _MovementEntry(
    clipName: 'barbell_row',
    label: 'Barbell Bent-Over Row',
    pattern: 'Pull H',
    startPose: 'pose_bb_row_hang',
    peakPose: 'pose_bb_row_pull',
    defaultProp: MannequinProp.barbell,
    primaryMuscles: ['lats', 'mid_back'],
    secondaryMuscles: ['rear_delts', 'biceps', 'erectors'],
  ),
  _MovementEntry(
    clipName: 'single_arm_row',
    label: 'Single-Arm DB Row',
    pattern: 'Pull H',
    startPose: 'pose_sa_row_hang',
    peakPose: 'pose_sa_row_pull',
    defaultProp: MannequinProp.benchSingleDumbbell,
    primaryMuscles: ['lats', 'mid_back'],
    secondaryMuscles: ['biceps', 'rear_delts'],
  ),
  _MovementEntry(
    clipName: 'seated_row',
    label: 'Seated Cable Row',
    pattern: 'Pull H',
    startPose: 'pose_seated_row_start',
    peakPose: 'pose_seated_row_pull',
    defaultProp: MannequinProp.cableTower,
    primaryMuscles: ['mid_back', 'lats'],
    secondaryMuscles: ['biceps', 'rear_delts'],
  ),
  _MovementEntry(
    clipName: 'face_pull',
    label: 'Cable Face Pull',
    pattern: 'Pull H',
    startPose: 'pose_face_pull_start',
    peakPose: 'pose_face_pull_end',
    defaultProp: MannequinProp.cableTower,
    primaryMuscles: ['rear_delts', 'upper_back'],
    secondaryMuscles: ['traps'],
  ),
  _MovementEntry(
    clipName: 'reverse_fly',
    label: 'Bent-Over Reverse Fly',
    pattern: 'Pull H',
    startPose: 'pose_reverse_fly_start',
    peakPose: 'pose_reverse_fly_end',
    defaultProp: MannequinProp.dumbbells,
    primaryMuscles: ['rear_delts', 'upper_back'],
    secondaryMuscles: ['mid_back'],
  ),

  // === PULL V ===
  _MovementEntry(
    clipName: 'pullup',
    label: 'Pull-Up / Chin-Up',
    pattern: 'Pull V',
    startPose: 'pose_pullup_hang',
    peakPose: 'pose_pullup_top',
    defaultProp: MannequinProp.pullupBar,
    primaryMuscles: ['lats'],
    secondaryMuscles: ['biceps', 'mid_back', 'forearms'],
  ),
  _MovementEntry(
    clipName: 'lat_pulldown',
    label: 'Lat Pulldown',
    pattern: 'Pull V',
    startPose: 'pose_lat_pulldown_top',
    peakPose: 'pose_lat_pulldown_bottom',
    defaultProp: MannequinProp.cableLatBar,
    primaryMuscles: ['lats'],
    secondaryMuscles: ['biceps', 'mid_back'],
  ),
  _MovementEntry(
    clipName: 'pullover',
    label: 'DB Pullover',
    pattern: 'Pull V',
    startPose: 'pose_pullover_top',
    peakPose: 'pose_pullover_stretch',
    defaultProp: MannequinProp.benchDumbbells,
    primaryMuscles: ['lats', 'chest'],
    secondaryMuscles: ['triceps'],
  ),
  _MovementEntry(
    clipName: 'upright_row',
    label: 'Barbell Upright Row',
    pattern: 'Pull V',
    startPose: 'pose_upright_row_bottom',
    peakPose: 'pose_upright_row_top',
    defaultProp: MannequinProp.barbell,
    primaryMuscles: ['side_delts', 'traps'],
    secondaryMuscles: ['biceps'],
  ),

  // === ISOLATION ===
  _MovementEntry(
    clipName: 'curl',
    label: 'DB Bicep Curl',
    pattern: 'Isolation',
    startPose: 'pose_curl_bottom',
    peakPose: 'pose_curl_top',
    defaultProp: MannequinProp.dumbbells,
    primaryMuscles: ['biceps'],
    secondaryMuscles: ['forearms'],
  ),
  _MovementEntry(
    clipName: 'barbell_curl',
    label: 'BB / EZ Bar Curl',
    pattern: 'Isolation',
    startPose: 'pose_curl_bb_bottom',
    peakPose: 'pose_curl_bb_top',
    defaultProp: MannequinProp.ezBar,
    primaryMuscles: ['biceps'],
    secondaryMuscles: ['forearms'],
  ),
  _MovementEntry(
    clipName: 'triceps_pushdown',
    label: 'Cable Triceps Pushdown',
    pattern: 'Isolation',
    startPose: 'pose_triceps_pushdown_top',
    peakPose: 'pose_triceps_pushdown_bottom',
    defaultProp: MannequinProp.cableTower,
    primaryMuscles: ['triceps'],
    secondaryMuscles: ['forearms'],
  ),
  _MovementEntry(
    clipName: 'overhead_triceps',
    label: 'Overhead Triceps Ext',
    pattern: 'Isolation',
    startPose: 'pose_oh_triceps_bottom',
    peakPose: 'pose_oh_triceps_top',
    defaultProp: MannequinProp.dumbbells,
    primaryMuscles: ['triceps'],
  ),
  _MovementEntry(
    clipName: 'skullcrusher',
    label: 'EZ Bar Skullcrusher',
    pattern: 'Isolation',
    startPose: 'pose_skullcrusher_top',
    peakPose: 'pose_skullcrusher_bottom',
    defaultProp: MannequinProp.benchEzBar,
    primaryMuscles: ['triceps'],
    secondaryMuscles: ['forearms'],
  ),
  _MovementEntry(
    clipName: 'lateral_raise',
    label: 'Lateral Raise',
    pattern: 'Isolation',
    startPose: 'pose_lateral_raise_bottom',
    peakPose: 'pose_lateral_raise_top',
    defaultProp: MannequinProp.dumbbells,
    primaryMuscles: ['side_delts'],
    secondaryMuscles: ['traps'],
  ),
  _MovementEntry(
    clipName: 'front_raise',
    label: 'Front Raise',
    pattern: 'Isolation',
    startPose: 'pose_front_raise_bottom',
    peakPose: 'pose_front_raise_top',
    defaultProp: MannequinProp.dumbbells,
    primaryMuscles: ['front_delts'],
    secondaryMuscles: ['side_delts'],
  ),
  _MovementEntry(
    clipName: 'shrug',
    label: 'DB Shrug',
    pattern: 'Isolation',
    startPose: 'pose_shrug_bottom',
    peakPose: 'pose_shrug_top',
    defaultProp: MannequinProp.dumbbells,
    primaryMuscles: ['traps'],
    secondaryMuscles: ['forearms'],
  ),
  _MovementEntry(
    clipName: 'wrist_curl',
    label: 'Seated Wrist Curl',
    pattern: 'Isolation',
    startPose: 'pose_wrist_curl_bottom',
    peakPose: 'pose_wrist_curl_top',
    defaultProp: MannequinProp.seatedDumbbells,
    primaryMuscles: ['forearms'],
  ),
  _MovementEntry(
    clipName: 'leg_extension',
    label: 'Leg Extension',
    pattern: 'Isolation',
    startPose: 'pose_leg_ext_bottom',
    peakPose: 'pose_leg_ext_top',
    defaultProp: MannequinProp.seatedBench,
    primaryMuscles: ['quads'],
  ),
  _MovementEntry(
    clipName: 'leg_curl',
    label: 'Lying Leg Curl',
    pattern: 'Isolation',
    startPose: 'pose_leg_curl_start',
    peakPose: 'pose_leg_curl_peak',
    defaultProp: MannequinProp.bench,
    primaryMuscles: ['hamstrings'],
    secondaryMuscles: ['calves'],
  ),
  _MovementEntry(
    clipName: 'calf_raise',
    label: 'Standing Calf Raise',
    pattern: 'Isolation',
    startPose: 'pose_calf_raise_bottom',
    peakPose: 'pose_calf_raise_top',
    defaultProp: MannequinProp.dumbbells,
    primaryMuscles: ['calves'],
  ),
  _MovementEntry(
    clipName: 'glute_kickback',
    label: 'Glute Kickback',
    pattern: 'Isolation',
    startPose: 'pose_kickback_start',
    peakPose: 'pose_kickback_peak',
    defaultProp: MannequinProp.cableAnkle,
    primaryMuscles: ['glutes'],
    secondaryMuscles: ['hamstrings'],
  ),
  _MovementEntry(
    clipName: 'hip_abduction',
    label: 'Standing Hip Abduction',
    pattern: 'Isolation',
    startPose: 'pose_hip_abd_start',
    peakPose: 'pose_hip_abd_peak',
    defaultProp: MannequinProp.none,
    primaryMuscles: ['abductors', 'glutes'],
  ),

  // === CORE ===
  _MovementEntry(
    clipName: 'plank',
    label: 'Forearm Plank',
    pattern: 'Core',
    startPose: 'pose_plank_hold',
    peakPose: 'pose_plank_breathe',
    defaultProp: MannequinProp.none,
    primaryMuscles: ['abs'],
    secondaryMuscles: ['obliques', 'front_delts'],
  ),
  _MovementEntry(
    clipName: 'hanging_leg_raise',
    label: 'Hanging Leg Raise',
    pattern: 'Core',
    startPose: 'pose_hanging_leg_bottom',
    peakPose: 'pose_hanging_leg_top',
    defaultProp: MannequinProp.pullupBar,
    primaryMuscles: ['abs', 'hip_flexors'],
    secondaryMuscles: ['forearms'],
  ),
  _MovementEntry(
    clipName: 'crunch',
    label: 'Floor Crunch',
    pattern: 'Core',
    startPose: 'pose_crunch_bottom',
    peakPose: 'pose_crunch_top',
    defaultProp: MannequinProp.none,
    primaryMuscles: ['abs'],
    secondaryMuscles: ['obliques'],
  ),
  _MovementEntry(
    clipName: 'core_rotation',
    label: 'Cable Woodchop',
    pattern: 'Core',
    startPose: 'pose_rotation_left',
    peakPose: 'pose_rotation_right',
    defaultProp: MannequinProp.cableTower,
    primaryMuscles: ['obliques', 'abs'],
    secondaryMuscles: ['front_delts'],
  ),
  _MovementEntry(
    clipName: 'side_bend',
    label: 'DB Side Bend',
    pattern: 'Core',
    startPose: 'pose_side_bend_left',
    peakPose: 'pose_side_bend_right',
    defaultProp: MannequinProp.dumbbells,
    primaryMuscles: ['obliques'],
    secondaryMuscles: ['abs'],
  ),

  // === EXPLOSIVE ===
  _MovementEntry(
    clipName: 'clean_snatch',
    label: 'Power Clean',
    pattern: 'Explosive',
    startPose: 'pose_clean_start',
    peakPose: 'pose_clean_catch',
    defaultProp: MannequinProp.barbell,
    primaryMuscles: ['glutes', 'quads', 'traps'],
    secondaryMuscles: ['hamstrings', 'front_delts'],
  ),
  _MovementEntry(
    clipName: 'box_jump',
    label: 'Box Jump',
    pattern: 'Explosive',
    startPose: 'pose_box_jump_load',
    peakPose: 'pose_box_jump_land',
    defaultProp: MannequinProp.plyoBox,
    primaryMuscles: ['quads', 'glutes', 'calves'],
    secondaryMuscles: ['hamstrings'],
  ),
  _MovementEntry(
    clipName: 'med_ball_slam',
    label: 'Med Ball Slam',
    pattern: 'Explosive',
    startPose: 'pose_slam_top',
    peakPose: 'pose_slam_bottom',
    defaultProp: MannequinProp.medBall,
    primaryMuscles: ['abs', 'lats'],
    secondaryMuscles: ['front_delts', 'quads'],
  ),

  // === CARRY ===
  _MovementEntry(
    clipName: 'farmers_carry',
    label: "Farmer's Carry",
    pattern: 'Carry',
    startPose: 'pose_carry_step_l',
    peakPose: 'pose_carry_step_r',
    defaultProp: MannequinProp.dumbbells,
    primaryMuscles: ['forearms', 'traps'],
    secondaryMuscles: ['abs', 'glutes'],
  ),
  _MovementEntry(
    clipName: 'sled_push',
    label: 'Prowler Sled Push',
    pattern: 'Carry',
    startPose: 'pose_sled_step_l',
    peakPose: 'pose_sled_step_r',
    defaultProp: MannequinProp.sled,
    primaryMuscles: ['quads', 'glutes', 'calves'],
    secondaryMuscles: ['abs'],
  ),
  _MovementEntry(
    clipName: 'bear_crawl',
    label: 'Bear Crawl',
    pattern: 'Carry',
    startPose: 'pose_crawl_a',
    peakPose: 'pose_crawl_b',
    defaultProp: MannequinProp.none,
    primaryMuscles: ['abs', 'front_delts', 'quads'],
    secondaryMuscles: ['triceps'],
  ),

  // === MOBILITY ===
  _MovementEntry(
    clipName: 'forward_fold',
    label: 'Forward Fold',
    pattern: 'Mobility',
    startPose: 'pose_fold_top',
    peakPose: 'pose_fold_bottom',
    defaultProp: MannequinProp.none,
    primaryMuscles: ['hamstrings'],
    secondaryMuscles: ['erectors', 'calves'],
  ),
  _MovementEntry(
    clipName: 'cobra_dog',
    label: 'Cobra ↔ Downward Dog',
    pattern: 'Mobility',
    startPose: 'pose_cobra_pose',
    peakPose: 'pose_downdog_pose',
    defaultProp: MannequinProp.none,
    primaryMuscles: ['erectors', 'abs'],
    secondaryMuscles: ['hamstrings', 'front_delts'],
  ),
  _MovementEntry(
    clipName: 'warrior_lunge',
    label: 'Warrior Hip Opener',
    pattern: 'Mobility',
    startPose: 'pose_warrior_start',
    peakPose: 'pose_warrior_deep',
    defaultProp: MannequinProp.none,
    primaryMuscles: ['hip_flexors', 'quads'],
    secondaryMuscles: ['glutes'],
  ),

  // === CARDIO ===
  _MovementEntry(
    clipName: 'run_walk',
    label: 'Run / Jog Stride',
    pattern: 'Cardio',
    startPose: 'pose_run_stride_a',
    peakPose: 'pose_run_stride_b',
    defaultProp: MannequinProp.none,
    primaryMuscles: ['quads', 'hamstrings', 'calves'],
    secondaryMuscles: ['glutes'],
  ),
  _MovementEntry(
    clipName: 'cycle',
    label: 'Cycling Cadence',
    pattern: 'Cardio',
    startPose: 'pose_cycle_a',
    peakPose: 'pose_cycle_b',
    defaultProp: MannequinProp.none,
    primaryMuscles: ['quads', 'glutes'],
    secondaryMuscles: ['calves', 'hamstrings'],
  ),
  _MovementEntry(
    clipName: 'rower',
    label: 'Rowing Ergometer',
    pattern: 'Cardio',
    startPose: 'pose_rower_catch',
    peakPose: 'pose_rower_finish',
    defaultProp: MannequinProp.none,
    primaryMuscles: ['lats', 'quads', 'mid_back'],
    secondaryMuscles: ['biceps', 'hamstrings'],
  ),
  _MovementEntry(
    clipName: 'boxing',
    label: 'Shadow Boxing',
    pattern: 'Cardio',
    startPose: 'pose_boxing_guard',
    peakPose: 'pose_boxing_punch',
    defaultProp: MannequinProp.none,
    primaryMuscles: ['front_delts', 'triceps', 'obliques'],
    secondaryMuscles: ['chest', 'abs'],
  ),
];

/// HD 3D Pose & Clip Lab powered by the Z-Anatomy Filament mannequin.
/// Organized by Movement Pattern with automatic prop pairing, instant
/// Loop / Start / Peak switching, and Prev/Next QA stepping.
class AnimationPrototypeScreen extends StatefulWidget {
  const AnimationPrototypeScreen({
    super.key,
    this.viewerBuilder,
  });

  /// Optional override used by widget tests to stub out the native GPU view.
  final Widget Function(
    BuildContext context,
    String activeClip,
    List<String> primaryMuscles,
    List<String> secondaryMuscles,
    bool playing,
  )? viewerBuilder;

  @override
  State<AnimationPrototypeScreen> createState() =>
      _AnimationPrototypeScreenState();
}

class _AnimationPrototypeScreenState extends State<AnimationPrototypeScreen> {
  String _selectedPattern = 'Squat';
  _MovementEntry _activeMovement = _kMovements.first;
  MannequinProp _selectedProp = _kMovements.first.defaultProp;
  bool _playing = true;
  bool _showMuscles = true;
  List<String> _loadedAnimations = const [];

  List<_MovementEntry> get _filteredMovements {
    if (_selectedPattern == 'All') return _kMovements;
    return _kMovements.where((m) => m.pattern == _selectedPattern).toList();
  }

  String get _activeAnimation => _activeMovement.clipName;

  bool _isBaked(String clipName) =>
      _loadedAnimations.isEmpty || _loadedAnimations.contains(clipName);

  void _selectMovement(_MovementEntry entry) {
    setState(() {
      _activeMovement = entry;
      _selectedProp = entry.defaultProp;
      _playing = true;
    });
  }

  void _stepMovement(int delta) {
    final list = _filteredMovements;
    if (list.isEmpty) return;
    final idx = list.indexWhere((m) => m.clipName == _activeMovement.clipName);
    final nextIdx = idx < 0
        ? 0
        : (idx + delta + list.length) % list.length;
    _selectMovement(list[nextIdx]);
  }

  Widget _buildViewport(BuildContext context, double height) {
    final entry = _activeMovement;
    final animName = _activeAnimation;
    final primary = _showMuscles ? entry.primaryMuscles : const <String>[];
    final secondary = _showMuscles ? entry.secondaryMuscles : const <String>[];
    final playing = _playing;
    final baked = _isBaked(animName);
    final filtered = _filteredMovements;
    final posIdx = filtered.indexWhere((m) => m.clipName == entry.clipName);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (widget.viewerBuilder != null)
          widget.viewerBuilder!(
            context,
            animName,
            primary,
            secondary,
            playing,
          )
        else
          GpuMannequinViewer(
            primaryMuscles: primary,
            secondaryMuscles: secondary,
            clipOverride: animName,
            playingOverride: playing,
            prop: _selectedProp,
            showHeader: false,
            showLegend: true,
            height: height,
            onAnimationsLoaded: (names) {
              if (!mounted) return;
              setState(() => _loadedAnimations = names);
            },
          ),
        const SizedBox(height: 10),
        Card(
          margin: EdgeInsets.zero,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    IconButton.filledTonal(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Previous movement',
                      icon: const Icon(Icons.chevron_left, size: 18),
                      onPressed: () => _stepMovement(-1),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${entry.pattern} · ${entry.label}',
                            style: Theme.of(context)
                                .textTheme
                                .titleSmall
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            baked
                                ? '${posIdx >= 0 ? '${posIdx + 1}/${filtered.length} · ' : ''}$animName · Prop: ${_selectedProp.label}'
                                : '$animName (run run_props.sh && run_zanatomy.sh to bake)',
                            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                  color: baked
                                      ? Theme.of(context)
                                          .colorScheme
                                          .onSurfaceVariant
                                      : Theme.of(context).colorScheme.error,
                                ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filledTonal(
                      visualDensity: VisualDensity.compact,
                      tooltip: 'Next movement',
                      icon: const Icon(Icons.chevron_right, size: 18),
                      onPressed: () => _stepMovement(1),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    FilledButton.tonalIcon(
                      style: FilledButton.styleFrom(
                        visualDensity: VisualDensity.compact,
                      ),
                      onPressed: () => setState(() => _playing = !_playing),
                      icon: Icon(
                        _playing ? Icons.pause : Icons.play_arrow,
                        size: 16,
                      ),
                      label: Text(_playing ? 'Pause' : 'Play'),
                    ),
                    FilterChip(
                      visualDensity: VisualDensity.compact,
                      label: const Text('Muscles'),
                      selected: _showMuscles,
                      onSelected: (v) => setState(() => _showMuscles = v),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCatalogPanel(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final filtered = _filteredMovements;
    final grouped = <String, List<_MovementEntry>>{};
    for (final m in filtered) {
      grouped.putIfAbsent(m.pattern, () => []).add(m);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'MOVEMENT PATTERN (${_kMovements.length} FORMS)',
          style: Theme.of(context).textTheme.labelSmall?.copyWith(
                color: scheme.primary,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.7,
              ),
        ),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final pat in _kPatterns)
              ChoiceChip(
                visualDensity: VisualDensity.compact,
                materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                label: Text(pat, style: const TextStyle(fontSize: 12)),
                selected: _selectedPattern == pat,
                onSelected: (_) {
                  setState(() {
                    _selectedPattern = pat;
                    final next = _filteredMovements;
                    if (next.isNotEmpty &&
                        !next.any((m) => m.clipName == _activeMovement.clipName)) {
                      _activeMovement = next.first;
                      _selectedProp = next.first.defaultProp;
                      _playing = true;
                    }
                  });
                },
              ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Text(
              'PROP OVERRIDE:',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                  ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: InputDecorator(
                decoration: const InputDecoration(
                  isDense: true,
                  contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                  border: OutlineInputBorder(),
                ),
                child: DropdownButtonHideUnderline(
                  child: DropdownButton<MannequinProp>(
                    value: _selectedProp,
                    isDense: true,
                    isExpanded: true,
                    items: [
                      for (final p in MannequinProp.values)
                        DropdownMenuItem(
                          value: p,
                          child: Text(p.label, style: const TextStyle(fontSize: 13)),
                        ),
                    ],
                    onChanged: (p) {
                      if (p != null) setState(() => _selectedProp = p);
                    },
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        for (final group in grouped.entries) ...[
          Padding(
            padding: const EdgeInsets.only(bottom: 6, top: 4),
            child: Text(
              '${group.key.toUpperCase()} (${group.value.length})',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: scheme.primary,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.7,
                  ),
            ),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final item in group.value)
                ChoiceChip(
                  label: Text(item.label),
                  selected: _activeMovement.clipName == item.clipName,
                  onSelected: (_) => _selectMovement(item),
                ),
            ],
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 820;

    return Scaffold(
      appBar: AppBar(
        title: const Text('HD 3D Pose & Clip Lab'),
      ),
      body: isWide
          ? Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    flex: 6,
                    child: SingleChildScrollView(
                      child: _buildViewport(context, 440),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    flex: 5,
                    child: SingleChildScrollView(
                      child: _buildCatalogPanel(context),
                    ),
                  ),
                ],
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _buildViewport(context, 310),
                const SizedBox(height: 16),
                _buildCatalogPanel(context),
              ],
            ),
    );
  }
}
