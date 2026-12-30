import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'exercise_3d_templates.dart';
import 'iso_math.dart';
import 'isometric_mesh_renderer.dart';

export 'iso_math.dart';
export 'isometric_mesh_renderer.dart'
    show IsoMeshDetail, IsoShadingMode, paintLowPolyIsoMannequin;

/// Curated 7-lift showcase specs used in the Exercise Animation Lab's
/// Detail & Shading and 3D Lift Compare tabs.
final List<IsoExerciseSpec> kIsoExerciseSpecs = [
  Exercise3dTemplates.byId['hinge_conventional_deadlift']!.copyWith(
    id: 'conventional-deadlift',
    primaryMuscles: const {'glutes', 'hamstrings', 'erectors'},
    secondaryMuscles: const {'quads', 'traps', 'forearms'},
    cueSummary:
        'Hip-width stance with hands just outside shins; drive legs into the floor, then lock hips through.',
  ),
  Exercise3dTemplates.byId['hinge_sumo_deadlift']!.copyWith(
    id: 'sumo-deadlift',
    primaryMuscles: const {'glutes', 'quads', 'adductors'},
    secondaryMuscles: const {'hamstrings', 'erectors'},
    cueSummary:
        'Wide stance with knees driven out over toes and narrow grip inside thighs—clearly distinct from Conventional in 3/4 view.',
  ),
  Exercise3dTemplates.byId['hinge_rdl']!.copyWith(
    id: 'romanian-deadlift',
    primaryMuscles: const {'hamstrings', 'glutes'},
    secondaryMuscles: const {'erectors', 'forearms'},
    cueSummary:
        'Start standing tall; push hips far back with shins nearly vertical and reverse at mid-shin.',
  ),
  Exercise3dTemplates.byId['squat_back']!.copyWith(
    id: 'barbell-back-squat',
    primaryMuscles: const {'quads', 'glutes'},
    secondaryMuscles: const {'hamstrings', 'erectors', 'abs'},
    cueSummary:
        'Sit between the heels as knees track slightly outward over toes; drive straight up.',
  ),
  Exercise3dTemplates.byId['iso_lateral_raise']!.copyWith(
    id: 'dumbbell-lateral-raise',
    primaryMuscles: const {'side_delts'},
    secondaryMuscles: const {'front_delts', 'traps'},
    cueSummary:
        'In isometric 3/4 view, the 30° scapular-plane sweep and soft elbow bend are unmistakable.',
  ),
  Exercise3dTemplates.byId['push_h_incline_bench']!.copyWith(
    id: 'incline-db-press',
    name: 'Incline Dumbbell Press',
    primaryMuscles: const {'chest', 'front_delts'},
    secondaryMuscles: const {'triceps'},
    cueSummary:
        '3D elbow pole vectors show the 45° tuck off the torso as dumbbells lower wide and converge slightly at lockout.',
  ),
  Exercise3dTemplates.byId['pull_h_single_arm_row']!.copyWith(
    id: 'single-arm-db-row',
    primaryMuscles: const {'lats', 'mid_back'},
    secondaryMuscles: const {'biceps', 'rear_delts'},
    cueSummary:
        'Left hand braced on front thigh, right arm rowing back toward the hip with a subtle anti-rotation torso line.',
  ),
];

/// Interactive 3D Isometric IK exercise loop with drag-to-orbit camera,
/// depth-sorted ~1,200-tri smooth Gouraud mesh, floor grid, and muscle glow.
class IsometricLoopExercisePreview extends StatefulWidget {
  const IsometricLoopExercisePreview({
    super.key,
    required this.spec,
    this.detail = IsoMeshDetail.medium,
    this.shadingMode = IsoShadingMode.smooth,
    this.paused = false,
    this.speedMultiplier = 1.0,
    this.height = 240,
    this.showCameraPresets = true,
    this.yawDeg,
    this.onYawChanged,
  });

  final IsoExerciseSpec spec;
  final IsoMeshDetail detail;
  final IsoShadingMode shadingMode;
  final bool paused;
  final double speedMultiplier;
  final double height;
  final bool showCameraPresets;
  final double? yawDeg;
  final ValueChanged<double>? onYawChanged;

  @override
  State<IsometricLoopExercisePreview> createState() =>
      _IsometricLoopExercisePreviewState();
}

