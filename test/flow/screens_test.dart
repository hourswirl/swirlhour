import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swirl_hour/app.dart';
import 'package:swirl_hour/audio/sfx.dart';
import 'package:swirl_hour/data/progress_store.dart';
import 'package:swirl_hour/engine/model.dart';
import 'package:swirl_hour/engine/orders.dart';
import 'package:swirl_hour/routes.dart';

import '../data/helpers.dart';
import 'flow_helpers.dart';

// ------------------------------------------------------------------ copy

/// Banned UI words (GDD §11). "Shop" and "Score" are banned alone; the
/// copy-sheet phrases below are allowed, as is the proper noun "Google Play"
/// in the Privacy Note.
final banned = RegExp(r'\b(Play|Settings|Level|Game Over|Menu|Home|Achievements|Coins|Tally|Score|Shop)\b');
const allowedPhrases = ['Google Play', 'Shop Front', 'Back to the Shop'];

/// Names from before the rename that must never come back.
final leftovers = RegExp(r'pipe ?up|pipe_up|rosette|rush hour', caseSensitive: false);

String? copyProblem(String text) {
  if (leftovers.hasMatch(text)) return 'old name in "$text"';
  var t = text;
  for (final a in allowedPhrases) {
    t = t.replaceAll(a, '');
  }
  return banned.hasMatch(t) ? 'banned word in "$text"' : null;
}

/// Every painted string plus every Semantics label on screen.
List<String> screenCopy(WidgetTester tester) => [
  ...shownText(tester),
  for (final s in tester.widgetList<Semantics>(find.byType(Semantics)))
    if (s.properties.label != null) s.properties.label!,
];

void expectCleanCopy(WidgetTester tester, String where) {
  for (final t in screenCopy(tester)) {
    expect(copyProblem(t), isNull, reason: where);
  }
}

// ------------------------------------------------------------------ content

/// The order with the longest title (worst case for wrapping).
final int longOrder = () {
  var best = 1;
  for (final o in orders) {
    if (o.title.length + o.customer.length > orderInfo(best).title.length + orderInfo(best).customer.length) {
      best = o.number;
    }
  }
  return best;
}();

/// Everything served, big numbers, a Special, a Lunch Rush best, ribbons.
Future<ProgressStore> richStore() async {
  final s = ProgressStore.memory();
  await s.setCalmMotion(true);
  for (var n = 1; n <= orderCount; n++) {
    await s.recordOrder(n, cake(stars: n.isEven ? 3 : 2, points: 99000 + n, golden: 3), now: DateTime(2026, 11, 1 + n % 28));
  }
  await s.recordSpecial(DateTime.now(), cake(stars: 3, points: 123456));
  await s.recordRush(rushRun(served: 55, points: 987654, golden: 9, sugarRushes: 12));
  s.debugGiveTips(1234567);
  for (final id in ['tip_star', 'stand_glass', 'spr_stars', 'awn_mint']) {
    await s.buy(id);
  }
  return s;
}

const _bigReport = ResultReport(
  tipsEarned: 1234,
  tipLines: [
    TipLine(TipSource.swirls, 3, 15),
    TipLine(TipSource.golden, 12, 36),
    TipLine(TipSource.firstServe, 1, 10),
    TipLine(TipSource.firstSpecialToday, 1, 15),
  ],
  newBest: true,
  firstServe: true,
  addedToWindow: true,
  newRibbons: ['first_slice', 'neat_hand', 'flawless', 'cherry50', 'all3_all', 'shop_all'],
  streak: 12,
  previousStreak: 11,
  firstSpecialToday: true,
);

RunResult _bigCake({int stars = 3, RunEnd? end}) => cake(
  stars: stars,
  end: end,
  points: 1234567,
  golden: 12,
  neat: 333,
  longestFlow: 299,
  sugarRushes: 9,
  smudges: end == RunEnd.slumped ? 3 : 0,
  piped: const [PipedRun(1.6, 2.4, Frosting.pink), PipedRun(3, 4, Frosting.mint), PipedRun(5, 6, Frosting.cream)],
);

