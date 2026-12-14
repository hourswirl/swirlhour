import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swirl_hour/app.dart';
import 'package:swirl_hour/data/progress_store.dart';
import 'package:swirl_hour/engine/model.dart';
import 'package:swirl_hour/game/run_controller.dart';
import 'package:swirl_hour/screens/piping/piping_screen.dart';

import '../data/helpers.dart';

const phone = Size(390, 844);
const small = Size(360, 640);
const large = Size(430, 932);

/// A memory store with calm motion on (no endless ambient loops) and
/// orders 1..[served] already served with 3 swirls.
Future<ProgressStore> memStore({int served = 0, bool calm = true}) async {
  final s = ProgressStore.memory();
  await s.setCalmMotion(calm);
  await serveOrders(s, served);
  return s;
}

Future<void> serveOrders(ProgressStore s, int upTo, {int from = 1}) async {
  for (var n = from; n <= upTo; n++) {
    await s.recordOrder(n, cake(stars: 3, points: 1000 + n), now: DateTime.now());
  }
}

/// Pumps the whole app (from the splash unless [route] is given) at [size].
Future<void> pumpApp(WidgetTester tester, ProgressStore store, {Size size = phone, String? route}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    route == null ? SwirlHourApp(key: UniqueKey(), store: store) : SwirlHourApp(key: UniqueKey(), store: store, initialRoute: route),
  );
  await tester.pumpAndSettle();
}

Finder sem(String label) => find.bySemanticsLabel(label);

Future<void> tapSem(WidgetTester tester, String label, {bool settle = true}) async {
  final f = sem(label);
  await tester.ensureVisible(f);
  await tester.pumpAndSettle();
  await tester.tap(f);
  await settleOrPump(tester, settle);
}

Future<void> tapText(WidgetTester tester, String text, {bool settle = true}) async {
  final f = find.text(text);
  await tester.ensureVisible(f.first);
  if (settle) await tester.pumpAndSettle();
  await tester.tap(f.first);
  await settleOrPump(tester, settle);
}

/// A screen with a running cake never settles: pump 0.4 s instead.
Future<void> settleOrPump(WidgetTester tester, bool settle) async {
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    for (var i = 0; i < 25; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
  }
}

/// Start Piping on the Order Card; the run starts.
Future<void> startPiping(WidgetTester tester) => tapText(tester, 'Start Piping', settle: false);

/// Android system back (the engine's popRoute message).
Future<void> systemBack(WidgetTester tester, {bool settle = true}) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    'flutter/navigation',
    const JSONMethodCodec().encodeMethodCall(const MethodCall('popRoute')),
    (_) {},
  );
  await settleOrPump(tester, settle);
}

RunController controllerOf(WidgetTester tester) =>
    tester.state<PipingScreenState>(find.byType(PipingScreen)).controller;

/// The pads a perfect piper holds at the run's current time.
(bool, bool) perfectPads(RunController c) {
  final run = c.run;
  final t = run.time;
  var want = Frosting.none;
  for (final m in run.cake.marks) {
    final end = m.kind == MarkKind.dot ? m.t0 + 0.12 : m.t1;
    if (t >= m.t0 - 0.004 && t < end - 0.004) {
      want = m.frosting;
      break;
    }
  }
  final swapped = run.swappedAt(t);
  return switch (want) {
    Frosting.none => (false, false),
    Frosting.cream => (true, true),
    Frosting.pink => (!swapped, swapped),
    Frosting.mint => (swapped, !swapped),
  };
}

/// Drives the current run with [RunController.step] until it ends, then lets
/// the result route settle. [perfect] decides per step whether the perfect
/// pads are held (otherwise no pads: the cake slumps or is refused).
Future<void> driveRun(WidgetTester tester, {bool Function(RunController c)? perfect}) async {
  final c = controllerOf(tester);
  final hold = perfect ?? (_) => true;
  var guard = 0;
  while (c.phase != RunPhase.done && guard++ < 200000) {
    final (l, r) = hold(c) ? perfectPads(c) : (false, false);
    c.setPads(l, r);
    c.step(1 / 60);
  }
  expect(c.phase, RunPhase.done);
  await tester.pumpAndSettle();
}

/// Every string painted on screen (Text and Text.rich).
List<String> shownText(WidgetTester tester) => [
  for (final r in tester.widgetList<RichText>(find.byType(RichText))) r.text.toPlainText(),
];

bool navigatorCanPop(WidgetTester tester) => tester.state<NavigatorState>(find.byType(Navigator).first).canPop();
