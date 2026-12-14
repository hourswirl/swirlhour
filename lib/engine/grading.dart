/// Shared grading core for [PipingRun] (live) and `scoreRecording`
/// (offline): the prototype's `grade_events()` windows and `play()` points.
/// Engine-internal; screens use `run.dart` and `scorer.dart`.
library;

import 'dart:math' as math;

import 'model.dart';
import 'rules.dart';

/// One substep / one history sample: 1/120 s.
const double sampleDt = 1 / Rules.sampleRate;

/// A grade the run will make: a mark (index >= 0) graded at `t1 + GRACE`,
/// or a gap core (index -1) checked for a Smudge at its end. [a, b) is the
/// sampled window.
class GradeSlot {
  const GradeSlot(this.time, this.markIndex, this.a, this.b);
  final double time;
  final int markIndex;
  final double a;
  final double b;
}

/// Every grade slot of [cake] in time order (prototype `grade_events`).
List<GradeSlot> gradeSlots(CakeSpec cake) {
  final marks = cake.marks;
  final out = <GradeSlot>[];
  for (var i = 0; i < marks.length; i++) {
    final m = marks[i];
    double a, b;
    if (m.kind == MarkKind.dot || (m.t1 - m.t0) < 2 * Rules.grace + 0.05) {
      final mid = (m.t0 + m.t1) / 2;
      a = mid - Rules.dotCore / 2;
      b = mid + Rules.dotCore / 2;
    } else {
      a = m.t0 + Rules.grace;
      b = m.t1 - Rules.grace;
    }
    out.add(GradeSlot(m.t1 + Rules.grace, i, a, b));
  }
  final edges = <(double, double)>[
    (0.0, Rules.leadIn),
    for (var i = 0; i + 1 < marks.length; i++) (marks[i].t1, marks[i + 1].t0),
  ];
  for (final (g0, g1) in edges) {
    final a = g0 + Rules.grace, b = g1 - Rules.grace;
    if (b - a <= 0.02) continue;
    out.add(GradeSlot(b, -1, a, b));
  }
  out.sort((x, y) {
    final c = x.time.compareTo(y.time);
    return c != 0 ? c : x.markIndex.compareTo(y.markIndex);
  });
  return out;
}

/// Grades [slot] from a 120 Hz history: [at] returns the frosting index of
/// history sample i (0 outside the recording). Returns null for a clean gap.
Grade? gradeSlot(CakeSpec cake, GradeSlot slot, int Function(int i) at) {
  int sample(int k) => at(((slot.a + (k + 0.5) * sampleDt) / sampleDt).toInt());
  if (slot.markIndex >= 0) {
    final want = cake.marks[slot.markIndex].frosting.index;
    final n = math.max(1, ((slot.b - slot.a) / sampleDt).toInt());
    var hit = 0;
    for (var k = 0; k < n; k++) {
      if (sample(k) == want) hit++;
    }
    final cov = hit / n;
    return cov >= Rules.perfectCov ? Grade.neat : (cov >= Rules.goodCov ? Grade.fine : Grade.blob);
  }
  final n = ((slot.b - slot.a) / sampleDt).toInt();
  var smear = 0.0;
  for (var k = 0; k < n; k++) {
    if (sample(k) != 0) smear += sampleDt;
  }
  return smear > Rules.smearOk ? Grade.smudge : null;
}

/// Points, flow, streak, Sugar Rush and slump bookkeeping (prototype
/// `play()`), fed one grade at a time in time order.
class ScoreKeeper {
  ScoreKeeper(this.cake, {this.flow = 0, this.streak = 0, double sugarLeft = 0})
      : longestFlow = flow,
        sugarStart = sugarLeft > 0 ? Rules.leadIn : 0.0,
        sugarEnd = sugarLeft > 0 ? Rules.leadIn + sugarLeft : 0.0,
        slumpLimit = math.max(Rules.slumpMin, (Rules.slumpShare * cake.marks.length).ceil());

  final CakeSpec cake;
  final int slumpLimit;
  int flow;
  int streak;
  int longestFlow;

  /// Sugar Rush window in cake time: active while `start <= t < end`.
  double sugarStart;
  double sugarEnd;
  int points = 0, neat = 0, fine = 0, blobs = 0, smudges = 0, goldenNeat = 0;
  int sugarRushes = 0, slips = 0, dotBlobs = 0, bellSlips = 0;

  /// Cake time of the grade that made the cake slump, or null.
  double? slumpTime;
  final List<GradeEvent> events = [];

  bool get slumped => slumpTime != null;
  bool sugarActiveAt(double t) => sugarStart <= t && t < sugarEnd;

  /// Applies one grade decided at cake time [t]; returns its event.
  GradeEvent apply(double t, int markIndex, Grade g) {
    final active = sugarActiveAt(t);
    var golden = false;
    int gain;
    if (g == Grade.smudge) {
      gain = Rules.smudgePoints;
    } else {
      var base = g == Grade.neat ? Rules.neatPoints : (g == Grade.fine ? Rules.finePoints : 0);
      if (g == Grade.neat && cake.marks[markIndex].golden) {
        base += Rules.goldenBonus;
        goldenNeat++;
        golden = true;
      }
      gain = base * (Rules.flowCap + math.min(flow, Rules.flowCap)) ~/ Rules.flowCap * (active ? 2 : 1);
    }
    points = math.max(0, points + gain);
    switch (g) {
      case Grade.neat:
        neat++;
        flow++;
        if (!active) {
          streak++;
          if (streak >= Rules.sugarRushStreak) {
            // This 8th Neat was not doubled.
            streak = 0;
            sugarRushes++;
            sugarStart = t;
            sugarEnd = t + Rules.sugarRushSeconds;
          }
        }
      case Grade.fine:
        fine++;
        if (!active) streak = 0;
      case Grade.blob:
      case Grade.smudge:
        if (g == Grade.blob) {
          blobs++;
          if (cake.marks[markIndex].kind == MarkKind.dot) dotBlobs++;
        } else {
          smudges++;
        }
        flow = 0;
        if (!active) streak = 0;
        slips++;
        final ref = g == Grade.blob ? cake.marks[markIndex].t0 : t;
        if (cake.bells.any((b) => ref - b >= 0 && ref - b < 1.2)) bellSlips++;
    }
    longestFlow = math.max(longestFlow, flow);
    final e = GradeEvent(grade: g, time: t, markIndex: markIndex, golden: golden, points: gain);
    events.add(e);
    if (slips >= slumpLimit) slumpTime = t;
    return e;
  }

  /// `max(0, (neat + 0.5*fine - 0.5*smudges) / markCount)`.
  double get accuracy =>
      cake.marks.isEmpty ? 0.0 : math.max(0.0, (neat + 0.5 * fine - 0.5 * smudges) / cake.marks.length);

  /// Sugar Rush seconds left to carry into the next Lunch Rush cake, as the
  /// prototype: it ran only up to the slump or the cake's end time.
  double get sugarCarry {
    final ended = slumpTime ?? cake.endTime;
    return sugarEnd > ended ? math.max(0.0, sugarEnd - math.max(ended, sugarStart)) : 0.0;
  }
}

/// Swirls for an accuracy (0 = refused).
int starsForAccuracy(double acc) => acc >= Rules.star3
    ? 3
    : acc >= Rules.star2
        ? 2
        : acc >= Rules.star1
            ? 1
            : 0;
