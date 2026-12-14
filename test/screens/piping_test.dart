import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swirl_hour/audio/sfx.dart';
import 'package:swirl_hour/data/progress_store.dart';
import 'package:swirl_hour/data/store_scope.dart';
import 'package:swirl_hour/engine/model.dart';
import 'package:swirl_hour/game/run_controller.dart';
import 'package:swirl_hour/routes.dart';
import 'package:swirl_hour/screens/piping/piping_screen.dart';
import 'package:swirl_hour/screens/piping_lessons_screen.dart';

const _w = 390.0, _h = 844.0;
const _leftPad = Offset(_w * 0.25, _h * 0.85);
const _rightPad = Offset(_w * 0.75, _h * 0.85);
const _frame = Duration(milliseconds: 16);

/// Result routes land here so the test can read the args.
Object? lastArgs;

Route<dynamic> _routes(RouteSettings s) {
  lastArgs = s.arguments;
  return MaterialPageRoute(
    settings: s,
    builder: (_) => Scaffold(body: Center(child: Text('route:${s.name}'))),
  );
}

Future<ProgressStore> _store() async {
  final s = ProgressStore.memory();
  await s.setCalmMotion(true);
  return s;
}

Future<void> _pumpPipe(WidgetTester tester, ProgressStore store, PipeArgs args, {int? rushSeed}) async {
  tester.view.physicalSize = const Size(_w, _h);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(StoreScope(
    store: store,
    child: MaterialApp(
      onGenerateRoute: _routes,
      home: PipingScreen(args: args, rushSeed: rushSeed),
    ),
  ));
}

RunController _c(WidgetTester tester) => tester.state<PipingScreenState>(find.byType(PipingScreen)).controller;

/// Fake thumbs: holds pads with real pointer gestures.
class Thumbs {
  Thumbs(this.tester);
  final WidgetTester tester;
  TestGesture? _l, _r;

  Future<void> set(bool left, bool right) async {
    if (left && _l == null) _l = await tester.startGesture(_leftPad, pointer: 11);
    if (!left && _l != null) {
      await _l!.up();
      _l = null;
    }
    if (right && _r == null) _r = await tester.startGesture(_rightPad, pointer: 12);
    if (!right && _r != null) {
      await _r!.up();
      _r = null;
    }
  }

  /// Hold the pads a perfect piper would hold at cake time [t].
  Future<void> perfect(PipingRunView run, double t) async {
    Frosting want = Frosting.none;
    for (final m in run.cake.marks) {
      final end = m.kind == MarkKind.dot ? m.t0 + 0.12 : m.t1;
      if (t >= m.t0 - 0.004 && t < end - 0.004) {
        want = m.frosting;
        break;
      }
    }
    final swapped = run.swappedAt(t);
    switch (want) {
      case Frosting.none:
        await set(false, false);
      case Frosting.cream:
        await set(true, true);
      case Frosting.pink:
        await set(!swapped, swapped);
      case Frosting.mint:
        await set(swapped, !swapped);
    }
  }
}

typedef PipingRunView = ({CakeSpec cake, bool Function(double) swappedAt});

PipingRunView _view(RunController c) => (cake: c.run.cake, swappedAt: c.run.swappedAt);