final _closing = ClosingArgs(
  summary: rushRun(served: 55, points: 1234567, golden: 40, sugarRushes: 30, longestFlow: 450),
  report: const ResultReport(
    tipsEarned: 999,
    tipLines: [
      TipLine(TipSource.rushCakes, 55, 110),
      TipLine(TipSource.golden, 40, 120),
      TipLine(TipSource.milestone, 30, 35),
      TipLine(TipSource.milestone, 40, 45),
      TipLine(TipSource.milestone, 50, 60),
    ],
    milestones: [30, 40, 50],
    milestonesReached: [5, 10, 15, 20, 30, 40, 50],
    newBestCakes: true,
    newBestPoints: true,
    newBest: true,
    newRibbons: ['rush10', 'rush25', 'rush40', 'cakes100'],
  ),
  newBestCakes: true,
  newBestPoints: true,
);

/// A screen to pump: the route, its arguments, and whether it never settles
/// (a cake or practice strip is moving).
class ScreenCase {
  const ScreenCase(this.name, this.route, [this.args, this.live = false]);
  final String name;
  final String route;
  final Object? args;
  final bool live;
}

List<ScreenCase> screenCases() => [
  const ScreenCase('Shop Front', Routes.shop),
  const ScreenCase('Order Books', Routes.books),
  ScreenCase('Order Card', Routes.orderCard, OrderCardArgs.order(longOrder)),
  const ScreenCase("Order Card (Today's Special)", Routes.orderCard, OrderCardArgs.special()),
  const ScreenCase('Order Card (Lunch Rush)', Routes.orderCard, OrderCardArgs.rush()),
  ScreenCase('Piping', Routes.pipe, PipeArgs.order(longOrder), true),
  const ScreenCase('Piping (Lunch Rush)', Routes.pipe, PipeArgs.rush(), true),
  ScreenCase(
    'Order Up!',
    Routes.orderUp,
    OrderUpArgs(mode: PlayMode.order, order: longOrder, title: orderInfo(longOrder).title, result: _bigCake(), report: _bigReport),
  ),
  ScreenCase(
    "Order Up! (Today's Special)",
    Routes.orderUp,
    OrderUpArgs(mode: PlayMode.special, day: DateTime.now(), title: "Today's Special", result: _bigCake(), report: _bigReport),
  ),
  ScreenCase(
    'Cake Slumped',
    Routes.slumped,
    SlumpedArgs(mode: PlayMode.order, order: longOrder, title: orderInfo(longOrder).title, result: _bigCake(stars: 0, end: RunEnd.slumped)),
  ),
  ScreenCase('Closing Time', Routes.closing, _closing),
  const ScreenCase('The Pantry', Routes.pantry),
  const ScreenCase('The Window', Routes.window),
  const ScreenCase('Ribbons', Routes.ribbons),
  const ScreenCase('The Back Room', Routes.backRoom),
  const ScreenCase('Privacy Note', Routes.privacy),
  const ScreenCase('Piping Lessons', Routes.lessons, null, true),
];

/// Shop Front underneath, then [c] pushed with its arguments.
Future<void> pumpCase(WidgetTester tester, ProgressStore store, ScreenCase c, Size size) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(SwirlHourApp(key: UniqueKey(), store: store, initialRoute: Routes.shop));
  // Without calm motion the hub's ambient loop never settles.
  await settleOrPump(tester, store.calmMotion);
  if (c.route != Routes.shop) {
    tester.state<NavigatorState>(find.byType(Navigator)).pushNamed(c.route, arguments: c.args);
    await settleOrPump(tester, !c.live && store.calmMotion);
  }
}

/// Extra states of a screen that must also fit: tabs, dialogs, overlays.
Future<List<String>> visitStates(WidgetTester tester, ScreenCase c, ProgressStore store) async {
  final seen = <String>[];
  Future<void> check(String state) async {
    expect(tester.takeException(), isNull, reason: '${c.name}: $state');
    seen.addAll(screenCopy(tester));
  }

  await check('first view');
  switch (c.route) {
    case Routes.pantry:
      for (final tab in ['Cake Stands', 'Sprinkles', 'Awnings', 'Piping Tips']) {
        await tapText(tester, tab);
        await check(tab);
      }
      final buy = find.bySemanticsLabel('Buy');
      if (buy.evaluate().isNotEmpty) {
        await tester.tap(buy.first);
        await tester.pumpAndSettle();
        if (find.text('Not yet').evaluate().isNotEmpty) {
          await check('buy dialog');
          await tapSem(tester, 'Not yet');
        }
      }
    case Routes.ribbons:
      await tapText(tester, "Baker's Notebook");
      await check('notebook');
    case Routes.backRoom:
      await tapSem(tester, 'Wipe the Counter');
      await check('wipe dialog');
      await tapSem(tester, 'Keep Everything');
    case Routes.window:
      final first = store.window.first;
      await tapSem(tester, '${first.title}, ${first.stars} of 3 swirls');
      await check('full view');
    case Routes.pipe:
      await tester.tap(find.bySemanticsLabel('Whisk Break'));
      await settleOrPump(tester, false);
      await check('Whisk Break');
      if (c.args is PipeArgs && (c.args! as PipeArgs).mode != PlayMode.rush) {
        await tapText(tester, 'Back to the Shop', settle: false);
        await check('leave question');
      }
    case Routes.lessons:
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.bySemanticsLabel('Next lesson'));
        await settleOrPump(tester, false);
        await check('lesson ${i + 2}');
      }
  }
  return seen;
}

