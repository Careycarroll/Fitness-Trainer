import 'dart:math' as math;

/// Lightweight 3D vector for pure-Dart isometric rig math.
/// World convention: `+x` = lifter's right, `+y` = up (floor at `y = 0`),
/// `+z` = forward (direction lifter faces).
class Vec3 {
  const Vec3(this.x, this.y, this.z);

  final double x;
  final double y;
  final double z;

  Vec3 operator +(Vec3 o) => Vec3(x + o.x, y + o.y, z + o.z);
  Vec3 operator -(Vec3 o) => Vec3(x - o.x, y - o.y, z - o.z);
  Vec3 operator *(double s) => Vec3(x * s, y * s, z * s);

  double get length => math.sqrt(x * x + y * y + z * z);

  bool get isFinite => x.isFinite && y.isFinite && z.isFinite;

  Vec3 normalized() {
    final l = length;
    return l > 1e-6 ? Vec3(x / l, y / l, z / l) : const Vec3(0, 1, 0);
  }

  double dot(Vec3 o) => x * o.x + y * o.y + z * o.z;

  Vec3 cross(Vec3 o) => Vec3(
        y * o.z - z * o.y,
        z * o.x - x * o.z,
        x * o.y - y * o.x,
      );

  static Vec3 lerp(Vec3 a, Vec3 b, double t) => Vec3(
        a.x + (b.x - a.x) * t,
        a.y + (b.y - a.y) * t,
        a.z + (b.z - a.z) * t,
      );

  @override
  bool operator ==(Object other) =>
      other is Vec3 && other.x == x && other.y == y && other.z == z;

  @override
  int get hashCode => Object.hash(x, y, z);
}

/// Analytical 3D 2-bone inverse kinematics solver (law of cosines).
///
/// [pole] is a world-space point indicating the direction the middle joint
/// (knee or elbow) should bend toward.
Vec3 solveTwoBoneIk3d({
  required Vec3 root,
  required Vec3 target,
  required double len1,
  required double len2,
  required Vec3 pole,
}) {
  final diff = target - root;
  final rawDist = diff.length;
  final minDist = (len1 - len2).abs() + 0.002;
  final maxDist = (len1 + len2) - 0.002;
  final dist = rawDist.clamp(minDist, maxDist);
  final dir = rawDist > 1e-6 ? diff * (1.0 / rawDist) : const Vec3(0, -1, 0);

  final toPole = pole - root;
  var bend = toPole - dir * toPole.dot(dir);
  if (bend.length < 1e-5) {
    final fallback =
        dir.y.abs() < 0.9 ? const Vec3(0, 1, 0) : const Vec3(0, 0, 1);
    bend = dir.cross(fallback);
  }
  final bendAxis = bend.normalized();

  final cosAngle =
      ((len1 * len1 + dist * dist - len2 * len2) / (2.0 * len1 * dist))
          .clamp(-1.0, 1.0);
  final along = len1 * cosAngle;
  final perp = len1 * math.sqrt(math.max(0.0, 1.0 - cosAngle * cosAngle));
  return root + dir * along + bendAxis * perp;
}

enum IsoMeshDetail {
  low('~600 tris'),
  medium('~1,200 tris'),
  high('~2,400 tris');

  const IsoMeshDetail(this.label);
  final String label;
}

enum IsoShadingMode {
  flat('Flat'),
  smooth('Smooth');

  const IsoShadingMode(this.label);
  final String label;
}

enum IsoPropType {
  none,
  barbellHands,
  barbellBack,
  barbellFrontRack,
  dumbbellsBoth,
  dumbbellRightOnly,
  kettlebellBothHands,
  kettlebellRightOnly,
  flatBenchBarbell,
  inclineBenchBarbell,
  declineBenchBarbell,
  flatBenchDumbbells,
  inclineBenchDumbbells,
  declineBenchDumbbells,
  seatedBenchDumbbells,
  seatedBenchBarbell,
  seatedBenchNone,
  hipThrustBenchBarbell,
  pullupBar,
  dipBars,
  cableHigh,
  cableMid,
  cableLow,
  plyoBox,
  sled,
  medBall,
}

