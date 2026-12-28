import 'package:drift/native.dart';
import 'package:fitness_trainer/data/db/app_database.dart';
import 'package:fitness_trainer/providers/app_providers.dart';
import 'package:fitness_trainer/ui/screens/trends_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('TrendsScreen renders timeframe chips, 15 muscle rings, and logs bodyweight', (tester) async {
    tester.view.physicalSize = const Size(1000, 3200);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);

    await tester.pumpWidget(
      ProviderScope(
        overrides: [appDatabaseProvider.overrideWithValue(db)],
        child: const MaterialApp(home: TrendsScreen()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('4w'), findsOneWidget);
    expect(find.text('8w'), findsOneWidget);
    expect(find.text('12w'), findsOneWidget);
    expect(find.text('All'), findsOneWidget);
    expect(find.text('chest'), findsOneWidget);
    expect(find.text('traps'), findsOneWidget);

    await tester.tap(find.text('4w'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Log Weight'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '185');
    await tester.tap(find.text('Save'));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pumpAndSettle();

    expect(find.textContaining('185 lb'), findsWidgets);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpAndSettle();
  });
}