void main() {
  setUpAll(() => Audio.disabled = true);

  group('overflow', () {
    for (final size in [small, large]) {
      for (final rich in [false, true]) {
        for (final c in screenCases()) {
          if (!rich && (c.route == Routes.window || c.route == Routes.orderUp || c.route == Routes.closing)) continue;
          final tag = '${c.name} at ${size.width.toInt()}x${size.height.toInt()} (${rich ? 'rich' : 'fresh'})';
          testWidgets('$tag lays out without overflow', (tester) async {
            final h = tester.ensureSemantics();
            final store = rich ? await richStore() : await memStore();
            await pumpCase(tester, store, c, size);
            await visitStates(tester, c, store);
            h.dispose();
          });
        }
      }
    }

    testWidgets('Order Up! and Closing Time animate without overflow (no calm motion)', (tester) async {
      final store = await richStore();
      await store.setCalmMotion(false);
      for (final c in screenCases().where((c) => c.route == Routes.orderUp || c.route == Routes.closing)) {
        await pumpCase(tester, store, c, small);
        for (var i = 0; i < 120; i++) {
          await tester.pump(const Duration(milliseconds: 50));
          expect(tester.takeException(), isNull, reason: c.name);
        }
      }
    });
  });

  group('copy', () {
    test('the checker itself', () {
      expect(copyProblem('Settings'), isNotNull);
      expect(copyProblem('Shop'), isNotNull);
      expect(copyProblem('Score'), isNotNull);
      expect(copyProblem('Game Over'), isNotNull);
      expect(copyProblem('Pipe Up'), isNotNull);
      expect(copyProblem('Rush Hour'), isNotNull);
      expect(copyProblem('a rosette'), isNotNull);
      expect(copyProblem('Shop Front'), isNull);
      expect(copyProblem('Back to the Shop'), isNull);
      expect(copyProblem("Swirl Hour's Google Play listing"), isNull);
      expect(copyProblem('Pipe Again'), isNull);
    });

    testWidgets('no banned or old words on any screen (fresh and rich)', (tester) async {
      final h = tester.ensureSemantics();
      final all = <String>{};
      for (final rich in [false, true]) {
        for (final c in screenCases()) {
          if (!rich && (c.route == Routes.window || c.route == Routes.orderUp || c.route == Routes.closing)) continue;
          final store = rich ? await richStore() : await memStore(served: 0);
          await pumpCase(tester, store, c, phone);
          all.addAll(await visitStates(tester, c, store));
          await tester.pumpWidget(const SizedBox());
        }
      }
      expect(all.length, greaterThan(200)); // the scan really saw the screens
      for (final t in all) {
        expect(copyProblem(t), isNull);
      }
      // The rating is always "swirls".
      expect(all.any((t) => t.contains('swirls')), isTrue);
      h.dispose();
    });

    test('no banned or old words in any string literal under lib/', () {
      final literal = RegExp(r"'(?:[^'\\]|\\.)*'" '|' r'"(?:[^"\\]|\\.)*"');
      final problems = <String>[];
      final files = Directory('lib').listSync(recursive: true).whereType<File>().where((f) => f.path.endsWith('.dart'));
      expect(files, isNotEmpty);
      for (final f in files) {
        final lines = f.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          final line = lines[i];
          if (leftovers.hasMatch(line)) problems.add('${f.path}:${i + 1}: $line');
          if (line.trimLeft().startsWith('//')) continue;
          for (final m in literal.allMatches(line)) {
            final p = copyProblem(m.group(0)!);
            if (p != null) problems.add('${f.path}:${i + 1}: $p');
          }
        }
      }
      expect(problems, isEmpty, reason: problems.join('\n'));
    });
  });
}
