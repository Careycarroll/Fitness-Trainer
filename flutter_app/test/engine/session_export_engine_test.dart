import 'package:fitness_trainer/engine/session_export_engine.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  ExportableSession sampleStrengthSession() => const ExportableSession(
        id: 's1',
        date: '2026-12-29',
        title: 'Upper "Push", Day A',
        location: 'Garage Gym',
        startedAt: '2026-12-29T10:00:00Z',
        completedAt: '2026-12-29T10:52:00Z',
        sessionRpe: 8.0,
        notes: 'Felt strong.\nWatch left shoulder.',
        exerciseNames: {
          'bench-press': 'Barbell Bench Press',
          'cable-fly': 'Cable/Machine: Fly*',
        },
        exercisePrimaryMuscles: {
          'bench-press': 'chest',
          'cable-fly': 'chest',
        },
        blocks: [
          ExportableBlock(
            orderIndex: 0,
            blockType: 'straight',
            title: 'Barbell Bench Press',
            sets: [
              ExportableSet(
                orderIndex: 0,
                exerciseId: 'bench-press',
                setType: 'warmup',
                weightKg: 60,
                reps: 8,
              ),
              ExportableSet(
                orderIndex: 1,
                exerciseId: 'bench-press',
                setType: 'working',
                weightKg: 100,
                reps: 5,
                rir: 1.5,
                isPr: true,
                notes: 'Paused, "clean"\nrep',
              ),
            ],
          ),
          ExportableBlock(
            orderIndex: 1,
            blockType: 'straight',
            sets: [
              ExportableSet(
                orderIndex: 0,
                exerciseId: 'cable-fly',
                weightKg: 20,
                reps: 12,
                distanceM: 1000,
              ),
            ],
          ),
        ],
      );

  test('toCsv escapes RFC-4180 fields, converts units, and sorts chronologically', () {
    const earlier = ExportableSession(
      id: 's0',
      date: '2026-12-27',
      title: 'Lower A',
      blocks: [
        ExportableBlock(
          orderIndex: 0,
          sets: [
            ExportableSet(
              orderIndex: 0,
              exerciseId: 'back-squat',
              weightKg: 100,
              reps: 5,
            ),
          ],
        ),
      ],
    );

    final csvKg = SessionExportEngine.toCsv(
      [sampleStrengthSession(), earlier],
      options: const ExportOptions(
        weightUnit: 'kg',
        distanceUnit: 'km',
        includeWarmups: false,
      ),
    );

    final lines = csvKg.split('\n');
    expect(lines.first, SessionExportEngine.csvHeader);
    expect(lines[1], startsWith('2026-12-27,s0,Lower A,'));
    expect(csvKg, contains('"Upper ""Push"", Day A"'));
    expect(csvKg, contains('"Paused, ""clean""\nrep"'));
    expect(csvKg, contains(',100,kg,5,'));
    expect(csvKg, contains(',1,km,'));
    expect(csvKg, isNot(contains(',warmup,')));

    final csvLb = SessionExportEngine.toCsv(
      [earlier],
      options: const ExportOptions(weightUnit: 'lb', distanceUnit: 'mi'),
    );
    expect(csvLb, contains(',220.46,lb,5,'));
  });

  test('toCsv handles empty sessions list cleanly', () {
    final csv = SessionExportEngine.toCsv(const []);
    expect(csv.trim(), SessionExportEngine.csvHeader);
  });

  test('toObsidianMarkdown emits YAML frontmatter, sanitized wikilinks, PR badge, and conditioning metadata', () {
    const condSession = ExportableSession(
      id: 's_cond',
      date: '2026-12-29',
      title: 'Daily Metcon',
      startedAt: '2026-12-29T08:00:00Z',
      completedAt: '2026-12-29T08:20:00Z',
      blocks: [
        ExportableBlock(
          orderIndex: 0,
          blockType: 'amrap',
          title: 'Cindy',
          timeCapSec: 1200,
          roundsCompleted: 15,
          extraReps: 7,
          sets: [
            ExportableSet(
              orderIndex: 0,
              exerciseId: 'pull-up',
              reps: 5,
            ),
          ],
        ),
      ],
      exerciseNames: {'pull-up': 'Pull-Up'},
      exercisePrimaryMuscles: {'pull-up': 'lats'},
    );

    final md = SessionExportEngine.toObsidianMarkdown(
      sampleStrengthSession(),
      options: const ExportOptions(weightUnit: 'kg'),
    );
    expect(md, startsWith('---\n'));
    expect(md, contains('title: "Upper \\"Push\\", Day A"'));
    expect(md, contains('duration_min: 52'));
    expect(md, contains('prs: 1'));
    expect(md, contains('  - fitness/muscle/chest'));
    expect(md, contains('[[Barbell Bench Press]]'));
    expect(md, contains('[[CableMachine Fly]]'));
    expect(md, contains('★ PR'));
    expect(md, contains('## Notes'));

    final condMd = SessionExportEngine.toObsidianMarkdown(condSession);
    expect(condMd, contains('**Format:** AMRAP'));
    expect(condMd, contains('**Time cap:** 20:00'));
    expect(condMd, contains('**Completed:** 15 + 7 reps rounds'));
  });

  test('toObsidianBundle disambiguates same-day filename collisions deterministically', () {
    const a = ExportableSession(
      id: 'a',
      date: '2026-12-29',
      title: 'Morning Push',
      startedAt: '2026-12-29T07:00:00Z',
    );
    const b = ExportableSession(
      id: 'b',
      date: '2026-12-29',
      title: 'Morning Push',
      startedAt: '2026-12-29T17:00:00Z',
    );
    const c = ExportableSession(
      id: 'c',
      date: '2026-12-29',
      title: 'Morning Push',
      startedAt: '2026-12-29T19:00:00Z',
    );

    final bundle = SessionExportEngine.toObsidianBundle([c, a, b]);
    expect(
      bundle.keys.toList(),
      [
        '2026-12-29-morning-push.md',
        '2026-12-29-morning-push-2.md',
        '2026-12-29-morning-push-3.md',
      ],
    );
  });
}