class _IsometricLoopExercisePreviewState
    extends State<IsometricLoopExercisePreview>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late double _yawDeg;
  late double _pitchDeg;

  double get _effectiveYaw => widget.yawDeg ?? _yawDeg;

  void _setYaw(double next) {
    final wrapped = next % 360.0;
    if (widget.onYawChanged != null) {
      widget.onYawChanged!(wrapped);
    } else {
      setState(() => _yawDeg = wrapped);
    }
  }

  Duration _cycleDuration() {
    final baseMs = widget.spec.isCyclic ? 1400 : 3600;
    final clamped = widget.speedMultiplier.clamp(0.4, 2.0);
    return Duration(milliseconds: (baseMs / clamped).round());
  }

  @override
  void initState() {
    super.initState();
    _yawDeg = widget.yawDeg ?? widget.spec.defaultYawDeg;
    _pitchDeg = widget.spec.defaultPitchDeg;
    _controller = AnimationController(vsync: this, duration: _cycleDuration());
    if (!widget.paused) {
      _controller.repeat();
    }
  }

  @override
  void didUpdateWidget(covariant IsometricLoopExercisePreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.spec.id != widget.spec.id && widget.yawDeg == null) {
      _yawDeg = widget.spec.defaultYawDeg;
      _pitchDeg = widget.spec.defaultPitchDeg;
    }
    if (oldWidget.speedMultiplier != widget.speedMultiplier ||
        oldWidget.spec.isCyclic != widget.spec.isCyclic) {
      final wasRunning = _controller.isAnimating;
      _controller.duration = _cycleDuration();
      if (wasRunning && !widget.paused) {
        _controller.repeat();
      }
    }
    if (oldWidget.paused != widget.paused) {
      if (widget.paused) {
        _controller.stop();
      } else {
        _controller.repeat();
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  ({double poseT, String phase, double glow}) _evaluateTempo(double v) {
    if (widget.spec.isIsometric) {
      final t = 0.5 - 0.5 * math.cos(v * math.pi * 2.0);
      return (poseT: t, phase: 'HOLD', glow: 0.55 + 0.30 * t);
    }
    if (widget.spec.isCyclic) {
      final t = 0.5 - 0.5 * math.cos(v * math.pi * 2.0);
      return (poseT: t, phase: 'ACTIVE', glow: 0.50 + 0.35 * math.sin(v * math.pi * 2.0).abs());
    }
    if (widget.spec.concentricFirst) {
      if (v < 0.32) {
        final t = Curves.easeOutCubic.transform(v / 0.32);
        return (
          poseT: t,
          phase: 'CONCENTRIC',
          glow: 0.55 + 0.45 * math.sin(t * math.pi),
        );
      } else if (v < 0.44) {
        return (poseT: 1.0, phase: 'PEAK', glow: 0.45);
      } else if (v < 0.86) {
        final t = 1.0 - Curves.easeInOutCubic.transform((v - 0.44) / 0.42);
        return (poseT: t, phase: 'ECCENTRIC', glow: 0.30);
      } else {
        return (poseT: 0.0, phase: 'SETUP', glow: 0.20);
      }
    } else {
      if (v < 0.46) {
        final t = Curves.easeInOutCubic.transform(v / 0.46);
        return (poseT: t, phase: 'ECCENTRIC', glow: 0.32 + 0.25 * t);
      } else if (v < 0.56) {
        return (poseT: 1.0, phase: 'STRETCH', glow: 0.55);
      } else if (v < 0.86) {
        final t = 1.0 - Curves.easeOutCubic.transform((v - 0.56) / 0.30);
        return (
          poseT: t,
          phase: 'CONCENTRIC',
          glow: 0.65 + 0.35 * math.sin((1.0 - t) * math.pi),
        );
      } else {
        return (poseT: 0.0, phase: 'LOCKOUT', glow: 0.25);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final disableAnim = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final yaw = _effectiveYaw;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragUpdate: (d) => _setYaw(yaw - d.delta.dx * 0.7),
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              final eval = _evaluateTempo(disableAnim ? 0.5 : _controller.value);
              final pose = IsoPose3d.lerp(
                widget.spec.startPose,
                widget.spec.peakPose,
                eval.poseT,
              );
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  RepaintBoundary(
                    child: SizedBox(
                      height: widget.height,
                      width: double.infinity,
                      child: CustomPaint(
                        painter: _IsometricMeshPainter(
                          spec: widget.spec,
                          pose: pose,
                          detail: widget.detail,
                          shadingMode: widget.shadingMode,
                          yawDeg: yaw,
                          pitchDeg: _pitchDeg,
                          glowIntensity: eval.glow,
                          primaryColor: scheme.primary,
                          secondaryColor: scheme.tertiary,
                          baseBodyColor: scheme.surfaceContainerHighest,
                          outlineColor: scheme.outlineVariant,
                          propColor: scheme.onSurface,
                          floorColor:
                              scheme.outlineVariant.withValues(alpha: 0.35),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: (eval.phase == 'CONCENTRIC' ||
                                  eval.phase == 'ACTIVE' ||
                                  eval.phase == 'HOLD')
                              ? scheme.primary.withValues(alpha: 0.18)
                              : scheme.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: (eval.phase == 'CONCENTRIC' ||
                                    eval.phase == 'ACTIVE' ||
                                    eval.phase == 'HOLD')
                                ? scheme.primary.withValues(alpha: 0.6)
                                : scheme.outlineVariant,
                          ),
                        ),
                        child: Text(
                          widget.paused ? 'PAUSED · ${eval.phase}' : eval.phase,
                          style:
                              Theme.of(context).textTheme.labelSmall?.copyWith(
                                    color: (eval.phase == 'CONCENTRIC' ||
                                            eval.phase == 'ACTIVE' ||
                                            eval.phase == 'HOLD')
                                        ? scheme.primary
                                        : scheme.onSurfaceVariant,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.8,
                                  ),
                        ),
                      ),
                      Text(
                        'Drag to orbit (${yaw.round()}°)',
                        style: Theme.of(context).textTheme.labelSmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                      ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
        if (widget.showCameraPresets) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            alignment: WrapAlignment.center,
            children: [
              for (final preset in <(String, double)>[
                ('3/4 Iso', widget.spec.defaultYawDeg),
                ('Front', 8.0),
                ('Side', 84.0),
                ('Rear 3/4', 146.0),
              ])
                ActionChip(
                  visualDensity: VisualDensity.compact,
                  label: Text(preset.$1),
                  onPressed: () => _setYaw(preset.$2),
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _IsometricMeshPainter extends CustomPainter {
  const _IsometricMeshPainter({
    required this.spec,
    required this.pose,
    required this.detail,
    required this.shadingMode,
    required this.yawDeg,
    required this.pitchDeg,
    required this.glowIntensity,
    required this.primaryColor,
    required this.secondaryColor,
    required this.baseBodyColor,
    required this.outlineColor,
    required this.propColor,
    required this.floorColor,
  });

  final IsoExerciseSpec spec;
  final IsoPose3d pose;
  final IsoMeshDetail detail;
  final IsoShadingMode shadingMode;
  final double yawDeg;
  final double pitchDeg;
  final double glowIntensity;
  final Color primaryColor;
  final Color secondaryColor;
  final Color baseBodyColor;
  final Color outlineColor;
  final Color propColor;
  final Color floorColor;

  @override
  void paint(Canvas canvas, Size size) {
    final skel = solveIsoSkeleton(pose);
    paintLowPolyIsoMannequin(
      canvas: canvas,
      size: size,
      spec: spec,
      skel: skel,
      detail: detail,
      shadingMode: shadingMode,
      yawDeg: yawDeg,
      pitchDeg: pitchDeg,
      glowIntensity: glowIntensity,
      primaryColor: primaryColor,
      secondaryColor: secondaryColor,
      baseBodyColor: baseBodyColor,
      propColor: propColor,
      benchColor: outlineColor,
      floorColor: floorColor,
    );
  }

  @override
  bool shouldRepaint(covariant _IsometricMeshPainter oldDelegate) =>
      oldDelegate.spec.id != spec.id ||
      oldDelegate.detail != detail ||
      oldDelegate.shadingMode != shadingMode ||
      oldDelegate.yawDeg != yawDeg ||
      oldDelegate.pitchDeg != pitchDeg ||
      oldDelegate.glowIntensity != glowIntensity ||
      oldDelegate.pose.pelvis != pose.pelvis ||
      oldDelegate.pose.rightHand != pose.rightHand ||
      oldDelegate.primaryColor != primaryColor;
}
