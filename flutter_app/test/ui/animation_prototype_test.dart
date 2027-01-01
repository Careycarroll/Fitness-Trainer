import 'package:fitness_trainer/ui/screens/animation_prototype_screen.dart';
import 'package:fitness_trainer/ui/widgets/anatomy/isometric_rig_prototype.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('solveTwoBoneIk3d preserves exact 3D bone lengths toward pole vector', () {
    const root = Vec3(0.115, 0.72, -0.26);
    const target = Vec3(0.15, 0.06, 0.0);
    const pole = Vec3(0.18, 0.45, 0.55);
    final knee = solveTwoBoneIk3d(
      root: root,
      target: target,
      len1: 0.46,
      len2: 0.45,
      pole: pole,
    );
    expect((knee - root).length, closeTo(0.46, 0.01));
    expect((knee - target).length, closeTo(0.45, 0.01));
    expect(knee.z, greaterThan(root.z));
  });

  testWidgets(
      'AnimationPrototypeScreen toggles playback, muscles, and filters patterns',
      (tester) async {
    String? lastClip;
    await tester.pumpWidget(
      MaterialApp(
        home: AnimationPrototypeScreen(
          viewerBuilder: (context, clip, primary, secondary, playing) {
            lastClip = clip;
            return SizedBox(
              height: 200,
              child: Center(child: Text('MOCK_VIEWER:$clip')),
            );
          },
        ),
      ),
    );
    await tester.pump();

    expect(find.text('HD 3D Pose & Clip Lab'), findsOneWidget);
    expect(find.text('Pause'), findsOneWidget);
    expect(find.text('Muscles'), findsOneWidget);
    expect(lastClip, isNotNull);

    // Toggle playback
    await tester.tap(find.text('Pause'));
    await tester.pump();
    expect(find.text('Play'), findsOneWidget);

    // Filter to Hinge pattern and verify clip updates
    await tester.tap(find.text('Hinge'));
    await tester.pump();
    expect(lastClip, 'hinge');
  });
}
