import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import '../audio/haptics.dart';
import '../audio/sfx.dart';
import '../data/progress_store.dart';
import '../engine/model.dart';
import '../engine/orders.dart';
import '../engine/rules.dart';
import '../engine/run.dart';
import '../engine/rush.dart';
import '../routes.dart';
import 'strip_source.dart';

/// What the coach waits for before the cake moves again (GDD §6.5).
enum CoachNeed { pink, mint, lift }

/// One first-cake coach step: pause when the line reaches [time].
class CoachStep {
  const CoachStep(this.time, this.need, this.line);
  final double time;
  final CoachNeed need;
  final String line;
}

/// A grade pop-up near the line, born at wall time [born] (seconds).
class GradePop {
  const GradePop(this.id, this.grade, this.golden, this.born);
  final int id;
  final Grade grade;
  final bool golden;
  final double born;
}

/// Where the run goes when it ends. [args] is the route's argument object.
/// [clearStack] means "back to the Shop Front" (remove every route).
class RunOutcome {
  const RunOutcome(this.route, this.args, {this.clearStack = false});
  final String route;
  final Object? args;
  final bool clearStack;
}

/// What the run is doing between frames.
enum RunPhase {
  /// Cake time moves (or a coach step holds it).
  running,

  /// The slump animation (0.9 s; the Lunch Rush clock keeps running).
  slumping,

  /// Lunch Rush: 0.8 s between cakes.
  handOff,

  /// Recording the result / navigating. Nothing moves any more.
  done,
}

/// Values the HUD shows. Rebuilt only when one of them changes.
@immutable
class HudState {
  const HudState({
    required this.points,
    required this.flow,
    required this.slips,
    required this.slumpAt,
    required this.streak,
    required this.sugarRush,
    required this.clockSeconds,
    required this.served,
  });
  final int points, flow, slips, slumpAt, streak;
  final bool sugarRush;

  /// Lunch Rush clock rounded up to whole seconds (0 outside Lunch Rush).
  final int clockSeconds;
  final int served;

  @override
  bool operator ==(Object other) =>
      other is HudState &&
      other.points == points &&
      other.flow == flow &&
      other.slips == slips &&
      other.slumpAt == slumpAt &&
      other.streak == streak &&
      other.sugarRush == sugarRush &&
      other.clockSeconds == clockSeconds &&
      other.served == served;

  @override
  int get hashCode => Object.hash(points, flow, slips, slumpAt, streak, sugarRush, clockSeconds, served);
}

/// A listenable that fires when the HUD values change.
class HudNotifier extends ChangeNotifier {
  void ping() => notifyListeners();
}

/// Owns one piping session: a [PipingRun] (and the [RushSession] in Lunch
/// Rush) driven by one [Ticker] (GDD §2.2, §5.2, §6.5, §6.6).
///
/// Each frame: read the pad state once, `dt` = frame delta capped at
/// 1/30 s, `run.advance(dt)` (and `session.tick(dt)` in Lunch Rush). The
/// controller notifies its listeners every frame (painters); [hud] notifies
/// only when a HUD value changes.
///
/// When the run ends it saves the result through [store] and hands a
/// [RunOutcome] to [onOutcome] (the screen navigates).
class RunController extends ChangeNotifier implements StripSource {
  RunController(
    this.args,
    this.store,
    TickerProvider vsync, {
    this.onOutcome,
    int? rushSeed,
    DateTime Function()? now,
  }) : _now = now ?? DateTime.now {
    switch (args.mode) {
      case PlayMode.order:
        cake = cakeForOrder(args.order!);
        title = orderInfo(args.order!).title;
      case PlayMode.special:
        cake = cakeForDate(args.day!);
        title = "Today's Special";
      case PlayMode.rush:
        rush = RushSession(rushSeed ?? (_now().millisecondsSinceEpoch & 0x7FFFFFFF));
        cake = rush!.currentCake();
        title = 'Lunch Rush';
    }
    run = rush?.nextRun(null) ?? PipingRun(cake);
    coachSteps = (args.mode == PlayMode.order && args.order == 1 && !store.coachDone) ? coachStepsFor(cake) : const [];
    _hudValue = _computeHud();
    _ticker = vsync.createTicker(_onTick);
  }

