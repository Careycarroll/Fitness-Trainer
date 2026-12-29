import 'package:fitness_trainer/data/db/app_database.dart';
import 'package:fitness_trainer/ui/widgets/calendar/month_calendar_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('MonthCalendarCard rejects same-date drop and accepts cross-date drop', (tester) async {
    final session = WorkoutSession(
      id: 's1',
      title: 'Upper Body',
      date: '2026-12-10',
      status: 'planned',
      source: 'manual',
      updatedAt: '2026-12-01T00:00:00Z',
    );

    WorkoutSession? droppedSession;
    DateTime? droppedDate;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              Draggable<WorkoutSession>(
                key: const ValueKey('drag_source'),
                data: session,
                feedback: const Material(child: Text('Dragging Upper Body')),
                child: const SizedBox(
                  width: 120,
                  height: 48,
                  child: Center(child: Text('Upper Body')),
                ),
              ),
              Expanded(
                child: MonthCalendarCard(
                  displayedMonth: DateTime(2026, 12, 1),
                  selectedDate: DateTime(2026, 12, 10),
                  sessions: [session],
                  onSelectDate: (_) {},
                  onChangeMonth: (_) {},
                  onGoToday: () {},
                  onDropSession: (s, dt) {
                    droppedSession = s;
                    droppedDate = dt;
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final source = tester.getCenter(find.byKey(const ValueKey('drag_source')));
    final sameDay = tester.getCenter(find.byKey(const ValueKey('calendar_day_2026-12-10')));
    final otherDay = tester.getCenter(find.byKey(const ValueKey('calendar_day_2026-12-15')));

    // Drop on same date -> rejected.
    await tester.timedDragFrom(source, sameDay - source, const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
    expect(droppedSession, isNull);
    expect(droppedDate, isNull);

    // Drop on different date -> accepted with target DateTime.
    await tester.timedDragFrom(source, otherDay - source, const Duration(milliseconds: 250));
    await tester.pumpAndSettle();
    expect(droppedSession?.id, 's1');
    expect(droppedDate, DateTime(2026, 12, 15));
  });
}
