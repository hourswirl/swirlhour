import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swirl_hour/app.dart';
import 'package:swirl_hour/audio/sfx.dart';
import 'package:swirl_hour/data/progress_store.dart';
import 'package:swirl_hour/engine/model.dart';
import 'package:swirl_hour/routes.dart';
import 'package:swirl_hour/screens/order_books_screen.dart';
import 'package:swirl_hour/screens/order_card_screen.dart';
import 'package:swirl_hour/screens/results/cake_slumped_screen.dart';
import 'package:swirl_hour/screens/results/closing_time_screen.dart';
import 'package:swirl_hour/screens/shop_front_screen.dart';

import '../data/helpers.dart';

const _small = Size(360, 640);
const _large = Size(430, 932);

const _report = ResultReport(
  tipsEarned: 28,
  tipLines: [
    TipLine(TipSource.swirls, 3, 15),
    TipLine(TipSource.golden, 1, 3),
    TipLine(TipSource.firstServe, 1, 10),
  ],
  newBest: true,
  addedToWindow: true,
  newRibbons: ['first_slice', 'neat_hand'],
);

Future<ProgressStore> _store({int served = 0, bool calm = true}) async {
  final s = ProgressStore.memory();
  await s.setCalmMotion(calm);
  for (var n = 1; n <= served; n++) {
    await s.recordOrder(n, cake(stars: 3), now: DateTime.now());
  }
  for (final n in [1, 10, 21, 33]) {
    await s.markTechSeen(n);
  }
  return s;
}

/// Shop Front → Order Books → Order Card(n) → [result], the stack a real run leaves.
Future<NavigatorState> _stack(WidgetTester tester, ProgressStore store,
    {Size size = _small, int order = 3, required String route, required Object args, bool settle = true}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(SwirlHourApp(store: store, initialRoute: Routes.shop));
  if (store.calmMotion) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump(const Duration(milliseconds: 500));
  }
  final nav = tester.state<NavigatorState>(find.byType(Navigator));
  nav.pushNamed(Routes.books, arguments: const BooksArgs());
  nav.pushNamed(Routes.orderCard, arguments: OrderCardArgs.order(order));
  nav.pushNamed(route, arguments: args);
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
  }
  return nav;
}

OrderUpArgs _up(int order, {RunResult? result, ResultReport report = _report}) => OrderUpArgs(
      mode: PlayMode.order,
      order: order,
      title: 'Order $order',
      result: result ?? cake(stars: 3, points: 4210, golden: 1),
      report: report,
    );