  final PipeArgs args;
  final ProgressStore store;

  /// Called once when the run ends (after the result is saved).
  void Function(RunOutcome outcome)? onOutcome;
  final DateTime Function() _now;

  late CakeSpec cake;
  late String title;
  late PipingRun run;
  RushSession? rush;

  /// First-cake coach steps still to come (order 1, first time only).
  late List<CoachStep> coachSteps;
  int _coachIndex = 0;

  /// The coach step holding the cake right now, or null.
  CoachStep? coach;

  late final Ticker _ticker;
  Duration _last = Duration.zero;

  PlayMode get mode => args.mode;
  RunPhase phase = RunPhase.running;

  /// Whisk Break is open (or its resume countdown is running).
  bool paused = false;

  /// Seconds left on the resume countdown, or null. While it runs [paused]
  /// stays true.
  double? countdownLeft;

  /// The countdown uses a single "Ready" (calm motion).
  bool countdownCalm = false;

  /// Seconds since the screen started (animations, pop-ups). Stops while
  /// paused.
  double wall = 0;

  bool _left = false, _right = false;
  bool get padLeft => _left;
  bool get padRight => _right;
  double _lastTouchWall = 0;

  /// Slump animation progress 0..1 (0 when not slumping).
  double slumpProgress = 0;
  double _phaseT = 0;

  /// Visual cake time: the run's time plus the hand-off scroll.
  double get displayTime => run.time + (phase == RunPhase.handOff ? _phaseT : 0);

  final List<GradePop> pops = [];
  int _popId = 0;

  /// Wall time a Sugar Rush started (border wipe, banner), or null.
  double? sugarStartWall;
  int _sugarSeen = 0;

  /// Lunch Rush: seconds added by the last served cake and when.
  double? timeAdded;
  double timeAddedWall = -10;

  /// Lunch Rush: wall time of the last clock tick (last 5 s), for the pulse.
  double clockTickWall = -10;
  bool _counted = false;
  int _rushSugar = 0, _rushGolden = 0, _rushFlow = 0, _rushNeat = 0;
  int _cakeSerial = 0;

  /// Increments when a new cake starts (Lunch Rush hand-off, Start Over).
  int get cakeSerial => _cakeSerial;
  double _cakeWall = 0;

  PipeLoop? _loop;
  bool _ended = false;

  // ------------------------------------------------------------ HUD
  /// Notifies only when [hudValue] changes.
  final HudNotifier hud = HudNotifier();
  late HudState _hudValue;
  HudState get hudValue => _hudValue;

  HudState _computeHud() => HudState(
        points: rush == null ? run.points : rush!.points + (_counted ? 0 : run.points),
        flow: run.flow,
        slips: run.slips,
        slumpAt: run.slumpAt,
        streak: run.streak,
        sugarRush: run.sugarRush,
        clockSeconds: rush == null ? 0 : rush!.clock.ceil(),
        served: rush?.served ?? 0,
      );

  // ------------------------------------------------------------ StripSource
  @override
  CakeSpec get stripCake => cake;
  @override
  double get stripTime => displayTime;
  @override
  List<PipedRun> get stripPiped => run.piped;
  @override
  double get stripSlump => slumpProgress;

  /// Show the dotted thumb hints: the first 3 s of each cake, or after 4 s
  /// with no touch.
  bool get showPadHints =>
      phase == RunPhase.running && !paused && (wall - _cakeWall < 3 || (!_left && !_right && wall - _lastTouchWall > 4));

  /// Share of the cake already passed (0..1), for the progress bar.
  double get progress => cake.endTime <= 0 ? 1 : (displayTime / cake.endTime).clamp(0.0, 1.0);

  // ------------------------------------------------------------ control
  void start() {
    if (_ticker.isActive) return;
    Audio.instance.music(mode == PlayMode.rush ? MusicTrack.rush : null);
    _ticker.start();
  }

  /// The pad state (from [ThumbPads.onChanged]); read once per frame.
  void setPads(bool left, bool right) {
    if ((left && !_left) || (right && !_right)) _lastTouchWall = wall;
    _left = left;
    _right = right;
  }