void main() {
  setUp(() {
    Audio.disabled = true;
    lastArgs = null;
  });

  testWidgets('run starts and the pads pipe', (tester) async {
    final store = await _store();
    await _pumpPipe(tester, store, const PipeArgs.order(2));
    final c = _c(tester);
    expect(find.text('Flow ×0'), findsOneWidget);
    for (var i = 0; i < 30; i++) {
      await tester.pump(_frame);
    }
    expect(c.run.time, greaterThan(0.3));
    final thumbs = Thumbs(tester);
    await thumbs.set(true, false);
    await tester.pump(_frame);
    expect(c.padLeft, isTrue);
    expect(c.run.currentFrosting, Frosting.pink);
    await thumbs.set(true, true);
    await tester.pump(_frame);
    expect(c.run.currentFrosting, Frosting.cream);
    await thumbs.set(false, true);
    await tester.pump(_frame);
    expect(c.run.currentFrosting, Frosting.mint);
    // A touch above the pad zone does nothing.
    await thumbs.set(false, false);
    final g = await tester.startGesture(const Offset(_w * 0.25, _h * 0.3), pointer: 9);
    await tester.pump(_frame);
    expect(c.padLeft, isFalse);
    await g.up();
    await tester.pump(_frame);
    expect(c.run.piped, isNotEmpty);
  });

  testWidgets('Whisk Break freezes time and clears held pads', (tester) async {
    final store = await _store();
    await _pumpPipe(tester, store, const PipeArgs.order(2));
    final c = _c(tester);
    final thumbs = Thumbs(tester);
    await thumbs.set(true, false);
    for (var i = 0; i < 20; i++) {
      await tester.pump(_frame);
    }
    expect(c.padLeft, isTrue);
    await tester.tap(find.bySemanticsLabel('Whisk Break'));
    await tester.pump(_frame);
    expect(c.paused, isTrue);
    expect(c.padLeft, isFalse);
    expect(find.text('Whisk Break'), findsOneWidget);
    expect(find.text('Start Over'), findsOneWidget);
    final t = c.run.time;
    for (var i = 0; i < 30; i++) {
      await tester.pump(_frame);
    }
    expect(c.run.time, t);
    // Carry On: calm motion shows "Ready" for 1 s, then the cake moves.
    await tester.tap(find.text('Carry On'));
    await tester.pump(_frame);
    expect(find.text('Ready'), findsWidgets);
    for (var i = 0; i < 70; i++) {
      await tester.pump(_frame);
    }
    expect(c.paused, isFalse);
    expect(c.run.time, greaterThan(t));
    // The finger held through the pause still does nothing.
    expect(c.padLeft, isFalse);
    await thumbs.set(false, false);
    await thumbs.set(true, false);
    await tester.pump(_frame);
    expect(c.padLeft, isTrue);
    await thumbs.set(false, false);
  });

  testWidgets('Back to the Shop asks first, then leaves', (tester) async {
    final store = await _store();
    await _pumpPipe(tester, store, const PipeArgs.order(2));
    await tester.pump(_frame);
    await tester.tap(find.bySemanticsLabel('Whisk Break'));
    await tester.pump(_frame);
    await tester.tap(find.text('Back to the Shop'));
    await tester.pump(_frame);
    expect(find.text("Leave this cake? It won't count."), findsOneWidget);
    await tester.tap(find.text('Leave'));
    await tester.pump(_frame);
    await tester.pump(_frame);
    expect(find.text('route:${Routes.shop}'), findsOneWidget);
    expect(store.order(2), isNull);
  });

  testWidgets('a perfect scripted run reaches Order Up!', (tester) async {
    final store = await _store();
    await _pumpPipe(tester, store, const PipeArgs.order(2));
    final c = _c(tester);
    final thumbs = Thumbs(tester);
    final end = c.run.cake.endTime;
    var guard = 0;
    while (c.phase != RunPhase.done && guard++ < 4000) {
      await thumbs.perfect(_view(c), c.run.time);
      await tester.pump(_frame);
    }
    await thumbs.set(false, false);
    expect(c.run.time, closeTo(end, 0.02));
    await tester.pump(_frame);
    await tester.pump(_frame);
    expect(find.text('route:${Routes.orderUp}'), findsOneWidget);
    final args = lastArgs! as OrderUpArgs;
    expect(args.order, 2);
    expect(args.result.stars, 3);
    expect(args.result.blobs + args.result.smudges, 0);
    expect(args.report.firstServe, isTrue);
    expect(store.order(2)!.stars, 3);
  });

  testWidgets('a slump reaches Cake Slumped', (tester) async {
    final store = await _store();
    await _pumpPipe(tester, store, const PipeArgs.order(2));
    final c = _c(tester);
    var guard = 0;
    while (c.phase != RunPhase.slumping && guard++ < 4000) {
      await tester.pump(_frame);
    }
    expect(c.run.slumped, isTrue);
    guard = 0;
    while (c.phase != RunPhase.done && guard++ < 200) {
      await tester.pump(_frame);
    }
    await tester.pump(_frame);
    await tester.pump(_frame);
    expect(find.text('route:${Routes.slumped}'), findsOneWidget);
    final args = lastArgs! as SlumpedArgs;
    expect(args.slumped, isTrue);
    expect(args.title, isNotEmpty);
  });

  testWidgets('the order-1 coach pauses at its three points', (tester) async {
    final store = await _store();
    expect(store.coachDone, isFalse);
    await _pumpPipe(tester, store, const PipeArgs.order(1));
    final c = _c(tester);
    expect(c.coachSteps.map((s) => s.need), [CoachNeed.pink, CoachNeed.lift, CoachNeed.mint]);
    final thumbs = Thumbs(tester);
    final seen = <String>[];
    var guard = 0;
    while (c.phase != RunPhase.done && guard++ < 4000) {
      final coach = c.coach;
      if (coach != null && !seen.contains(coach.line)) {
        seen.add(coach.line);
        expect(c.run.time, closeTo(coach.time, 1e-6));
        expect(find.text(coach.line), findsOneWidget);
        // Time stays stopped while the coach waits.
        for (var i = 0; i < 10; i++) {
          await tester.pump(_frame);
        }
        expect(c.run.time, closeTo(coach.time, 1e-6));
      }
      await thumbs.perfect(_view(c), c.run.time);
      await tester.pump(_frame);
    }
    await thumbs.set(false, false);
    expect(seen, ['Hold your left thumb for pink', 'Lift between marks', 'Right thumb for mint']);
    await tester.pump(_frame);
    await tester.pump(_frame);
    expect(find.text('route:${Routes.orderUp}'), findsOneWidget);
    expect((lastArgs! as OrderUpArgs).result.stars, 3);
    expect(store.coachDone, isTrue);
  });

  testWidgets('Lunch Rush runs out the clock into Closing Time', (tester) async {
    final store = await _store();
    await _pumpPipe(tester, store, const PipeArgs.rush(), rushSeed: 12345);
    final c = _c(tester);
    expect(find.text('0:30'), findsOneWidget);
    var guard = 0;
    while (c.phase != RunPhase.done && guard++ < 3000) {
      await tester.pump(const Duration(milliseconds: 33));
    }
    expect(c.rush!.over, isTrue);
    await tester.pump(_frame);
    await tester.pump(_frame);
    expect(find.text('route:${Routes.closing}'), findsOneWidget);
    final args = lastArgs! as ClosingArgs;
    expect(args.summary.served, 0);
    expect(args.summary.seconds, closeTo(30, 0.05));
  });

  testWidgets('Piping Lessons shows feedback for a scripted press', (tester) async {
    tester.view.physicalSize = const Size(_w, _h);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final store = await _store();
    await tester.pumpWidget(StoreScope(store: store, child: const MaterialApp(home: PipingLessonsScreen())));
    expect(find.text('Pink and mint'), findsOneWidget);
    expect(find.text('Fig. A · Left thumb pink, right thumb mint. Lift between marks.'), findsOneWidget);
    expect(find.text('Try it on the strip below.'), findsOneWidget);
    final s = tester.state<PipingLessonsScreenState>(find.byType(PipingLessonsScreen));
    final thumbs = Thumbs(tester);
    var guard = 0;
    while (s.strip.run.time < 2.6 && guard++ < 1000) {
      final t = s.strip.run.time;
      await thumbs.set(t >= 1.6 && t < 2.4, false);
      await tester.pump(_frame);
    }
    await thumbs.set(false, false);
    await tester.pump(_frame);
    expect(s.strip.neat, 1);
    expect(find.text('Neat!'), findsOneWidget);
    // Next lesson.
    await tester.tap(find.bySemanticsLabel('Next lesson'));
    await tester.pump(_frame);
    expect(find.text('Cream'), findsOneWidget);
    expect(find.text('Fig. B · Both thumbs together pipe cream.'), findsOneWidget);
  });
}
