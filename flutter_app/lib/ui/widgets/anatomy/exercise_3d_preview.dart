import 'package:flutter/material.dart';

import '../../../data/assets/exercise_def.dart';
import 'exercise_3d_resolver.dart';
import 'isometric_rig_prototype.dart';

/// Production interactive 3D exercise form preview for any catalog or custom
/// [ExerciseDef]. Defaults to the validated ~1,200-tri Smooth (Gouraud) mesh
/// with 360° drag-to-orbit, Play/Pause, Tempo selector, and camera presets.
class Exercise3dPreview extends StatefulWidget {
  const Exercise3dPreview({
    super.key,
    required this.exercise,
    this.height = 230,
    this.showControls = true,
    this.detail = IsoMeshDetail.medium,
    this.shadingMode = IsoShadingMode.smooth,
  });

  final ExerciseDef exercise;
  final double height;
  final bool showControls;
  final IsoMeshDetail detail;
  final IsoShadingMode shadingMode;

  @override
  State<Exercise3dPreview> createState() => _Exercise3dPreviewState();
}

class _Exercise3dPreviewState extends State<Exercise3dPreview> {
  late IsoExerciseSpec _spec;
  bool _paused = false;
  double _speed = 1.0;

  @override
  void initState() {
    super.initState();
    _spec = resolveExercise3dSpec(widget.exercise);
  }

  @override
  void didUpdateWidget(covariant Exercise3dPreview oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.exercise.id != widget.exercise.id ||
        oldWidget.exercise.name != widget.exercise.name ||
        oldWidget.exercise.pattern != widget.exercise.pattern) {
      _spec = resolveExercise3dSpec(widget.exercise);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: scheme.outlineVariant.withValues(alpha: 0.6)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.showControls)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _spec.patternLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall?.copyWith(
                            color: scheme.primary,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.7,
                          ),
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    tooltip: _paused ? 'Play animation' : 'Pause animation',
                    icon: Icon(_paused ? Icons.play_arrow : Icons.pause, size: 18),
                    onPressed: () => setState(() => _paused = !_paused),
                  ),
                  for (final spd in const [0.5, 1.0, 1.5])
                    Padding(
                      padding: const EdgeInsets.only(left: 2),
                      child: ChoiceChip(
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        label: Text(
                          spd == 1.0 ? '1×' : '$spd×',
                          style: const TextStyle(fontSize: 11),
                        ),
                        selected: (_speed - spd).abs() < 0.01,
                        onSelected: (_) => setState(() => _speed = spd),
                      ),
                    ),
                ],
              ),
            ),
          IsometricLoopExercisePreview(
            spec: _spec,
            detail: widget.detail,
            shadingMode: widget.shadingMode,
            paused: _paused,
            speedMultiplier: _speed,
            height: widget.height,
            showCameraPresets: widget.showControls,
          ),
        ],
      ),
    );
  }
}
