import 'package:flutter/material.dart';

import '../widgets/anatomy/isometric_rig_prototype.dart';

/// 3D Low-Poly Isometric Exercise Animation Lab:
/// 1. Detail & Shading: compare ~600 / ~1,200 / ~2,400 tris and Flat vs. Smooth
///    Gouraud shading side by side on the same lift with lockstep 360° orbit.
/// 2. 3D Lift Compare: compare any two lifts side by side at any detail tier.
class AnimationPrototypeScreen extends StatefulWidget {
  const AnimationPrototypeScreen({super.key});

  @override
  State<AnimationPrototypeScreen> createState() =>
      _AnimationPrototypeScreenState();
}

class _AnimationPrototypeScreenState extends State<AnimationPrototypeScreen> {
  int _selectedCompareLiftIndex = 0; // Conventional Deadlift
  late double _syncedYawDeg;

  IsoMeshDetail _leftDetail = IsoMeshDetail.low;
  IsoShadingMode _leftShading = IsoShadingMode.flat;
  IsoMeshDetail _rightDetail = IsoMeshDetail.medium;
  IsoShadingMode _rightShading = IsoShadingMode.smooth;

  int _selectedIsoLeftIndex = 0; // Conventional Deadlift
  int _selectedIsoRightIndex = 1; // Sumo Deadlift
  IsoMeshDetail _liftCompareDetail = IsoMeshDetail.medium;
  IsoShadingMode _liftCompareShading = IsoShadingMode.smooth;

  bool _paused = false;
  double _speed = 1.0;

  @override
  void initState() {
    super.initState();
    _syncedYawDeg = kIsoExerciseSpecs[_selectedCompareLiftIndex].defaultYawDeg;
  }