  /// Open the Whisk Break: everything freezes. The screen clears the pads.
  void pause() {
    if (phase == RunPhase.done) return;
    countdownLeft = null;
    if (paused) return;
    paused = true;
    _left = _right = false;
    _setLoop(null);
    Audio.instance.pauseAll();
    notifyListeners();
  }

  /// Carry On: a 3-2-1 countdown (calm motion: 1 s "Ready"), then the cake
  /// moves again.
  void carryOn({required bool calm}) {
    if (!paused || phase == RunPhase.done) return;
    countdownCalm = calm;
    countdownLeft = calm ? 1.0 : 3.0;
    Audio.instance.play(Sfx.countdownTick);
    notifyListeners();
  }

  /// The digit the countdown shows (3, 2, 1), or 0 for "Ready".
  int get countdownDigit => countdownCalm || countdownLeft == null ? 0 : countdownLeft!.ceil().clamp(1, 3);

  /// Start Over (not in Lunch Rush): a fresh run of the same cake.
  void startOver() {
    if (rush != null || phase == RunPhase.done) return;
    run = PipingRun(cake);
    _coachIndex = 0;
    coach = null;
    phase = RunPhase.running;
    slumpProgress = 0;
    pops.clear();
    sugarStartWall = null;
    _sugarSeen = 0;
    _newCake();
    paused = false;
    countdownLeft = null;
    Audio.instance.resumeAll();
    _refreshHud();
    notifyListeners();
  }

  /// Back to the Shop. Campaign / Today's Special: the cake doesn't count.
  /// Lunch Rush: ends the run as Closing Time (saved like a normal end).
  Future<void> leave() async {
    if (phase == RunPhase.done) return;
    if (rush != null) {
      await _endRush();
      return;
    }
    phase = RunPhase.done;
    _stop();
    if (args.mode == PlayMode.order && args.order == 1) await store.markCoachDone();
    _emit(const RunOutcome(Routes.shop, null, clearStack: true));
  }

  // ------------------------------------------------------------ frames
  void _onTick(Duration elapsed) {
    final raw = (elapsed - _last).inMicroseconds / 1e6;
    _last = elapsed;
    final dt = math.min(math.max(raw, 0.0), 1 / 30);
    step(dt);
  }

  /// One frame of [dt] seconds (already capped). Public for tests.
  @visibleForTesting
  void step(double dt) {
    if (phase == RunPhase.done) return;
    if (paused) {
      final c = countdownLeft;
      if (c != null) {
        final before = c.ceil();
        final left = c - dt;
        if (left <= 0) {
          countdownLeft = null;
          paused = false;
          Audio.instance.play(Sfx.countdownGo);
          Audio.instance.resumeAll();
        } else {
          countdownLeft = left;
          if (!countdownCalm && left.ceil() != before) Audio.instance.play(Sfx.countdownTick);
        }
        notifyListeners();
      }
      return;
    }
    wall += dt;
    pops.removeWhere((p) => wall - p.born > 0.7);
    switch (phase) {
      case RunPhase.running:
        _stepRunning(dt);
      case RunPhase.slumping:
        _phaseT += dt;
        slumpProgress = (_phaseT / Rules.slumpAnim).clamp(0.0, 1.0);
        if (_tickRush(dt)) return;
        if (_phaseT >= Rules.slumpAnim - 1e-9) {
          if (rush != null) {
            phase = RunPhase.handOff;
            _phaseT = 0;
          } else {
            _finish();
            return;
          }
        }
      case RunPhase.handOff:
        _phaseT += dt;
        if (_tickRush(dt)) return;
        if (_phaseT >= Rules.rushHandOff - 1e-9) {
          run = rush!.nextRun(run);
          cake = run.cake;
          phase = RunPhase.running;
          slumpProgress = 0;
          _phaseT = 0;
          _sugarSeen = 0;
          _counted = false;
          _newCake();
        }
      case RunPhase.done:
        return;
    }
    _refreshHud();
    notifyListeners();
  }

  void _newCake() {
    _cakeSerial++;
    _cakeWall = wall;
  }

