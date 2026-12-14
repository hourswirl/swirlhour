import 'model.dart';
import 'orders.dart';
import 'rules.dart';
import 'run.dart';

/// One Lunch Rush session (GDD §5.2): the clock, the sequence of cakes,
/// served count, points and milestones.
///
/// The caller drives it per frame:
/// 1. `run = session.nextRun(null)`; each frame `run.advance(dt)` and
///    `session.tick(dt)` with the same dt (lead-in, cake, finish, the 0.9 s
///    slump animation and the 0.8 s hand-off all tick the clock).
/// 2. The moment `run.decided` turns true, if `!session.over`, call
///    `session.cakeFinished(run.result())` once (adds time for a served
///    cake and moves [cakeIndex] on).
/// 3. Keep advancing the run to `run.finished` (or play the slump
///    animation), then the hand-off, then `run = session.nextRun(run)`.
/// 4. `session.over` (clock at 0) ends the run at once, even mid-cake.
class RushSession {
  RushSession(this.runSeed);

  /// Start time in ms masked to 31 bits.
  final int runSeed;

  double clock = Rules.rushStartClock;
  int cakeIndex = 0;
  int served = 0;
  int points = 0;

  /// Seconds the session has run (clock time spent).
  double elapsed = 0;
  final List<int> milestonesReached = [];

  bool get over => clock <= 0;

  CakeSpec? _cake;
  int _cakeFor = -1;

  /// The cake for the current [cakeIndex].
  CakeSpec currentCake() {
    if (_cakeFor != cakeIndex || _cake == null) {
      _cake = cakeForRush(runSeed, cakeIndex);
      _cakeFor = cakeIndex;
    }
    return _cake!;
  }

  /// Run the clock for [dt] seconds. The clock stops at 0.
  void tick(double dt) {
    if (over || dt <= 0) return;
    final used = dt < clock ? dt : clock;
    clock -= used;
    elapsed += used;
    if (clock < 1e-12) clock = 0;
  }

  /// Record a decided cake (call once, when `run.decided` turns true).
  /// Counts only while the clock is above 0: a served cake (≥ 1 swirl, no
  /// slump) adds its points and `1.75 + 9 × accuracy` seconds at once; a
  /// refused or slumped cake adds nothing. Moves to the next cake and
  /// returns the seconds added. New milestones go to [milestonesReached].
  double cakeFinished(RunResult r) {
    if (over) return 0;
    cakeIndex++;
    if (!r.served) return 0;
    served++;
    points += r.points;
    if (Rules.rushMilestones.contains(served)) milestonesReached.add(served);
    final add = Rules.rushBaseSeconds + Rules.rushAccSeconds * r.accuracy;
    clock += add;
    return add;
  }

  /// A fresh [PipingRun] for the current cake carrying flow, streak and
  /// Sugar Rush left from [previous] (null for the first cake). Call after
  /// [cakeFinished] so the cake is the next one.
  PipingRun nextRun(PipingRun? previous) => PipingRun(
        currentCake(),
        initialFlow: previous?.flow ?? 0,
        initialStreak: previous?.streak ?? 0,
        initialSugarRush: previous?.sugarRushCarry ?? 0,
      );

  RushSummary summary({
    required int longestFlow,
    required int sugarRushes,
    required int goldenNeat,
    int neat = 0,
  }) => RushSummary(
        served: served,
        points: points,
        longestFlow: longestFlow,
        sugarRushes: sugarRushes,
        goldenNeat: goldenNeat,
        milestones: List.unmodifiable(milestonesReached),
        seconds: elapsed,
        neat: neat,
      );
}