void main() {
  setUpAll(() => Audio.disabled = true);

  group('Order Up!', () {
    for (final size in [_small, _large]) {
      testWidgets('renders the reveal and plate at $size', (tester) async {
        final store = await _store(served: 3);
        await _stack(tester, store, size: size, route: Routes.orderUp, args: _up(3));
        expect(find.text('Order Up!'), findsOneWidget);
        expect(find.text('New best!'), findsOneWidget);
        expect(find.text('Off to the window!'), findsOneWidget);
        expect(find.text('+28 tips'), findsOneWidget);
        expect(find.text('3 swirls'), findsOneWidget);
        expect(find.text('1 golden cherry'), findsOneWidget);
        expect(find.text('First serve'), findsOneWidget);
        expect(find.text('First Slice'), findsOneWidget);
        expect(find.text('4,210'), findsOneWidget);
        expect(find.text('Next Order'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('animates swirls one by one without calm motion', (tester) async {
      final store = await _store(served: 3, calm: false);
      await _stack(tester, store, route: Routes.orderUp, args: _up(3), settle: false);
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pumpAndSettle();
      expect(find.text('+28 tips'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Next Order opens the next Order Card over the books', (tester) async {
      final store = await _store(served: 3);
      final nav = await _stack(tester, store, route: Routes.orderUp, args: _up(3));
      await tester.tap(find.text('Next Order'));
      await tester.pumpAndSettle();
      expect(find.byType(OrderCardScreen), findsOneWidget);
      expect(find.text('for Hazel Hare'), findsOneWidget);
      nav.pop();
      await tester.pumpAndSettle();
      expect(find.byType(OrderBooksScreen), findsOneWidget);
    });

    testWidgets('order 46 offers Back to the Books', (tester) async {
      final store = await _store(served: 46);
      await _stack(tester, store, order: 46, route: Routes.orderUp, args: _up(46));
      expect(find.text('Next Order'), findsNothing);
      await tester.tap(find.text('Back to the Books'));
      await tester.pumpAndSettle();
      expect(find.byType(OrderBooksScreen), findsOneWidget);
    });

    testWidgets('Shop Front and Android back route correctly', (tester) async {
      final store = await _store(served: 3);
      final nav = await _stack(tester, store, route: Routes.orderUp, args: _up(3));
      nav.maybePop();
      await tester.pumpAndSettle();
      expect(find.byType(OrderBooksScreen), findsOneWidget);

      nav.pushNamed(Routes.orderUp, arguments: _up(3));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Shop Front'));
      await tester.pumpAndSettle();
      expect(find.byType(ShopFrontScreen), findsOneWidget);
    });

    testWidgets("Today's Special win shows the streak line", (tester) async {
      final store = await _store(served: 6);
      await _stack(
        tester,
        store,
        route: Routes.orderUp,
        args: OrderUpArgs(
          mode: PlayMode.special,
          day: DateTime.now(),
          title: "Today's Special",
          result: cake(stars: 2),
          report: const ResultReport(
            tipsEarned: 25,
            tipLines: [TipLine(TipSource.swirls, 2, 10), TipLine(TipSource.firstSpecialToday, 1, 15)],
            streak: 4,
            previousStreak: 3,
            firstSpecialToday: true,
          ),
        ),
      );
      expect(find.text('Streak: 4 candles!'), findsOneWidget);
      expect(find.text('First serve today'), findsOneWidget);
      expect(find.text('+15 tips'), findsOneWidget);
      expect(find.text('Next Order'), findsNothing);
      expect(find.text('Pipe Again'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('Cake Slumped / Order Refused', () {
    RunResult lost({RunEnd end = RunEnd.slumped, int blobs = 0, int smudges = 0, int dotBlobs = 0, int bellSlips = 0}) =>
        RunResult(
          end: end,
          stars: 0,
          accuracy: 0.41,
          points: 800,
          neat: 4,
          fine: 2,
          blobs: blobs,
          smudges: smudges,
          longestFlow: 3,
          sugarRushes: 0,
          goldenNeat: 0,
          piped: const [PipedRun(1.6, 2.4, Frosting.pink)],
          duration: 12,
          endTime: 30,
          dotBlobs: dotBlobs,
          bellSlips: bellSlips,
        );

    test('hint follows the main cause', () {
      expect(slumpHint(lost(smudges: 5, blobs: 1)), 'Lift your thumb in the gaps');
      expect(slumpHint(lost(blobs: 5, dotBlobs: 4, smudges: 1)), 'Dots are quick taps');
      expect(slumpHint(lost(blobs: 3, smudges: 3, bellSlips: 4)), 'Watch the bell: the bags swap sides');
      expect(slumpHint(lost(blobs: 3, smudges: 3)), 'Follow the dotted marks from edge to edge');
      expect(slumpHint(lost()), 'Follow the dotted marks from edge to edge');
    });

    for (final size in [_small, _large]) {
      testWidgets('renders slumped and refused at $size', (tester) async {
        final store = await _store(served: 3);
        await _stack(
          tester,
          store,
          size: size,
          route: Routes.slumped,
          args: SlumpedArgs(mode: PlayMode.order, order: 3, title: 'Order 3', result: lost(smudges: 6)),
        );
        expect(find.text('Cake Slumped'), findsOneWidget);
        expect(find.text('Lift your thumb in the gaps'), findsOneWidget);
        expect(find.text('Try Again'), findsOneWidget);
        expect(tester.takeException(), isNull);

        final nav = tester.state<NavigatorState>(find.byType(Navigator));
        nav.pushNamed(Routes.slumped,
            arguments: SlumpedArgs(mode: PlayMode.order, order: 3, title: 'Order 3', result: lost(end: RunEnd.refused)));
        await tester.pumpAndSettle();
        expect(find.text('Order Refused'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('Order Card, back and Shop Front route correctly', (tester) async {
      final store = await _store(served: 3);
      final args = SlumpedArgs(mode: PlayMode.order, order: 3, title: 'Order 3', result: lost(smudges: 2));
      final nav = await _stack(tester, store, route: Routes.slumped, args: args);
      await tester.tap(find.text('Order Card'));
      await tester.pumpAndSettle();
      expect(find.byType(OrderCardScreen), findsOneWidget);
      expect(find.text('for the Otter Twins'), findsOneWidget);

      nav.pushNamed(Routes.slumped, arguments: args);
      await tester.pumpAndSettle();
      nav.maybePop();
      await tester.pumpAndSettle();
      expect(find.byType(OrderCardScreen), findsOneWidget);

      nav.pushNamed(Routes.slumped, arguments: args);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Shop Front'));
      await tester.pumpAndSettle();
      expect(find.byType(ShopFrontScreen), findsOneWidget);
    });
  });

  group('Closing Time', () {
    ClosingArgs closing() => ClosingArgs(
          summary: rushRun(served: 12, points: 7340, golden: 2, sugarRushes: 3),
          report: const ResultReport(
            tipsEarned: 55,
            tipLines: [
              TipLine(TipSource.rushCakes, 12, 24),
              TipLine(TipSource.golden, 2, 6),
              TipLine(TipSource.milestone, 10, 15),
            ],
            milestones: [10],
            milestonesReached: [5, 10],
            newBestCakes: true,
            newBest: true,
            newRibbons: ['rush10'],
          ),
          newBestCakes: true,
          newBestPoints: false,
        );

    test('milestones: paid now vs reached', () {
      final lines = milestoneLines(closing()).map((l) => l.text).toList();
      expect(lines, ['5 cakes · reached', '10 cakes · +15 tips']);
    });

    for (final size in [_small, _large]) {
      testWidgets('renders at $size', (tester) async {
        final store = await _store(served: 9);
        await _stack(tester, store, size: size, route: Routes.closing, args: closing());
        expect(find.text('Closing Time'), findsOneWidget);
        expect(find.text('12'), findsOneWidget);
        expect(find.text('Cakes served'), findsOneWidget);
        expect(find.text('Milestones'), findsOneWidget);
        expect(find.text('5 cakes · reached'), findsOneWidget);
        expect(find.text('10 cakes · +15 tips'), findsOneWidget);
        expect(find.text('New best!'), findsOneWidget);
        expect(find.text('+30 tips'), findsNothing); // total is +55 including the milestone
        expect(find.text('+55 tips'), findsOneWidget);
        expect(find.text('Brunch Crowd'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('sign flips without calm motion; back goes to the Shop Front', (tester) async {
      final store = await _store(served: 9, calm: false);
      final nav = await _stack(tester, store, route: Routes.closing, args: closing(), settle: false);
      await tester.pump(const Duration(seconds: 1));
      expect(tester.takeException(), isNull);
      await store.setCalmMotion(true);
      await tester.pumpAndSettle();
      nav.maybePop();
      await tester.pumpAndSettle();
      expect(find.byType(ShopFrontScreen), findsOneWidget);
      expect(find.byType(ClosingTimeScreen), findsNothing);
    });
  });
}