/// Declarative 3D pose targets for both sides of the body.
class IsoPose3d {
  const IsoPose3d({
    required this.pelvis,
    required this.torsoPitchDeg,
    this.torsoYawDeg = 0.0,
    this.torsoRollDeg = 0.0,
    required this.leftAnkle,
    required this.rightAnkle,
    required this.leftHand,
    required this.rightHand,
    required this.leftKneePole,
    required this.rightKneePole,
    required this.leftElbowPole,
    required this.rightElbowPole,
  });

  final Vec3 pelvis;

  /// Forward lean in degrees (`0` = upright, `+75` = deep hinge forward,
  /// `+90` = prone plank, `-50` = reclined on incline bench, `-90` = supine).
  final double torsoPitchDeg;

  /// Axial torso twist in degrees (`+` = twist right, `-` = twist left).
  final double torsoYawDeg;

  /// Lateral torso tilt in degrees (`+` = tilt right, `-` = tilt left).
  final double torsoRollDeg;

  final Vec3 leftAnkle;
  final Vec3 rightAnkle;
  final Vec3 leftHand;
  final Vec3 rightHand;
  final Vec3 leftKneePole;
  final Vec3 rightKneePole;
  final Vec3 leftElbowPole;
  final Vec3 rightElbowPole;

  bool get isFinite =>
      pelvis.isFinite &&
      torsoPitchDeg.isFinite &&
      torsoYawDeg.isFinite &&
      torsoRollDeg.isFinite &&
      leftAnkle.isFinite &&
      rightAnkle.isFinite &&
      leftHand.isFinite &&
      rightHand.isFinite &&
      leftKneePole.isFinite &&
      rightKneePole.isFinite &&
      leftElbowPole.isFinite &&
      rightElbowPole.isFinite;

  static IsoPose3d lerp(IsoPose3d a, IsoPose3d b, double t) => IsoPose3d(
        pelvis: Vec3.lerp(a.pelvis, b.pelvis, t),
        torsoPitchDeg:
            a.torsoPitchDeg + (b.torsoPitchDeg - a.torsoPitchDeg) * t,
        torsoYawDeg: a.torsoYawDeg + (b.torsoYawDeg - a.torsoYawDeg) * t,
        torsoRollDeg: a.torsoRollDeg + (b.torsoRollDeg - a.torsoRollDeg) * t,
        leftAnkle: Vec3.lerp(a.leftAnkle, b.leftAnkle, t),
        rightAnkle: Vec3.lerp(a.rightAnkle, b.rightAnkle, t),
        leftHand: Vec3.lerp(a.leftHand, b.leftHand, t),
        rightHand: Vec3.lerp(a.rightHand, b.rightHand, t),
        leftKneePole: Vec3.lerp(a.leftKneePole, b.leftKneePole, t),
        rightKneePole: Vec3.lerp(a.rightKneePole, b.rightKneePole, t),
        leftElbowPole: Vec3.lerp(a.leftElbowPole, b.leftElbowPole, t),
        rightElbowPole: Vec3.lerp(a.rightElbowPole, b.rightElbowPole, t),
      );
}

/// Complete 3D exercise animation specification rendered by [paintLowPolyIsoMannequin].
class IsoExerciseSpec {
  const IsoExerciseSpec({
    required this.id,
    required this.templateId,
    required this.name,
    required this.subtitle,
    required this.patternLabel,
    required this.prop,
    required this.startPose,
    required this.peakPose,
    required this.concentricFirst,
    this.primaryMuscles = const {},
    this.secondaryMuscles = const {},
    this.activeSegments = const {},
    this.cueSummary = '',
    this.defaultYawDeg = 36.0,
    this.defaultPitchDeg = 16.0,
    this.isCyclic = false,
    this.isIsometric = false,
  });

