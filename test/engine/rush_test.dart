import 'package:flutter_test/flutter_test.dart';
import 'package:swirl_hour/engine/grading.dart';
import 'package:swirl_hour/engine/model.dart';
import 'package:swirl_hour/engine/orders.dart';
import 'package:swirl_hour/engine/rules.dart';
import 'package:swirl_hour/engine/run.dart';
import 'package:swirl_hour/engine/rush.dart';

import 'helpers.dart';

RunResult _result(RunEnd end, {double acc = 1.0, int points = 1000}) => RunResult(
      end: end,
      stars: end == RunEnd.served ? 3 : 0,
      accuracy: acc,
      points: points,
      neat: 0,
      fine: 0,
      blobs: 0,
      smudges: 0,
      longestFlow: 0,
      sugarRushes: 0,
      goldenNeat: 0,
      piped: const [],
      duration: 10,
      endTime: 10,
    );

/// Drives one cake of [s] at 1/120 s frames with history [h] (null =
/// perfect). Returns the run; stops when the clock runs out.
PipingRun _playCake(RushSession s, PipingRun? previous, {List<int>? h, void Function()? onDecided}) {
  final run = s.nextRun(previous);
  final hist = h ?? perfectHistory(run.cake);
  var counted = false;
  var k = 0;
  while (!run.finished && !s.over) {
    padsFor(run, Frosting.values[k < hist.length ? hist[k] : 0]);
    run.advance(sampleDt);
    s.tick(sampleDt);
    k++;
    if (run.decided && !counted && !s.over) {
      counted = true;
      s.cakeFinished(run.result());
      onDecided?.call();
    }
  }
  if (run.slumped) s.tick(Rules.slumpAnim);
  s.tick(Rules.rushHandOff);
  return run;
}

void main() {
  test('constants', () {
    expect(Rules.rushStartClock, 30.0);
    expect(Rules.rushBaseSeconds, 1.75);
    expect(Rules.rushAccSeconds, 9.0);
  });

  test('clock ticks and stops at 0', () {
    final s = RushSession(777);
    expect(s.clock, 30.0);
    expect(s.over, isFalse);
    s.tick(10);
    expect(s.clock, 20.0);
    expect(s.elapsed, 10.0);
    s.tick(25);
    expect(s.clock, 0);
    expect(s.elapsed, 30.0);
    expect(s.over, isTrue);
  });

  test('a served cake adds 1.75 + 9 x accuracy at once; refused and slumped add nothing', () {
    final s = RushSession(777);
    expect(s.currentCake().marks.toString(), cakeForRush(777, 0).marks.toString());
    expect(s.cakeFinished(_result(RunEnd.served, acc: 0.9, points: 500)), closeTo(1.75 + 8.1, 1e-12));
    expect(s.clock, closeTo(30 + 9.85, 1e-12));
    expect(s.served, 1);
    expect(s.points, 500);
    expect(s.cakeIndex, 1);
    expect(s.currentCake().marks.toString(), cakeForRush(777, 1).marks.toString());
    expect(s.cakeFinished(_result(RunEnd.refused, acc: 0.5)), 0);
    expect(s.cakeFinished(_result(RunEnd.slumped)), 0);
    expect(s.served, 1);
    expect(s.points, 500);
    expect(s.cakeIndex, 3);
  });

  test('milestones are listed when reached', () {
    final s = RushSession(1);
    for (var i = 0; i < 10; i++) {
      s.cakeFinished(_result(RunEnd.served));
    }
    expect(s.milestonesReached, [5, 10]);
    final sum = s.summary(longestFlow: 3, sugarRushes: 2, goldenNeat: 1);
    expect(sum.served, 10);
    expect(sum.milestones, [5, 10]);
    expect(sum.points, 10000);
  });

  test('a cake decided after the clock hits 0 does not count', () {
    final s = RushSession(777);
    s.clock = 2.0; // the last grade of cake 0 comes long after 2 s
    var decidedCalls = 0;
    final run = _playCake(s, null, onDecided: () => decidedCalls++);
    expect(s.over, isTrue);
    expect(run.decided, isFalse);
    expect(decidedCalls, 0);
    expect(s.cakeFinished(run.result()), 0);
    expect(s.served, 0);
    expect(s.cakeIndex, 0);
    expect(s.elapsed, closeTo(2.0, 1e-9));
  });

  test('a cake decided just before the clock hits 0 counts', () {
    final s = RushSession(777);
    final cake = s.currentCake();
    final lastGrade = cake.marks.last.t1 + Rules.grace;
    s.clock = lastGrade + 0.05;
    _playCake(s, null);
    expect(s.served, 1);
    expect(s.clock, greaterThan(0));
  });

  test('perfect cakes: served, clock and carry across cakes', () {
    final s = RushSession(4242);
    PipingRun? prev;
    var cakes = 0;
    while (!s.over && cakes < 12) {
      final before = s.cakeIndex;
      final run = _playCake(s, prev);
      if (prev != null) {
        expect(run.longestFlow, greaterThanOrEqualTo(prev.flow));
      }
      expect(s.cakeIndex, before + 1);
      expect(run.result().stars, 3);
      prev = run;
      cakes++;
    }
    expect(s.served, cakes);
    expect(s.milestonesReached, containsAll([5, 10]));
    // Flow carried through every cake: the last cake's flow is every Neat so far.
    expect(prev!.flow, greaterThan(prev.cake.marks.length));
  });

  test('a slumped cake ends at once and adds nothing; the next cake follows', () {
    final s = RushSession(5);
    final run = _playCake(s, null, h: const []);
    expect(run.slumped, isTrue);
    expect(s.served, 0);
    expect(s.cakeIndex, 1);
    final expected = 30 - (run.slumpTime! - 0) - Rules.slumpAnim - Rules.rushHandOff;
    // The clock ran to the substep that made the grade (< 1/120 s later).
    expect(s.clock, closeTo(expected, sampleDt));
    final next = s.nextRun(run);
    expect(next.flow, 0);
    expect(next.cake.marks.toString(), cakeForRush(5, 1).marks.toString());
  });
}