  /// Ticks the Lunch Rush clock; true if it ran out (the run has ended).
  bool _tickRush(double dt) {
    final r = rush;
    if (r == null) return false;
    final before = r.clock.ceil();
    r.tick(dt);
    final now = r.clock.ceil();
    if (now != before && now < 5 && now > 0) {
      clockTickWall = wall;
      Audio.instance.play(Sfx.tick);
    }
    if (r.over) {
      _endRush();
      return true;
    }
    return false;
  }

  void _stepRunning(double dt) {
    // A coach step holds the cake until the right pads are down.
    final c = coach;
    if (c != null) {
      if (!_coachMet(c)) {
        _setLoop(null);
        return;
      }
      coach = null;
    }
    var d = dt;
    CoachStep? hit;
    if (_coachIndex < coachSteps.length) {
      final next = coachSteps[_coachIndex];
      if (run.time + d >= next.time - 1e-9) {
        d = math.max(0.0, next.time - run.time);
        hit = next;
      }
    }
    run.setPads(left: _left, right: _right);
    final before = run.time;
    final events = d > 0 ? run.advance(d) : const <GradeEvent>[];
    if (_tickRush(d)) return;
    for (final b in cake.bells) {
      if (b > before && b <= run.time + 1e-9) Audio.instance.play(Sfx.bell);
    }
    for (final e in events) {
      _onGrade(e);
    }
    if (run.sugarRushes > _sugarSeen) {
      _sugarSeen = run.sugarRushes;
      sugarStartWall = wall;
      Audio.instance.play(Sfx.sugarRush);
      Haptics.heavy();
    }
    final r = rush;
    if (r != null && !_counted && run.decided) {
      _counted = true;
      final res = run.result();
      final added = r.cakeFinished(res);
      _rushSugar += res.sugarRushes;
      _rushGolden += res.goldenNeat;
      _rushNeat += res.neat;
      _rushFlow = math.max(_rushFlow, res.longestFlow);
      if (added > 0) {
        timeAdded = added;
        timeAddedWall = wall;
        Audio.instance.play(Sfx.timeAdd);
      }
    }
    if (run.slumped) {
      phase = RunPhase.slumping;
      _phaseT = 0;
      slumpProgress = 0;
      coach = null;
      _setLoop(null);
      Audio.instance.play(Sfx.slump);
      Haptics.heavy();
      return;
    }
    if (run.finished) {
      _setLoop(null);
      if (r != null) {
        phase = RunPhase.handOff;
        _phaseT = 0;
      } else {
        _finish();
      }
      return;
    }
    if (hit != null) {
      _coachIndex++;
      if (!_coachMet(hit)) {
        coach = hit;
        _setLoop(null);
        return;
      }
    }
    _setLoop(_left && _right
        ? PipeLoop.cream
        : _left
            ? PipeLoop.left
            : _right
                ? PipeLoop.right
                : null);
  }

  bool _coachMet(CoachStep c) {
    switch (c.need) {
      case CoachNeed.lift:
        return !_left && !_right;
      case CoachNeed.pink:
      case CoachNeed.mint:
        final want = c.need == CoachNeed.pink ? Frosting.pink : Frosting.mint;
        final leftPipes = run.leftColour == want;
        return leftPipes ? (_left && !_right) : (_right && !_left);
    }
  }

  void _onGrade(GradeEvent e) {
    pops.add(GradePop(_popId++, e.grade, e.golden, wall));
    switch (e.grade) {
      case Grade.neat:
        Audio.instance.play(Sfx.neat);
        if (e.golden) Audio.instance.play(Sfx.cherry);
        Haptics.neat();
      case Grade.fine:
        Audio.instance.play(Sfx.fine);
      case Grade.blob:
        Audio.instance.play(Sfx.blob);
        Haptics.slip();
      case Grade.smudge:
        Audio.instance.play(Sfx.smudge);
        Haptics.slip();
    }
  }

  void _setLoop(PipeLoop? l) {
    if (l == _loop) return;
    _loop = l;
    Audio.instance.setPipeLoop(l);
  }

  void _refreshHud() {
    final h = _computeHud();
    if (h != _hudValue) {
      _hudValue = h;
      hud.ping();
    }
  }