  final String id;
  final String templateId;
  final String name;
  final String subtitle;
  final String patternLabel;
  final IsoPropType prop;
  final IsoPose3d startPose;
  final IsoPose3d peakPose;
  final bool concentricFirst;

  /// Canonical catalog muscle tokens (22 tokens from `exercises.seed.json`).
  final Set<String> primaryMuscles;
  final Set<String> secondaryMuscles;

  /// Legacy coarse segment overrides (used by prototype specs when canonical
  /// muscle tokens are not provided).
  final Set<String> activeSegments;
  final String cueSummary;
  final double defaultYawDeg;
  final double defaultPitchDeg;

  /// `true` for continuous gait/cycling/rowing/jumping loops (smooth sine cycle).
  final bool isCyclic;

  /// `true` for static holds (plank, dead hang, yoga hold) with subtle breathing pulse.
  final bool isIsometric;

  IsoExerciseSpec copyWith({
    String? id,
    String? templateId,
    String? name,
    String? subtitle,
    String? patternLabel,
    IsoPropType? prop,
    IsoPose3d? startPose,
    IsoPose3d? peakPose,
    bool? concentricFirst,
    Set<String>? primaryMuscles,
    Set<String>? secondaryMuscles,
    Set<String>? activeSegments,
    String? cueSummary,
    double? defaultYawDeg,
    double? defaultPitchDeg,
    bool? isCyclic,
    bool? isIsometric,
  }) {
    return IsoExerciseSpec(
      id: id ?? this.id,
      templateId: templateId ?? this.templateId,
      name: name ?? this.name,
      subtitle: subtitle ?? this.subtitle,
      patternLabel: patternLabel ?? this.patternLabel,
      prop: prop ?? this.prop,
      startPose: startPose ?? this.startPose,
      peakPose: peakPose ?? this.peakPose,
      concentricFirst: concentricFirst ?? this.concentricFirst,
      primaryMuscles: primaryMuscles ?? this.primaryMuscles,
      secondaryMuscles: secondaryMuscles ?? this.secondaryMuscles,
      activeSegments: activeSegments ?? this.activeSegments,
      cueSummary: cueSummary ?? this.cueSummary,
      defaultYawDeg: defaultYawDeg ?? this.defaultYawDeg,
      defaultPitchDeg: defaultPitchDeg ?? this.defaultPitchDeg,
      isCyclic: isCyclic ?? this.isCyclic,
      isIsometric: isIsometric ?? this.isIsometric,
    );
  }
}

class SolvedIsoSkeleton {
  const SolvedIsoSkeleton({
    required this.pelvis,
    required this.leftHip,
    required this.rightHip,
    required this.leftKnee,
    required this.rightKnee,
    required this.leftAnkle,
    required this.rightAnkle,
    required this.chest,
    required this.leftShoulder,
    required this.rightShoulder,
    required this.head,
    required this.leftElbow,
    required this.rightElbow,
    required this.leftHand,
    required this.rightHand,
  });

  final Vec3 pelvis;
  final Vec3 leftHip;
  final Vec3 rightHip;
  final Vec3 leftKnee;
  final Vec3 rightKnee;
  final Vec3 leftAnkle;
  final Vec3 rightAnkle;
  final Vec3 chest;
  final Vec3 leftShoulder;
  final Vec3 rightShoulder;
  final Vec3 head;
  final Vec3 leftElbow;
  final Vec3 rightElbow;
  final Vec3 leftHand;
  final Vec3 rightHand;

  bool get isFinite =>
      pelvis.isFinite &&
      leftHip.isFinite &&
      rightHip.isFinite &&
      leftKnee.isFinite &&
      rightKnee.isFinite &&
      leftAnkle.isFinite &&
      rightAnkle.isFinite &&
      chest.isFinite &&
      leftShoulder.isFinite &&
      rightShoulder.isFinite &&
      head.isFinite &&
      leftElbow.isFinite &&
      rightElbow.isFinite &&
      leftHand.isFinite &&
      rightHand.isFinite;
}

