import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:swirl_hour/app.dart';
import 'package:swirl_hour/audio/sfx.dart';
import 'package:swirl_hour/data/pantry_catalog.dart';
import 'package:swirl_hour/data/progress_store.dart';
import 'package:swirl_hour/engine/orders.dart';
import 'package:swirl_hour/game/run_controller.dart';
import 'package:swirl_hour/screens/back_room_screen.dart';
import 'package:swirl_hour/screens/order_books_screen.dart';
import 'package:swirl_hour/screens/order_card_screen.dart';
import 'package:swirl_hour/screens/pantry_screen.dart';
import 'package:swirl_hour/screens/piping/piping_screen.dart';
import 'package:swirl_hour/screens/piping_lessons_screen.dart';
import 'package:swirl_hour/screens/privacy_note_screen.dart';
import 'package:swirl_hour/screens/results/cake_slumped_screen.dart';
import 'package:swirl_hour/screens/results/closing_time_screen.dart';
import 'package:swirl_hour/screens/results/order_up_screen.dart';
import 'package:swirl_hour/screens/ribbons_screen.dart';
import 'package:swirl_hour/screens/shop_front_screen.dart';
import 'package:swirl_hour/screens/splash_screen.dart';
import 'package:swirl_hour/screens/window_screen.dart';

import 'flow_helpers.dart';

/// Hub → Order Books → Order Card [n] → Start Piping.
Future<void> openOrder(WidgetTester tester, int n) async {
  await tapSem(tester, 'Order Books, next order $n');
  expect(find.byType(OrderBooksScreen), findsOneWidget);
  await tapSem(tester, 'Fig. $n · ${orderInfo(n).title}, 0 of 3 swirls, pipe here');
  expect(find.byType(OrderCardScreen), findsOneWidget);
  if (find.text('Got it').evaluate().isNotEmpty) await tapText(tester, 'Got it');
  await startPiping(tester);
  expect(find.byType(PipingScreen), findsOneWidget);
}

