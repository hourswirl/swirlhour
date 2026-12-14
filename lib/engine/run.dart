import 'dart:math' as math;

import 'grading.dart';
import 'model.dart';

/// Live state of one cake being piped (GDD §2.2–2.4). Pure Dart: the caller
/// sets the pads with [setPads] and feeds frame deltas to [advance];
/// pausing means not calling [advance].
///
/// Inside [advance] time moves in fixed 1/120 s substeps, each piping the
/// frosting of the current pad state (bags swapped by the bells at the
/// substep's start). A leftover below 1/120 s is kept for the next call, so
/// [time] is continuous. Grades are made exactly as the prototype's
/// `play()` over the recorded 120 Hz history.
class PipingRun {
  PipingRun(this.cake, {int initialFlow = 0, int initialStreak = 0, double initialSugarRush = 0})
      : flow = initialFlow,
        streak = initialStreak,
        sugarRushLeft = initialSugarRush,
        longestFlow = initialFlow,
        _keeper = ScoreKeeper(cake, flow: initialFlow, streak: initialStreak, sugarLeft: initialSugarRush),
        _slots = gradeSlots(cake);

  final CakeSpec cake;

  /// Cake time in seconds (0 at the start of the lead-in). Read only: it is
  /// overwritten by every [advance].
  double time = 0;
  int flow;
  int longestFlow;

  /// Neat streak towards Sugar Rush (0..8).
  int streak;

  /// Seconds of Sugar Rush left. While a carried Sugar Rush waits through
  /// the lead-in this is the full carried time but [sugarRush] is false.
  /// Once [finished], it is the carry for the next Lunch Rush cake.
  double sugarRushLeft;
  int sugarRushes = 0;
  int points = 0;
  int slips = 0;
  int neat = 0, fine = 0, blobs = 0, smudges = 0, goldenNeat = 0;

  final ScoreKeeper _keeper;
  final List<GradeSlot> _slots;
  int _slot = 0;
  final List<int> _hist = [];
  double _pending = 0;
  bool _left = false, _right = false;

  /// True while a Sugar Rush is doubling points (at [time]).
  bool get sugarRush => _keeper.sugarActiveAt(time);

  /// Slips that make this cake slump.
  int get slumpAt => _keeper.slumpLimit;

  /// The run is over: slumped, or [time] reached the cake's end time
  /// (last mark end + 0.6 s). [advance] does nothing from then on.
  bool get finished => slumped || _hist.length * sampleDt >= cake.endTime - 1e-9;
  bool get slumped => _keeper.slumped;

  /// True once the last mark is graded or the cake slumped (Lunch Rush
  /// counts the cake at this moment). [result] is valid from then on.
  bool get decided => slumped || _slot >= _slots.length;

  /// Cake time of the grade that made the cake slump, or null.
  double? get slumpTime => _keeper.slumpTime;

  /// Sugar Rush seconds to carry into the next Lunch Rush cake (valid once
  /// [decided]; Sugar Rush time stops at the slump or the cake's end time).
  double get sugarRushCarry => _keeper.sugarCarry;

  /// True between a bell and the next one (left bag pipes mint).
  bool swappedAt(double t) {
    var n = 0;
    for (final b in cake.bells) {
      if (b <= t) n++;
    }
    return n.isOdd;
  }

  Frosting get leftColour => swappedAt(time) ? Frosting.mint : Frosting.pink;
  Frosting get rightColour => swappedAt(time) ? Frosting.pink : Frosting.mint;

  /// The frosting being piped right now from the current pad state.
  Frosting get currentFrosting => _frostingAt(time);

  Frosting _frostingAt(double t) {
    if (_left && _right) return Frosting.cream;
    if (!_left && !_right) return Frosting.none;
    final swapped = swappedAt(t);
    if (_left) return swapped ? Frosting.mint : Frosting.pink;
    return swapped ? Frosting.pink : Frosting.mint;
  }

  /// Set which thumb pads are held. Applies to every substep of the next
  /// [advance].
  void setPads({required bool left, required bool right}) {
    _left = left;
    _right = right;
  }

  /// Advance cake time by [dt] seconds (caller caps at 1/30). Returns grades
  /// decided during this step, in time order (Smudges have markIndex -1).
  List<GradeEvent> advance(double dt) {
    final out = <GradeEvent>[];
    if (finished || dt <= 0) return out;
    _pending += dt;
    while (_pending >= sampleDt - 1e-9 && !finished) {
      _pending = math.max(0.0, _pending - sampleDt);
      _record(_frostingAt(_hist.length * sampleDt).index);
      final now = _hist.length * sampleDt;
      while (_slot < _slots.length && _slots[_slot].time <= now + 1e-9) {
        final s = _slots[_slot++];
        final g = gradeSlot(cake, s, _at);
        if (g == null) continue;
        out.add(_keeper.apply(s.time, s.markIndex, g));
        if (_keeper.slumped) break;
      }
    }
    if (finished) _pending = 0;
    time = _hist.length * sampleDt + _pending;
    _sync();
    return out;
  }

  int _at(int i) => i >= 0 && i < _hist.length ? _hist[i] : 0;

  /// Closed runs of the recording, built as the history grows so [piped]
  /// never rescans the whole history (it is read every frame).
  final List<PipedRun> _closed = [];
  int _openStart = 0, _openF = 0;

  void _record(int f) {
    final k = _hist.length;
    _hist.add(f);
    if (f == _openF) return;
    if (_openF != 0) _closed.add(PipedRun(_openStart * sampleDt, k * sampleDt, Frosting.values[_openF]));
    _openStart = k;
    _openF = f;
  }

  void _sync() {
    final k = _keeper;
    flow = k.flow;
    longestFlow = k.longestFlow;
    streak = k.streak;
    sugarRushes = k.sugarRushes;
    points = k.points;
    slips = k.slips;
    neat = k.neat;
    fine = k.fine;
    blobs = k.blobs;
    smudges = k.smudges;
    goldenNeat = k.goldenNeat;
    if (finished) {
      sugarRushLeft = k.sugarCarry;
    } else if (k.sugarEnd > time) {
      sugarRushLeft = k.sugarEnd - math.max(time, k.sugarStart);
    } else {
      sugarRushLeft = 0;
    }
  }

  /// Grades made so far, in time order.
  List<GradeEvent> get events => List.unmodifiable(_keeper.events);

  /// Recording so far (run-length, times on the 1/120 s grid).
  List<PipedRun> get piped => [
        ..._closed,
        if (_openF != 0) PipedRun(_openStart * sampleDt, _hist.length * sampleDt, Frosting.values[_openF]),
      ];

  /// Final result; valid once [decided] (or for an abandoned run, which
  /// scores 0 swirls).
  RunResult result({bool abandoned = false}) {
    final k = _keeper;
    final stars = (slumped || abandoned) ? 0 : starsForAccuracy(k.accuracy);
    final RunEnd end;
    if (abandoned) {
      end = RunEnd.abandoned;
    } else if (slumped) {
      end = RunEnd.slumped;
    } else {
      end = stars == 0 ? RunEnd.refused : RunEnd.served;
    }
    return RunResult(
      end: end,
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
      piped: piped,
      duration: slumped ? k.slumpTime! : time,
      endTime: cake.endTime,
      dotBlobs: k.dotBlobs,
      bellSlips: k.bellSlips,
    );
  }
}