SolvedIsoSkeleton solveIsoSkeleton(IsoPose3d pose) {
  const thighLen = 0.46;
  const shinLen = 0.45;
  const torsoLen = 0.54;
  const headDist = 0.19;
  const upperArmLen = 0.31;
  const forearmLen = 0.29;
  const hipHalfWidth = 0.115;
  const shoulderHalfWidth = 0.195;

  final pitchRad = pose.torsoPitchDeg * math.pi / 180.0;
  final yawRad = pose.torsoYawDeg * math.pi / 180.0;
  final rollRad = pose.torsoRollDeg * math.pi / 180.0;

  // Spine axis tilted forward by pitchRad and laterally by rollRad
  final spineDir = Vec3(
    math.sin(rollRad),
    math.cos(pitchRad) * math.cos(rollRad),
    math.sin(pitchRad) * math.cos(rollRad),
  ).normalized();
  final chest = pose.pelvis + spineDir * torsoLen;
  final head = chest + spineDir * headDist;

  // Shoulder lateral axis rotated by yawRad and tilted by rollRad
  final rawRight = Vec3(
    math.cos(yawRad) * math.cos(rollRad),
    -math.sin(rollRad),
    -math.sin(yawRad) * math.cos(rollRad),
  );
  // Orthogonalize against spineDir for clean twist even when supine/prone
  var shoulderRight = rawRight - spineDir * rawRight.dot(spineDir);
  if (shoulderRight.length < 1e-4) {
    shoulderRight = const Vec3(1, 0, 0);
  } else {
    shoulderRight = shoulderRight.normalized();
  }

  final leftHip = pose.pelvis - shoulderRight * hipHalfWidth;
  final rightHip = pose.pelvis + shoulderRight * hipHalfWidth;
  final leftShoulder = chest - shoulderRight * shoulderHalfWidth;
  final rightShoulder = chest + shoulderRight * shoulderHalfWidth;

  final leftKnee = solveTwoBoneIk3d(
    root: leftHip,
    target: pose.leftAnkle,
    len1: thighLen,
    len2: shinLen,
    pole: pose.leftKneePole,
  );
  final rightKnee = solveTwoBoneIk3d(
    root: rightHip,
    target: pose.rightAnkle,
    len1: thighLen,
    len2: shinLen,
    pole: pose.rightKneePole,
  );
  final leftElbow = solveTwoBoneIk3d(
    root: leftShoulder,
    target: pose.leftHand,
    len1: upperArmLen,
    len2: forearmLen,
    pole: pose.leftElbowPole,
  );
  final rightElbow = solveTwoBoneIk3d(
    root: rightShoulder,
    target: pose.rightHand,
    len1: upperArmLen,
    len2: forearmLen,
    pole: pose.rightElbowPole,
  );

  return SolvedIsoSkeleton(
    pelvis: pose.pelvis,
    leftHip: leftHip,
    rightHip: rightHip,
    leftKnee: leftKnee,
    rightKnee: rightKnee,
    leftAnkle: pose.leftAnkle,
    rightAnkle: pose.rightAnkle,
    chest: chest,
    leftShoulder: leftShoulder,
    rightShoulder: rightShoulder,
    head: head,
    leftElbow: leftElbow,
    rightElbow: rightElbow,
    leftHand: pose.leftHand,
    rightHand: pose.rightHand,
  );
}