void main() {
  setUpAll(() => Audio.disabled = true);

  testWidgets('splash opens the Shop Front', (tester) async {
    final store = await memStore();
    tester.view.physicalSize = phone;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(SwirlHourApp(store: store));
    expect(find.byType(SplashScreen), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byType(SplashScreen), findsNothing);
    expect(find.byType(ShopFrontScreen), findsOneWidget);
    expect(find.text('Sprinkleforge Bakery'), findsOneWidget);
  });

  testWidgets('order 1: coach, perfect run with the pads, Order Up!, Next Order', (tester) async {
    final h = tester.ensureSemantics();
    final store = await memStore();
    await pumpApp(tester, store);
    await openOrder(tester, 1);
    final c = controllerOf(tester);
    expect(c.coachSteps, hasLength(3));

    // Real pointer gestures on the thumb pads, one 16 ms frame at a time.
    final size = tester.view.physicalSize;
    final leftPad = Offset(size.width * 0.25, size.height * 0.85);
    final rightPad = Offset(size.width * 0.75, size.height * 0.85);
    TestGesture? l, r;
    Future<void> hold(bool wantL, bool wantR) async {
      if (wantL && l == null) l = await tester.startGesture(leftPad, pointer: 11);
      if (!wantL && l != null) {
        await l!.up();
        l = null;
      }
      if (wantR && r == null) r = await tester.startGesture(rightPad, pointer: 12);
      if (!wantR && r != null) {
        await r!.up();
        r = null;
      }
    }

    final coachLines = <String>{};
    var guard = 0;
    while (c.phase != RunPhase.done && guard++ < 5000) {
      if (c.coach != null) coachLines.add(c.coach!.line);
      final (pl, pr) = perfectPads(c);
      await hold(pl, pr);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await hold(false, false);
    await tester.pumpAndSettle();
    expect(coachLines, {'Hold your left thumb for pink', 'Lift between marks', 'Right thumb for mint'});

    expect(find.byType(OrderUpScreen), findsOneWidget);
    expect(find.text('Order Up!'), findsOneWidget);
    final rec = store.order(1)!;
    expect(rec.stars, 3);
    expect(rec.best, greaterThan(0));
    expect(store.tips, greaterThanOrEqualTo(25)); // 3 swirls + first serve
    expect(find.text('+${store.tips} tips'), findsWidgets);
    expect(store.coachDone, isTrue);
    expect(store.window, hasLength(1));

    await tapSem(tester, 'Next Order');
    expect(find.byType(OrderCardScreen), findsOneWidget);
    expect(find.text('for ${orderInfo(2).customer}'), findsOneWidget);
    // Back from the new card goes to the books, then the hub.
    await systemBack(tester);
    expect(find.byType(OrderBooksScreen), findsOneWidget);
    await systemBack(tester);
    expect(find.byType(ShopFrontScreen), findsOneWidget);
    expect(find.text("Next: 2 · ${orderInfo(2).title}"), findsOneWidget);
    h.dispose();
  });

  testWidgets('a slumped run reaches Cake Slumped, then Try Again', (tester) async {
    final h = tester.ensureSemantics();
    final store = await memStore(served: 1);
    await pumpApp(tester, store);
    await openOrder(tester, 2);
    final first = controllerOf(tester);
    await driveRun(tester, perfect: (_) => false);
    expect(find.byType(CakeSlumpedScreen), findsOneWidget);
    expect(find.text('Cake Slumped'), findsOneWidget);
    expect(store.order(2), isNull);
    final tips = store.tips;

    await tapSem(tester, 'Try Again', settle: false);
    expect(find.byType(PipingScreen), findsOneWidget);
    final again = controllerOf(tester);
    expect(identical(again, first), isFalse);
    expect(again.run.time, lessThan(0.5));
    await driveRun(tester);
    expect(find.byType(OrderUpScreen), findsOneWidget);
    expect(store.order(2)!.stars, 3);
    expect(store.tips, greaterThan(tips));
    h.dispose();
  });

  testWidgets("after order 5 the chalkboard opens Today's Special; serving it lights a candle", (tester) async {
    final h = tester.ensureSemantics();
    final store = await memStore(served: 4);
    await pumpApp(tester, store);
    expect(find.text('Opens after\norder 5'), findsOneWidget);
    await tapSem(tester, "Today's Special, opens after order 5");
    expect(find.byType(ShopFrontScreen), findsOneWidget);

    await openOrder(tester, 5);
    await driveRun(tester);
    expect(find.byType(OrderUpScreen), findsOneWidget);
    await tapSem(tester, 'Shop Front');
    expect(find.byType(ShopFrontScreen), findsOneWidget);
    expect(find.text('Opens after\norder 5'), findsNothing);

    await tapSem(tester, "Today's Special, 0 candle streak");
    expect(find.byType(OrderCardScreen), findsOneWidget);
    expect(find.text("Today's Special"), findsWidgets);
    await startPiping(tester);
    await driveRun(tester);
    expect(find.byType(OrderUpScreen), findsOneWidget);
    expect(find.text('Streak: 1 candle!'), findsOneWidget);
    expect(store.special.streak, 1);
    expect(store.special.dayBest, greaterThan(0));
    // Android back on a Special win goes to the Shop Front.
    await systemBack(tester);
    expect(find.byType(ShopFrontScreen), findsOneWidget);
    expect(find.text('1 candle'), findsOneWidget);
    expect(find.text('Piped today'), findsOneWidget);
    h.dispose();
  });

  testWidgets('after order 9 the bell opens Lunch Rush; clock-out reaches Closing Time and saves the best', (tester) async {
    final h = tester.ensureSemantics();
    final store = await memStore(served: 8);
    await pumpApp(tester, store);
    expect(find.text('Opens after\norder 9'), findsOneWidget);
    await openOrder(tester, 9);
    await driveRun(tester);
    await tapSem(tester, 'Shop Front');
    expect(find.text('Opens after\norder 9'), findsNothing);

    await tapSem(tester, 'Lunch Rush, best 0 cakes');
    expect(find.byType(OrderCardScreen), findsOneWidget);
    await startPiping(tester);
    // Serve three cakes perfectly, then let the clock run out.
    await driveRun(tester, perfect: (c) => (c.rush?.served ?? 0) < 3);
    expect(find.byType(ClosingTimeScreen), findsOneWidget);
    expect(find.text('Closing Time'), findsOneWidget);
    expect(store.rush.bestCakes, 3);
    expect(store.rush.bestPoints, greaterThan(0));
    await systemBack(tester);
    expect(find.byType(ShopFrontScreen), findsOneWidget);
    expect(find.text('Best: 3 cakes'), findsOneWidget);
    h.dispose();
  });

  testWidgets('Pantry: buy and equip with earned tips; ribbons are marked seen', (tester) async {
    final h = tester.ensureSemantics();
    final store = await memStore(served: 3);
    final tips = store.tips;
    expect(tips, greaterThanOrEqualTo(60));
    await pumpApp(tester, store);
    expect(find.text('new'), findsOneWidget);

    await tapSem(tester, 'Tip jar, $tips tips');
    expect(find.byType(PantryScreen), findsOneWidget);
    await tester.tap(sem('Buy').first);
    await tester.pumpAndSettle();
    expect(find.text('Buy Star Tip for 60 tips?'), findsOneWidget);
    await tapSem(tester, 'Yes');
    expect(store.owned, contains('tip_star'));
    expect(store.tips, tips - 60);
    await tapSem(tester, 'Equip');
    expect(store.equipped(PantryCategory.tips), 'tip_star');
    await systemBack(tester);
    expect(find.byType(ShopFrontScreen), findsOneWidget);
    expect(sem('Tip jar, ${tips - 60} tips'), findsOneWidget);

    final got = store.ribbons.length;
    expect(store.unseenRibbons, greaterThan(0));
    await tapSem(tester, 'Ribbon board, $got of 24 ribbons');
    expect(find.byType(RibbonsScreen), findsOneWidget);
    expect(store.unseenRibbons, 0);
    await systemBack(tester);
    expect(find.text('new'), findsNothing);
    h.dispose();
  });

  testWidgets('Back Room toggles save; Wipe the Counter clears progress and keeps settings', (tester) async {
    final h = tester.ensureSemantics();
    final store = await memStore(served: 6);
    await pumpApp(tester, store);
    await tapSem(tester, 'Apron hook, the Back Room');
    expect(find.byType(BackRoomScreen), findsOneWidget);
    await tapSem(tester, 'Sound');
    await tapSem(tester, 'Vibration');
    expect(store.sound, isFalse);
    expect(store.vibration, isFalse);
    expect(store.music, isTrue);

    await tapSem(tester, 'Wipe the Counter');
    await tapSem(tester, 'Wipe It');
    expect(find.byType(ShopFrontScreen), findsOneWidget);
    expect(find.text("Next: 1 · ${orderInfo(1).title}"), findsOneWidget);
    expect(find.text('0 / 138'), findsOneWidget);
    expect(store.tips, 0);
    expect(store.ribbons, isEmpty);
    expect(store.window, isEmpty);
    expect(store.sound, isFalse);
    expect(store.vibration, isFalse);
    expect(store.calmMotion, isTrue);
    // The wiped hub is the only route: back leaves the app.
    expect(tester.state<NavigatorState>(find.byType(Navigator)).canPop(), isFalse);
    h.dispose();
  });

  testWidgets('progress survives a reload (saved prefs, rebuilt app)', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final h = tester.ensureSemantics();
    final store = await ProgressStore.load();
    await store.setCalmMotion(true);
    await store.markTechSeen(1);
    await pumpApp(tester, store);
    await openOrder(tester, 1);
    await driveRun(tester);
    expect(find.byType(OrderUpScreen), findsOneWidget);
    await tapSem(tester, 'Shop Front');
    expect(find.byType(ShopFrontScreen), findsOneWidget);
    final tips = store.tips;
    await store.setMusic(false);

    // A fresh app on a store read back from the same prefs.
    await tester.pumpWidget(const SizedBox());
    final again = await ProgressStore.load();
    expect(identical(again, store), isFalse);
    await pumpApp(tester, again);
    expect(find.text("Next: 2 · ${orderInfo(2).title}"), findsOneWidget);
    expect(again.order(1)!.stars, 3);
    expect(again.tips, tips);
    expect(again.window, hasLength(1));
    expect(again.coachDone, isTrue);
    expect(again.music, isFalse);
    expect(again.calmMotion, isTrue);
    h.dispose();
  });

  group('Android back', () {
    testWidgets('every screen goes where the GDD says', (tester) async {
      final h = tester.ensureSemantics();
      final exits = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'SystemNavigator.pop') exits.add(call.method);
        return null;
      });
      addTearDown(() => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(SystemChannels.platform, null));
      final store = await memStore(served: 10);
      await pumpApp(tester, store);

      Future<void> roundTrip(String hubLabel, Type screen) async {
        await tapSem(tester, hubLabel);
        expect(find.byType(screen), findsOneWidget, reason: hubLabel);
        await systemBack(tester);
        expect(find.byType(ShopFrontScreen), findsOneWidget, reason: 'back from $screen');
      }

      await roundTrip('The Window, ${store.window.length} cakes', WindowScreen);
      await roundTrip('Tip jar, ${store.tips} tips', PantryScreen);
      await roundTrip('Ribbon board, ${store.ribbons.length} of 24 ribbons', RibbonsScreen);
      await roundTrip("Today's Special, 0 candle streak", OrderCardScreen);
      await roundTrip('Lunch Rush, best 0 cakes', OrderCardScreen);
      await roundTrip('Order Books, next order 11', OrderBooksScreen);

      // Back Room → Piping Lessons / Privacy Note → Back Room → Shop Front.
      await tapSem(tester, 'Apron hook, the Back Room');
      await tapSem(tester, 'Piping Lessons', settle: false);
      expect(find.byType(PipingLessonsScreen), findsOneWidget);
      await systemBack(tester, settle: false);
      await tester.pumpAndSettle();
      expect(find.byType(BackRoomScreen), findsOneWidget);
      await tapSem(tester, 'Privacy Note');
      expect(find.byType(PrivacyNoteScreen), findsOneWidget);
      await systemBack(tester);
      expect(find.byType(BackRoomScreen), findsOneWidget);
      // The wipe dialog: back keeps everything.
      await tapSem(tester, 'Wipe the Counter');
      expect(find.text('Wipe It'), findsOneWidget);
      await systemBack(tester);
      expect(find.text('Wipe It'), findsNothing);
      expect(store.order(1), isNotNull);
      await systemBack(tester);
      expect(find.byType(ShopFrontScreen), findsOneWidget);

      // Window full view: back closes it.
      await tapSem(tester, 'The Window, ${store.window.length} cakes');
      final newest = store.window.first;
      await tapSem(tester, '${newest.title}, ${newest.stars} of 3 swirls');
      expect(sem('Next cake'), findsWidgets);
      await systemBack(tester);
      expect(find.byType(WindowScreen), findsOneWidget);
      await systemBack(tester);
      expect(find.byType(ShopFrontScreen), findsOneWidget);

      // Order Card (campaign) → Order Books.
      await tapSem(tester, 'Order Books, next order 11');
      await tapSem(tester, 'Fig. 11 · ${orderInfo(11).title}, 0 of 3 swirls, pipe here');
      await systemBack(tester);
      expect(find.byType(OrderBooksScreen), findsOneWidget);

      // Piping → Whisk Break; back again carries on (countdown); the leave
      // question: back closes it.
      await tapSem(tester, 'Fig. 11 · ${orderInfo(11).title}, 0 of 3 swirls, pipe here');
      await startPiping(tester);
      final c = controllerOf(tester);
      await systemBack(tester, settle: false);
      expect(c.paused, isTrue);
      expect(find.text('Whisk Break'), findsOneWidget);
      await tapText(tester, 'Back to the Shop', settle: false);
      expect(find.text("Leave this cake? It won't count."), findsOneWidget);
      await systemBack(tester, settle: false);
      expect(find.text("Leave this cake? It won't count."), findsNothing);
      expect(find.text('Whisk Break'), findsOneWidget);
      await systemBack(tester, settle: false); // Carry On: the 1 s "Ready"
      for (var i = 0; i < 50; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(c.paused, isFalse);
      expect(find.byType(PipingScreen), findsOneWidget);

      // Cake Slumped → Order Card.
      await driveRun(tester, perfect: (_) => false);
      expect(find.byType(CakeSlumpedScreen), findsOneWidget);
      await systemBack(tester);
      expect(find.byType(OrderCardScreen), findsOneWidget);
      expect(find.text('for ${orderInfo(11).customer}'), findsOneWidget);

      // Order Up! → Order Books.
      await startPiping(tester);
      await driveRun(tester);
      expect(find.byType(OrderUpScreen), findsOneWidget);
      await systemBack(tester);
      expect(find.byType(OrderBooksScreen), findsOneWidget);
      await systemBack(tester);
      expect(find.byType(ShopFrontScreen), findsOneWidget);

      // Lunch Rush: back opens the Whisk Break; Back to the Shop → Closing
      // Time; back → Shop Front.
      await tapSem(tester, 'Lunch Rush, best 0 cakes');
      await startPiping(tester);
      final rc = controllerOf(tester);
      await systemBack(tester, settle: false);
      expect(rc.paused, isTrue);
      expect(find.text('Start Over'), findsNothing);
      await tapText(tester, 'Back to the Shop', settle: false);
      await tester.pumpAndSettle();
      expect(find.byType(ClosingTimeScreen), findsOneWidget);
      await systemBack(tester);
      expect(find.byType(ShopFrontScreen), findsOneWidget);

      // The Shop Front leaves the app.
      expect(exits, isEmpty);
      await systemBack(tester);
      expect(exits, ['SystemNavigator.pop']);
      h.dispose();
    });
  });
}
