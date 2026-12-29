import 'package:fitness_trainer/data/db/app_database.dart';
import 'package:fitness_trainer/engine/conditioning_pacer.dart';
import 'package:fitness_trainer/engine/workout_replay.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('GhostPacerEngine computes ahead/behind deltas for for_time and amrap', () {
    const priorForTime = PriorBenchmarkScore(
      sessionDate: '2026-12-01',
      durationSec: 600,
    );
    final ahead = GhostPacerEngine.evaluate(
      blockType: 'for_time',
      elapsedSec: 280,
      roundsTarget: 4,
      currentRounds: 2,
      prior: priorForTime,
    );
    expect(ahead, isNotNull);
    expect(ahead!.isAhead, isTrue);
    expect(ahead.deltaSec, -20);
    expect(ahead.label, '−20s ahead of PR');

    final behind = GhostPacerEngine.evaluate(
      blockType: 'for_time',
      elapsedSec: 320,
      roundsTarget: 4,
      currentRounds: 2,
      prior: priorForTime,
    );
    expect(behind!.isAhead, isFalse);
    expect(behind.deltaSec, 20);
    expect(behind.label, '+20s behind PR');

    const priorAmrap = PriorBenchmarkScore(
      sessionDate: '2026-12-01',
      roundsCompleted: 10,
    );
    final amrapAhead = GhostPacerEngine.evaluate(
      blockType: 'amrap',
      elapsedSec: 600,
      timeCapSec: 1200,
      currentRounds: 6,
      prior: priorAmrap,
    );
    expect(amrapAhead!.isAhead, isTrue);
    expect(amrapAhead.deltaRounds, closeTo(1.0, 0.01));
  });

  test('EmomSplitSummary averages work/rest and round-trips inside block notes', () {
    final summary = EmomSplitSummary.fromSplits([30, 40, 35, 39]);
    expect(summary, isNotNull);
    expect(summary!.completedMinutes, 4);
    expect(summary.avgWorkSec, 36.0);
    expect(summary.avgRestSec, 24.0);
    expect(summary.fastestWorkSec, 30);
    expect(summary.slowestWorkSec, 40);

    final encoded = EmomSplitSummary.appendToNotes('EMOM notes', [30, 40, 35]);
    expect(EmomSplitSummary.parseFromNotes(encoded), [30, 40, 35]);
    expect(EmomSplitSummary.stripFromNotes(encoded), 'EMOM notes');
  });

  test('buildWorkoutReplay detects conditioning benchmark PRs', () {
    const session = WorkoutSession(
      id: 's2',
      title: 'Benchmark Day',
      date: '2026-12-29',
      status: 'completed',
      source: 'wod',
      updatedAt: '',
    );
    const curBlk = WorkoutBlock(
      id: 'b2',
      sessionId: 's2',
      orderIndex: 0,
      blockType: 'for_time',
      title: 'Fran',
      durationSec: 258,
    );
    const priorBlk = WorkoutBlock(
      id: 'b1',
      sessionId: 's1',
      orderIndex: 0,
      blockType: 'for_time',
      title: 'Fran',
      durationSec: 272,
    );

    final replay = buildWorkoutReplay(
      session: session,
      sessionSets: const [],
      allCompletedSetsWithDate: const [],
      allSessions: const [session],
      exercises: const {},
      landmarks: const {},
      unit: 'lb',
      sessionBlocks: const [curBlk],
      priorBlocks: const [priorBlk],
    );
    expect(replay.conditioningBlocks.length, 1);
    final cb = replay.conditioningBlocks.first;
    expect(cb.isBenchmarkPr, isTrue);
    expect(cb.deltaLabel, '−14s PR!');
    expect(formatReplayMarkdown(replay), contains('Conditioning & Benchmarks'));
  });
}
