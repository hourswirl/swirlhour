import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swirl_hour/app.dart';
import 'package:swirl_hour/audio/sfx.dart';
import 'package:swirl_hour/data/progress_store.dart';
import 'package:swirl_hour/engine/model.dart';
import 'package:swirl_hour/routes.dart';
import 'package:swirl_hour/screens/back_room_screen.dart';
import 'package:swirl_hour/screens/order_books_screen.dart';
import 'package:swirl_hour/screens/order_card_screen.dart';
import 'package:swirl_hour/screens/pantry_screen.dart';
import 'package:swirl_hour/screens/ribbons_screen.dart';
import 'package:swirl_hour/screens/shop_front_screen.dart';
import 'package:swirl_hour/screens/window_screen.dart';

import '../data/helpers.dart';

const _small = Size(360, 640);
const _large = Size(430, 932);

Future<ProgressStore> _store({int served = 0, bool calm = true}) async {
  final s = ProgressStore.memory();
  await s.setCalmMotion(calm);
  for (var n = 1; n <= served; n++) {
    await s.recordOrder(n, cake(stars: 3, points: 1000 + n), now: DateTime.now());
  }
  return s;
}

Future<void> _pump(WidgetTester tester, ProgressStore store,
    {Size size = _small, String route = Routes.shop, bool settle = true}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(SwirlHourApp(store: store, initialRoute: route));
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

NavigatorState _nav(WidgetTester tester) => tester.state<NavigatorState>(find.byType(Navigator));

Finder _sem(String label) => find.bySemanticsLabel(label);

void main() {
  setUpAll(() => Audio.disabled = true);

  group('Shop Front', () {
    for (final size in [_small, _large]) {
      testWidgets('fresh store renders with locks at $size', (tester) async {
        final store = await _store();
        await _pump(tester, store, size: size);
        expect(find.text('Sprinkleforge Bakery'), findsOneWidget);
        expect(find.text('Order Books'), findsOneWidget);
        expect(tester.getTopLeft(find.text('Sprinkleforge Bakery')).dy, greaterThanOrEqualTo(0)); // sign on screen
        expect(find.text("Next: 1 · Pip's 7th Birthday"), findsOneWidget);
        expect(find.text('0 / 138'), findsOneWidget);
        expect(find.text('Opens after\norder 5'), findsOneWidget);
        expect(find.text('Opens after\norder 9'), findsOneWidget);
        expect(find.text('Serve a cake with two swirls to fill the window.'), findsOneWidget);
        expect(find.text('0 tips'), findsOneWidget);
        expect(find.text('0/24'), findsOneWidget);
        expect(find.text('new'), findsNothing);
        expect(tester.takeException(), isNull);
      });

      testWidgets('progressed store renders at $size', (tester) async {
        final store = await _store(served: 12);
        await store.recordSpecial(DateTime.now(), cake(stars: 3, points: 2000));
        await store.recordRush(rushRun(served: 6));
        await _pump(tester, store, size: size);
        expect(find.text('Next: 13 · Clover & Quill'), findsOneWidget);
        expect(find.text('${store.totalStars} / 138'), findsOneWidget);
        expect(find.text('Opens after\norder 5'), findsNothing);
        expect(find.text('Opens after\norder 9'), findsNothing);
        expect(find.text('1 candle'), findsOneWidget);
        expect(find.text('Piped today'), findsOneWidget);
        expect(find.text('Best: 6 cakes'), findsOneWidget);
        expect(find.text('new'), findsOneWidget); // ribbons earned, not yet seen
        expect(find.text('Serve a cake with two swirls to fill the window.'), findsNothing);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('ambient motion runs without calm motion', (tester) async {
      final store = await _store(served: 3, calm: false);
      await _pump(tester, store, settle: false);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Sprinkleforge Bakery'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('door shows All orders served after order 46', (tester) async {
      final store = await _store(served: 46);
      expect(store.nextOrder, 47);
      final h = tester.ensureSemantics();
      await _pump(tester, store);
      expect(find.text('All orders served'), findsOneWidget);
      expect(_sem('Order Books, all orders served'), findsOneWidget);
      await tester.tap(_sem('Order Books, all orders served'));
      await tester.pumpAndSettle();
      expect(find.byType(OrderBooksScreen), findsOneWidget);
      expect(find.text('Grand Bake Show'), findsWidgets);
      h.dispose();
    });

    testWidgets('regions navigate and the hub comes back', (tester) async {
      final store = await _store(served: 10);
      final h = tester.ensureSemantics();
      await _pump(tester, store);

      Future<void> visit(String label, Type screen) async {
        await tester.tap(_sem(label));
        await tester.pumpAndSettle();
        expect(find.byType(screen), findsOneWidget, reason: label);
        _nav(tester).pop();
        await tester.pumpAndSettle();
        expect(find.byType(ShopFrontScreen), findsOneWidget);
      }

      await visit('Order Books, next order 11', OrderBooksScreen);
      await visit('The Window, ${store.window.length} cakes', WindowScreen);
      await visit("Today's Special, 0 candle streak", OrderCardScreen);
      await visit('Lunch Rush, best 0 cakes', OrderCardScreen);
      await visit('Tip jar, ${store.tips} tips', PantryScreen);
      await visit('Apron hook, the Back Room', BackRoomScreen);
      expect(find.text('new'), findsOneWidget);
      await visit('Ribbon board, ${store.ribbons.length} of 24 ribbons', RibbonsScreen);
      expect(store.unseenRibbons, 0);
      expect(find.text('new'), findsNothing);
      h.dispose();
    });

    testWidgets('locked chalkboard and bell do not navigate', (tester) async {
      final store = await _store(served: 2);
      final h = tester.ensureSemantics();
      await _pump(tester, store);
      await tester.tap(_sem("Today's Special, opens after order 5"));
      await tester.tap(_sem('Lunch Rush, opens after order 9'));
      await tester.pumpAndSettle();
      expect(find.byType(OrderCardScreen), findsNothing);
      expect(find.byType(ShopFrontScreen), findsOneWidget);
      h.dispose();
    });

    testWidgets('returning to the hub refreshes a broken streak', (tester) async {
      final store = await _store(served: 6);
      await store.recordSpecial(DateTime.now().subtract(const Duration(days: 3)), cake(stars: 2));
      expect(store.special.streak, 1);
      await _pump(tester, store);
      expect(store.special.streak, 0);
      expect(find.text('0 candles'), findsOneWidget);
    });
  });

  group('Splash', () {
    testWidgets('pipes the logo then opens the Shop Front', (tester) async {
      final store = await _store(calm: false);
      tester.view.physicalSize = _small;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(SwirlHourApp(store: store));
      await tester.pump(const Duration(milliseconds: 800));
      expect(find.text('Fig. 1'), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 900));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(ShopFrontScreen), findsOneWidget);
    });

    testWidgets('tap skips', (tester) async {
      final store = await _store();
      await _pump(tester, store, route: Routes.splash, settle: false);
      await tester.tap(find.text('Fig. 1'));
      await tester.pumpAndSettle();
      expect(find.byType(ShopFrontScreen), findsOneWidget);
    });
  });

  group('Order Books', () {
    testWidgets('books lock and unlock from store state', (tester) async {
      final store = await _store(served: 3);
      await _pump(tester, store, route: Routes.books);
      expect(find.text('Birthday Counter'), findsWidgets);
      expect(find.text('Opens after order 9'), findsOneWidget);
      expect(find.text('Opens after order 20'), findsOneWidget);
      expect(find.text('Opens after order 32'), findsOneWidget);
      expect(find.text('pipe here'), findsOneWidget);
      expect(find.text('Fig. 9'), findsOneWidget); // locked: number only
      expect(find.text('9/27'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('a served book opens the next and its tab shows its orders', (tester) async {
      final store = await _store(served: 9);
      await _pump(tester, store, route: Routes.books, size: _large);
      expect(find.text('Opens after order 9'), findsNothing);
      // Opens on the next order's book.
      expect(find.text('Wedding Tiers'), findsWidgets);
      expect(find.text('pipe here'), findsOneWidget);
      await tester.tap(find.text('Birthday Counter').first);
      await tester.pumpAndSettle();
      expect(find.text('pipe here'), findsNothing);
      expect(find.text('Best: 1,001'), findsOneWidget);
    });

    testWidgets('an open plate leads to its Order Card', (tester) async {
      final store = await _store(served: 1);
      await _pump(tester, store, route: Routes.books);
      await tester.tap(find.textContaining("Grandpa Badger's 80th"));
      await tester.pumpAndSettle();
      expect(find.byType(OrderCardScreen), findsOneWidget);
      expect(find.text('for Grandpa Badger'), findsOneWidget);
      expect(find.text('Start Piping'), findsOneWidget);
    });
  });

  group('Order Card', () {
    testWidgets('technique plate shows once and gates Start Piping', (tester) async {
      final store = await _store();
      await _pump(tester, store);
      _nav(tester).pushNamed(Routes.orderCard, arguments: const OrderCardArgs.order(1));
      await tester.pumpAndSettle();
      expect(find.text('Got it'), findsOneWidget);
      expect(find.textContaining('Left thumb pink, right thumb mint.'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Got it'));
      await tester.pumpAndSettle();
      expect(store.techSeen(1), isTrue);
      expect(find.text('Got it'), findsNothing);

      _nav(tester).pop();
      await tester.pumpAndSettle();
      _nav(tester).pushNamed(Routes.orderCard, arguments: const OrderCardArgs.order(1));
      await tester.pumpAndSettle();
      expect(find.text('Got it'), findsNothing);
    });

    testWidgets('order 2 has no technique plate; 10, 21, 33 do', (tester) async {
      final store = await _store(served: 40);
      await _pump(tester, store, size: _large);
      _nav(tester).pushNamed(Routes.orderCard, arguments: const OrderCardArgs.order(2));
      await tester.pumpAndSettle();
      expect(find.text('Got it'), findsNothing);
      expect(find.text('Best: 1,002'), findsOneWidget);
      for (final n in [10, 21, 33]) {
        _nav(tester).pushNamed(Routes.orderCard, arguments: OrderCardArgs.order(n));
        await tester.pumpAndSettle();
        expect(find.text('Got it'), findsOneWidget, reason: 'order $n');
      }
    });

    for (final size in [_small, _large]) {
      testWidgets('Special and Lunch Rush variants render at $size', (tester) async {
        final store = await _store(served: 12);
        await store.recordSpecial(DateTime.now(), cake(stars: 2, points: 2500));
        await store.recordRush(rushRun(served: 1, points: 900));
        await _pump(tester, store, size: size);
        _nav(tester).pushNamed(Routes.orderCard, arguments: const OrderCardArgs.special());
        await tester.pumpAndSettle();
        expect(find.text("Today's Special"), findsOneWidget);
        expect(find.text('One new cake every day. Pipe it on days in a row to light candles.'), findsOneWidget);
        expect(find.text("Today's best: 2,500"), findsOneWidget);
        expect(find.text('1 candle'), findsOneWidget);
        expect(tester.takeException(), isNull);
        _nav(tester).pop();
        await tester.pumpAndSettle();
        _nav(tester).pushNamed(Routes.orderCard, arguments: const OrderCardArgs.rush());
        await tester.pumpAndSettle();
        expect(find.text('Lunch Rush'), findsOneWidget);
        expect(find.text('Beat the clock: every cake you serve buys time. The cakes get faster.'), findsOneWidget);
        expect(find.text('Best: 1 cake'), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets("a Today's Special card left open past midnight moves to the new day", (tester) async {
      addTearDown(() => orderCardClock = DateTime.now);
      final today = DateTime.now();
      orderCardClock = () => today;
      final store = await _store(served: 12);
      await store.recordSpecial(today, cake(stars: 2, points: 2500));
      await _pump(tester, store);
      _nav(tester).pushNamed(Routes.orderCard, arguments: const OrderCardArgs.special());
      await tester.pumpAndSettle();
      expect(find.text("Today's best: 2,500"), findsOneWidget);
      // Midnight passes while the app is in the background.
      orderCardClock = () => today.add(const Duration(days: 1));
      for (final st in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused,
          AppLifecycleState.hidden, AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        tester.binding.handleAppLifecycleStateChanged(st);
      }
      await tester.pumpAndSettle();
      expect(find.text("Today's best: 2,500"), findsNothing, reason: "yesterday's best no longer shows");
      expect(tester.takeException(), isNull);
    });

    testWidgets('every campaign Order Card fits 360x640', (tester) async {
      final store = await _store(served: 46);
      for (final n in [1, 10, 21, 33]) {
        await store.markTechSeen(n);
      }
      await _pump(tester, store);
      for (var n = 1; n <= 46; n++) {
        _nav(tester).pushNamed(Routes.orderCard, arguments: OrderCardArgs.order(n));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'order $n');
        _nav(tester).pop();
        await tester.pumpAndSettle();
      }
    });
  });

  test('sample cake helper is a served result', () {
    expect(cake().end, RunEnd.served);
  });
}