/// Evaluates muscle activation weight (`0.0` = inactive, `0.42` = secondary,
/// `1.0` = primary) for a specific anatomical mesh region, supporting all 22
/// canonical muscle tokens from `exercises.seed.json`.
double resolveAnatomicalActivation({
  required IsoExerciseSpec spec,
  required String region,
  double? fwdDot,
  double? sideDot,
}) {
  // 1. Canonical 22-muscle resolution when populated
  if (spec.primaryMuscles.isNotEmpty || spec.secondaryMuscles.isNotEmpty) {
    final matchingTokens = _tokensForRegion(
      region,
      fwdDot: fwdDot,
      sideDot: sideDot,
    );
    var best = 0.0;
    for (final token in matchingTokens) {
      if (spec.primaryMuscles.contains(token)) return 1.0;
      if (spec.secondaryMuscles.contains(token) && best < 0.44) {
        best = 0.44;
      }
    }
    return best;
  }

  // 2. Fallback for legacy prototype specs using coarse activeSegments
  if (spec.activeSegments.contains(region)) return 1.0;
  if (region.startsWith('torso') && fwdDot != null) {
    if (fwdDot > 0.15 && spec.activeSegments.contains('torso_front')) {
      return 1.0;
    }
    if (fwdDot < -0.15 && spec.activeSegments.contains('torso_back')) {
      return 1.0;
    }
  }
  if ((region == 'thigh_left' || region == 'thigh_right') &&
      spec.activeSegments.contains('thighs')) {
    return 1.0;
  }
  if ((region == 'shin_left' || region == 'shin_right') &&
      spec.activeSegments.contains('shins')) {
    return 1.0;
  }
  if ((region == 'upper_arm_left' ||
          region == 'forearm_left' ||
          region == 'shoulder_left') &&
      (spec.activeSegments.contains('upper_arms') ||
          spec.activeSegments.contains('left_arm'))) {
    return 1.0;
  }
  if ((region == 'upper_arm_right' ||
          region == 'forearm_right' ||
          region == 'shoulder_right') &&
      (spec.activeSegments.contains('upper_arms') ||
          spec.activeSegments.contains('right_arm'))) {
    return 1.0;
  }
  return 0.0;
}

List<String> _tokensForRegion(
  String region, {
  double? fwdDot,
  double? sideDot,
}) {
  final f = fwdDot ?? 0.0;
  final s = (sideDot ?? 0.0).abs();

  switch (region) {
    case 'glutes':
      if (f > 0.25) return const ['hip_flexors', 'abs'];
      if (s > 0.65) return const ['abductors', 'glutes'];
      return const ['glutes'];
    case 'torso_lower':
      if (f > 0.20) return const ['abs'];
      if (s > 0.60) return const ['obliques'];
      return const ['erectors'];
    case 'torso_mid':
      if (f > 0.20) return const ['abs', 'chest'];
      if (s > 0.58) return const ['lats', 'obliques'];
      return const ['mid_back', 'lats', 'erectors'];
    case 'torso_upper':
      if (f > 0.18) return const ['chest'];
      if (s > 0.62) return const ['lats'];
      return const ['upper_back', 'mid_back', 'lats', 'traps'];
    case 'torso_traps':
      if (f > 0.30) return const ['chest', 'front_delts'];
      return const ['traps', 'upper_back'];
    case 'neck':
      return const ['neck', 'traps'];
    case 'shoulder_left':
    case 'shoulder_right':
      if (f > 0.32) return const ['front_delts', 'side_delts'];
      if (f < -0.32) return const ['rear_delts', 'side_delts'];
      return const ['side_delts', 'front_delts', 'rear_delts'];
    case 'upper_arm_left':
    case 'upper_arm_right':
      if (f > 0.15) return const ['biceps'];
      if (f < -0.15) return const ['triceps'];
      return const ['biceps', 'triceps'];
    case 'forearm_left':
    case 'forearm_right':
      return const ['forearms'];
    case 'thigh_left':
    case 'thigh_right':
      if (f > 0.20) return const ['quads', 'hip_flexors'];
      if (f < -0.20) return const ['hamstrings'];
      // Medial/lateral thigh sides
      if (sideDot != null) {
        final isInner = (region == 'thigh_left' && sideDot > 0.45) ||
            (region == 'thigh_right' && sideDot < -0.45);
        if (isInner) return const ['adductors', 'quads'];
        return const ['abductors', 'quads', 'hamstrings'];
      }
      return const ['quads', 'hamstrings'];
    case 'shin_left':
    case 'shin_right':
      return const ['calves'];
    default:
      return const [];
  }
}