  Widget _buildPlaybackBar(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 6,
      children: [
        FilledButton.tonalIcon(
          onPressed: () => setState(() => _paused = !_paused),
          icon: Icon(_paused ? Icons.play_arrow : Icons.pause, size: 18),
          label: Text(_paused ? 'Play' : 'Pause'),
        ),
        Text(
          'Tempo:',
          style: Theme.of(context).textTheme.labelMedium?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
        ),
        for (final spd in const [0.5, 1.0, 1.5])
          ChoiceChip(
            visualDensity: VisualDensity.compact,
            label: Text('$spd×'),
            selected: (_speed - spd).abs() < 0.01,
            onSelected: (_) => setState(() => _speed = spd),
          ),
      ],
    );
  }

  Widget _buildDetailShadingTab(BuildContext context, bool isWide) {
    final scheme = Theme.of(context).colorScheme;
    final spec = kIsoExerciseSpecs[_selectedCompareLiftIndex];

    Widget buildSlotCard({
      required String slotLabel,
      required IsoMeshDetail detail,
      required IsoShadingMode shading,
      required ValueChanged<IsoMeshDetail> onDetailChanged,
      required ValueChanged<IsoShadingMode> onShadingChanged,
    }) {
      return Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    slotLabel,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                  ),
                  const Spacer(),
                  Text(
                    '${detail.label} · ${shading.label}',
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (final d in IsoMeshDetail.values)
                    ChoiceChip(
                      visualDensity: VisualDensity.compact,
                      label: Text(d.label),
                      selected: detail == d,
                      onSelected: (_) => onDetailChanged(d),
                    ),
                  const SizedBox(width: 4),
                  for (final s in IsoShadingMode.values)
                    ChoiceChip(
                      visualDensity: VisualDensity.compact,
                      label: Text(s.label),
                      selected: shading == s,
                      onSelected: (_) => onShadingChanged(s),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              IsometricLoopExercisePreview(
                spec: spec,
                detail: detail,
                shadingMode: shading,
                paused: _paused,
                speedMultiplier: _speed,
                height: 250,
                showCameraPresets: false,
                yawDeg: _syncedYawDeg,
                onYawChanged: (y) => setState(() => _syncedYawDeg = y),
              ),
            ],
          ),
        ),
      );
    }

    final leftCard = buildSlotCard(
      slotLabel: 'VIEW A',
      detail: _leftDetail,
      shading: _leftShading,
      onDetailChanged: (d) => setState(() => _leftDetail = d),
      onShadingChanged: (s) => setState(() => _leftShading = s),
    );
    final rightCard = buildSlotCard(
      slotLabel: 'VIEW B',
      detail: _rightDetail,
      shading: _rightShading,
      onDetailChanged: (d) => setState(() => _rightDetail = d),
      onShadingChanged: (s) => setState(() => _rightShading = s),
    );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Quick resolution/shading presets
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ActionChip(
              avatar: const Icon(Icons.compare_arrows, size: 16),
              label: const Text('600 Flat vs. 1,200 Smooth'),
              onPressed: () => setState(() {
                _leftDetail = IsoMeshDetail.low;
                _leftShading = IsoShadingMode.flat;
                _rightDetail = IsoMeshDetail.medium;
                _rightShading = IsoShadingMode.smooth;
              }),
            ),
            ActionChip(
              avatar: const Icon(Icons.compare_arrows, size: 16),
              label: const Text('1,200 vs. 2,400 (Smooth)'),
              onPressed: () => setState(() {
                _leftDetail = IsoMeshDetail.medium;
                _leftShading = IsoShadingMode.smooth;
                _rightDetail = IsoMeshDetail.high;
                _rightShading = IsoShadingMode.smooth;
              }),
            ),
            ActionChip(
              avatar: const Icon(Icons.compare_arrows, size: 16),
              label: const Text('1,200 Flat vs. Smooth'),
              onPressed: () => setState(() {
                _leftDetail = IsoMeshDetail.medium;
                _leftShading = IsoShadingMode.flat;
                _rightDetail = IsoMeshDetail.medium;
                _rightShading = IsoShadingMode.smooth;
              }),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var i = 0; i < kIsoExerciseSpecs.length; i++)
              ChoiceChip(
                label: Text(kIsoExerciseSpecs[i].name),
                selected: i == _selectedCompareLiftIndex,
                onSelected: (_) => setState(() {
                  _selectedCompareLiftIndex = i;
                  _syncedYawDeg = kIsoExerciseSpecs[i].defaultYawDeg;
                }),
              ),
          ],
        ),
        const SizedBox(height: 10),
        _buildPlaybackBar(context),
        const SizedBox(height: 8),
        Wrap(
          spacing: 6,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(
              'Synced Camera:',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
            for (final preset in <(String, double)>[
              ('3/4 Iso', spec.defaultYawDeg),
              ('Front', 8.0),
              ('Side', 84.0),
              ('Rear 3/4', 146.0),
            ])
              ActionChip(
                visualDensity: VisualDensity.compact,
                label: Text(preset.$1),
                onPressed: () => setState(() => _syncedYawDeg = preset.$2),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (isWide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: leftCard),
              const SizedBox(width: 14),
              Expanded(child: rightCard),
            ],
          )
        else ...[
          leftCard,
          const SizedBox(height: 14),
          rightCard,
        ],
        const SizedBox(height: 10),
        Text(
          spec.cueSummary,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
        ),
      ],
    );
  }

  Widget _buildMultiPlane3dTab(BuildContext context, bool isWide) {
    final scheme = Theme.of(context).colorScheme;
    final leftSpec = kIsoExerciseSpecs[_selectedIsoLeftIndex];
    final rightSpec = kIsoExerciseSpecs[_selectedIsoRightIndex];

    Widget buildCompareCard({
      required String slotLabel,
      required int selectedIdx,
      required ValueChanged<int> onPick,
      required IsoExerciseSpec spec,
    }) {
      return Card(
        margin: EdgeInsets.zero,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Text(
                    slotLabel,
                    style: Theme.of(context).textTheme.labelSmall?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                        ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButton<int>(
                      value: selectedIdx,
                      isDense: true,
                      isExpanded: true,
                      underline: const SizedBox.shrink(),
                      items: [
                        for (var i = 0; i < kIsoExerciseSpecs.length; i++)
                          DropdownMenuItem(
                            value: i,
                            child: Text(
                              kIsoExerciseSpecs[i].name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (v) {
                        if (v != null) onPick(v);
                      },
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                spec.subtitle,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
              const SizedBox(height: 10),
              IsometricLoopExercisePreview(
                spec: spec,
                detail: _liftCompareDetail,
                shadingMode: _liftCompareShading,
                paused: _paused,
                speedMultiplier: _speed,
                height: 230,
              ),
              const SizedBox(height: 8),
              Text(
                spec.cueSummary,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
              ),
            ],
          ),
        ),
      );
    }

    final leftCard = buildCompareCard(
      slotLabel: 'LIFT A',
      selectedIdx: _selectedIsoLeftIndex,
      onPick: (i) => setState(() => _selectedIsoLeftIndex = i),
      spec: leftSpec,
    );
    final rightCard = buildCompareCard(
      slotLabel: 'LIFT B',
      selectedIdx: _selectedIsoRightIndex,
      onPick: (i) => setState(() => _selectedIsoRightIndex = i),
      spec: rightSpec,
    );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ActionChip(
              avatar: const Icon(Icons.compare_arrows, size: 16),
              label: const Text('Conventional vs. Sumo'),
              onPressed: () => setState(() {
                _selectedIsoLeftIndex = 0;
                _selectedIsoRightIndex = 1;
              }),
            ),
            ActionChip(
              avatar: const Icon(Icons.compare_arrows, size: 16),
              label: const Text('Deadlift vs. RDL'),
              onPressed: () => setState(() {
                _selectedIsoLeftIndex = 0;
                _selectedIsoRightIndex = 2;
              }),
            ),
            ActionChip(
              avatar: const Icon(Icons.compare_arrows, size: 16),
              label: const Text('Lateral Raise vs. 1-Arm Row'),
              onPressed: () => setState(() {
                _selectedIsoLeftIndex = 4;
                _selectedIsoRightIndex = 6;
              }),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            _buildPlaybackBar(context),
            for (final d in IsoMeshDetail.values)
              ChoiceChip(
                visualDensity: VisualDensity.compact,
                label: Text(d.label),
                selected: _liftCompareDetail == d,
                onSelected: (_) => setState(() => _liftCompareDetail = d),
              ),
            for (final s in IsoShadingMode.values)
              ChoiceChip(
                visualDensity: VisualDensity.compact,
                label: Text(s.label),
                selected: _liftCompareShading == s,
                onSelected: (_) => setState(() => _liftCompareShading = s),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (isWide)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: leftCard),
              const SizedBox(width: 14),
              Expanded(child: rightCard),
            ],
          )
        else ...[
          leftCard,
          const SizedBox(height: 14),
          rightCard,
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 780;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Exercise Animation Lab'),
          bottom: const TabBar(
            tabs: [
              Tab(text: 'Detail & Shading'),
              Tab(text: '3D Lift Compare'),
            ],
          ),
        ),
        body: TabBarView(
          children: [
            _buildDetailShadingTab(context, isWide),
            _buildMultiPlane3dTab(context, isWide),
          ],
        ),
      ),
    );
  }
}
