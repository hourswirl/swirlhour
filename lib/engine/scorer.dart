import 'dart:math' as math;

import 'grading.dart';
import 'model.dart';
import 'rules.dart';

/// Offline scorer for a full recording (prototype `score()` = `play()` with
/// no carry), used by tests and the lessons screen. [piped] runs are
/// compared at 1/120 s samples.
RunResult scoreRecording(CakeSpec cake, List<PipedRun> piped) {
  final k = playRecording(cake, piped);
  final slumped = k.slumped;
  final stars = slumped ? 0 : starsFor(k.accuracy);
  return RunResult(
    end: slumped ? RunEnd.slumped : (stars == 0 ? RunEnd.refused : RunEnd.served),
    stars: stars,
    accuracy: k.accuracy,
    points: k.points,
    neat: k.neat,
    fine: k.fine,
    blobs: k.blobs,
    smudges: k.smudges,
    longestFlow: k.longestFlow,
    sugarRushes: k.sugarRushes,
    goldenNeat: k.goldenNeat,
    piped: List.unmodifiable(piped),
    duration: k.slumpTime ?? cake.endTime,
    endTime: cake.endTime,
    dotBlobs: k.dotBlobs,
    bellSlips: k.bellSlips,
  );
}

/// Every grade of a recording with its points (`events`), plus the totals,
/// exactly as the prototype's `play()`. The carry arguments are the Lunch
/// Rush carry from the previous cake.
ScoreKeeper playRecording(CakeSpec cake, List<PipedRun> piped,
    {int flow = 0, int streak = 0, double sugarLeft = 0}) {
  final hist = historyOf(piped);
  int at(int i) => i >= 0 && i < hist.length ? hist[i] : 0;
  final keeper = ScoreKeeper(cake, flow: flow, streak: streak, sugarLeft: sugarLeft);
  for (final slot in gradeSlots(cake)) {
    final g = gradeSlot(cake, slot, at);
    if (g == null) continue;
    keeper.apply(slot.time, slot.markIndex, g);
    if (keeper.slumped) break;
  }
  return keeper;
}

/// The 120 Hz history (frosting index per sample) of a run-length recording.
List<int> historyOf(List<PipedRun> piped) {
  var len = 0;
  for (final r in piped) {
    len = math.max(len, (r.t1 * Rules.sampleRate).round());
  }
  final hist = List<int>.filled(len, 0);
  for (final r in piped) {
    final a = (r.t0 * Rules.sampleRate).round(), b = (r.t1 * Rules.sampleRate).round();
    for (var i = math.max(0, a); i < b; i++) {
      hist[i] = r.frosting.index;
    }
  }
  return hist;
}

/// Swirls for an accuracy (0 = refused).
int starsFor(double accuracy) => starsForAccuracy(accuracy);

/// Slips that make a cake with [markCount] marks slump.
int slumpLimit(int markCount) => math.max(Rules.slumpMin, (Rules.slumpShare * markCount).ceil());