  void _stop() {
    _ended = true;
    _setLoop(null);
    if (_ticker.isActive) _ticker.stop();
    coach = null;
  }

  // ------------------------------------------------------------ endings
  Future<void> _finish() async {
    if (_ended) return;
    phase = RunPhase.done;
    _stop();
    notifyListeners();
    final result = run.result();
    final n = args.order;
    if (args.mode == PlayMode.order && n == 1) await store.markCoachDone();
    if (args.mode == PlayMode.order) {
      final report = await store.recordOrder(n!, result, now: _now());
      _emit(result.served
          ? RunOutcome(Routes.orderUp,
              OrderUpArgs(mode: PlayMode.order, order: n, title: title, result: result, report: report))
          : RunOutcome(Routes.slumped, SlumpedArgs(mode: PlayMode.order, order: n, title: title, result: result)));
    } else {
      final day = args.day!;
      final report = await store.recordSpecial(day, result);
      _emit(result.served
          ? RunOutcome(Routes.orderUp,
              OrderUpArgs(mode: PlayMode.special, day: day, title: title, result: result, report: report))
          : RunOutcome(Routes.slumped, SlumpedArgs(mode: PlayMode.special, day: day, title: title, result: result)));
    }
  }

  Future<void> _endRush() async {
    if (_ended) return;
    phase = RunPhase.done;
    _stop();
    paused = false;
    countdownLeft = null;
    notifyListeners();
    final summary = rush!.summary(
      longestFlow: _rushFlow,
      sugarRushes: _rushSugar,
      goldenNeat: _rushGolden,
      neat: _rushNeat,
    );
    final report = await store.recordRush(summary);
    _emit(RunOutcome(
      Routes.closing,
      ClosingArgs(summary: summary, report: report, newBestCakes: report.newBestCakes, newBestPoints: report.newBestPoints),
    ));
  }

  /// The last outcome handed to [onOutcome] (tests read it).
  RunOutcome? outcome;

  void _emit(RunOutcome o) {
    outcome = o;
    onOutcome?.call(o);
  }

  @override
  void dispose() {
    _setLoop(null);
    _ticker.dispose();
    hud.dispose();
    super.dispose();
  }
}

/// The three first-cake coach steps of [cake] in the order the line reaches
/// them: the first pink mark's start, the first mint mark's start and the
/// first gap between two marks (the earlier mark's end).
List<CoachStep> coachStepsFor(CakeSpec cake) {
  final marks = cake.marks;
  final out = <CoachStep>[];
  for (final m in marks) {
    if (m.frosting == Frosting.pink) {
      out.add(CoachStep(m.t0, CoachNeed.pink, 'Hold your left thumb for pink'));
      break;
    }
  }
  for (final m in marks) {
    if (m.frosting == Frosting.mint) {
      out.add(CoachStep(m.t0, CoachNeed.mint, 'Right thumb for mint'));
      break;
    }
  }
  for (var i = 0; i + 1 < marks.length; i++) {
    if (marks[i + 1].t0 - marks[i].t1 > 1e-6) {
      out.add(CoachStep(marks[i].t1, CoachNeed.lift, 'Lift between marks'));
      break;
    }
  }
  out.sort((a, b) => a.time.compareTo(b.time));
  return out;
}

/// How far the bags have swapped at cake time [t]: 0 = pink bag on the
/// left, 1 = swapped. The bags arc past each other for 0.6 s and land
/// exactly on the bell, the instant the engine swaps the colours, so the
/// bag under each thumb always matches what that thumb pipes (GDD §2.2,
/// motion table "Bag swap"). With [calm] they jump at the bell.
double bagSwapAt(CakeSpec cake, double t, {bool calm = false}) {
  var state = 0.0;
  for (final b in cake.bells) {
    final start = b - 0.6, end = b;
    if (t >= end) {
      state = 1 - state;
    } else if (t > start) {
      final p = calm ? 0.0 : (t - start) / (end - start);
      final eased = p < 0.5 ? 4 * p * p * p : 1 - math.pow(-2 * p + 2, 3) / 2; // easeInOutCubic
      return state == 0 ? eased : 1 - eased;
    }
  }
  return state;
}
