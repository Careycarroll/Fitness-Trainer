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
      'AnimationPrototypeScreen renders Detail & Shading and 3D Lift Compare tabs',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: AnimationPrototypeScreen(),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));

    // Tab 1: Detail & Shading
    expect(find.text('600 Flat vs. 1,200 Smooth'), findsOneWidget);
    expect(find.text('1,200 vs. 2,400 (Smooth)'), findsOneWidget);
    expect(find.text('VIEW A'), findsOneWidget);
    expect(find.text('VIEW B'), findsOneWidget);

    // Switch to 1,200 vs. 2,400 preset
    await tester.tap(find.text('1,200 vs. 2,400 (Smooth)'));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('~2,400 tris · Smooth'), findsOneWidget);

    // Tab 2: 3D Lift Compare
    await tester.tap(find.text('3D Lift Compare'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Conventional vs. Sumo'), findsOneWidget);
    expect(find.text('Lateral Raise vs. 1-Arm Row'), findsOneWidget);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
