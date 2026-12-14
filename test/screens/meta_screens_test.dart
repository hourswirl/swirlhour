import 'dart:ui' show Tristate;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swirl_hour/audio/sfx.dart';
import 'package:swirl_hour/data/pantry_catalog.dart';
import 'package:swirl_hour/data/progress_store.dart';
import 'package:swirl_hour/data/store_scope.dart';
import 'package:swirl_hour/engine/model.dart';
import 'package:swirl_hour/routes.dart';
import 'package:swirl_hour/screens/back_room_screen.dart';
import 'package:swirl_hour/screens/pantry_screen.dart';
import 'package:swirl_hour/screens/privacy_note_screen.dart';
import 'package:swirl_hour/screens/ribbons_screen.dart';
import 'package:swirl_hour/screens/window_screen.dart';
import 'package:swirl_hour/theme/theme.dart';
import 'package:swirl_hour/widgets/wipe_dialog.dart';

RunResult _served(int stars, {int points = 4000}) => RunResult(
  end: RunEnd.served,
  stars: stars,
  accuracy: 0.95,
  points: points,
  neat: 20,
  fine: 2,
  blobs: 0,
  smudges: 0,
  longestFlow: 12,
  sugarRushes: 1,
  goldenNeat: 2,
  piped: const [
    PipedRun(1.6, 2.6, Frosting.pink),
    PipedRun(3.0, 4.2, Frosting.mint),
    PipedRun(5.0, 6.0, Frosting.cream),
  ],
  duration: 30,
  endTime: 8,
);

/// A store that has served 14 orders (window cakes, ribbons, tips), owns
/// Star Tip and has unseen ribbons.
Future<ProgressStore> progressed() async {
  final s = ProgressStore.memory();
  for (int n = 1; n <= 14; n++) {
    await s.recordOrder(n, _served(n.isEven ? 3 : 2, points: 3000 + n * 10), now: DateTime(2026, 12, n));
  }
  s.debugGiveTips(100);
  await s.buy('tip_star');
  return s;
}

Route<dynamic> _routes(RouteSettings s) => MaterialPageRoute(
  settings: s,
  builder: (_) => switch (s.name) {
    Routes.privacy => const PrivacyNoteScreen(),
    Routes.lessons => const Scaffold(body: Text('LESSONS ROUTE')),
    Routes.shop => const Scaffold(body: Text('SHOP ROUTE')),
    _ => const Scaffold(body: Text('OTHER ROUTE')),
  },
);

Future<void> pumpScreen(
  WidgetTester tester,
  ProgressStore store,
  Widget screen, {
  Size size = const Size(390, 844),
  bool disableAnimations = false,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    StoreScope(
      store: store,
      child: MaterialApp(
        key: UniqueKey(),
        theme: buildTheme(),
        onGenerateRoute: _routes,
        builder: (c, child) => MediaQuery(
          data: MediaQuery.of(c).copyWith(disableAnimations: disableAnimations),
          child: child!,
        ),
        home: screen,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Every string currently painted.
List<String> shownText(WidgetTester tester) => [
  for (final r in tester.widgetList<RichText>(find.byType(RichText))) r.text.toPlainText(),
];

final _banned = RegExp(r'\b(Play|Settings|Level|Game Over|Menu|Home|Achievements|Coins|Tally|Score|Shop)\b');
const _allowed = ['Google Play', 'Shop Front'];

void expectNoBannedWords(WidgetTester tester) {
  for (var t in shownText(tester)) {
    for (final a in _allowed) {
      t = t.replaceAll(a, '');
    }
    expect(_banned.hasMatch(t), isFalse, reason: 'banned word in "$t"');
  }
}

final screens = <String, Widget Function()>{
  'Window': () => const WindowScreen(),
  'Pantry': () => const PantryScreen(),
  'Ribbons': () => const RibbonsScreen(),
  'Back Room': () => const BackRoomScreen(),
  'Privacy Note': () => const PrivacyNoteScreen(),
};

void main() {
  setUpAll(() => Audio.disabled = true);

  group('every screen renders', () {
    for (final size in const [Size(360, 640), Size(390, 844), Size(430, 932)]) {
      for (final e in screens.entries) {
        testWidgets('${e.key} fresh and progressed at ${size.width.toInt()}x${size.height.toInt()}', (tester) async {
          await pumpScreen(tester, ProgressStore.memory(), e.value(), size: size);
          expect(tester.takeException(), isNull);
          expectNoBannedWords(tester);
          await pumpScreen(tester, await progressed(), e.value(), size: size);
          expect(tester.takeException(), isNull);
          expectNoBannedWords(tester);
          // Scroll to the end of any list so every row is laid out once.
          final scrollables = find.byType(Scrollable);
          if (scrollables.evaluate().isNotEmpty) {
            await tester.drag(scrollables.first, const Offset(0, -3000));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }
        });
      }
    }

    testWidgets('Pantry: every tab at 360x640, fresh and rich', (tester) async {
      final rich = ProgressStore.memory()..debugGiveTips(9999);
      for (final store in [ProgressStore.memory(), rich]) {
        await pumpScreen(tester, store, const PantryScreen(), size: const Size(360, 640));
        for (final name in pantryTabNames.values) {
          await tester.tap(find.text(name));
          await tester.pumpAndSettle();
          await tester.drag(find.byType(ListView), const Offset(0, -2000));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          expectNoBannedWords(tester);
        }
      }
    });
  });

  group('The Window', () {
    testWidgets('empty state', (tester) async {
      await pumpScreen(tester, ProgressStore.memory(), const WindowScreen());
      expect(find.text('The Window'), findsOneWidget);
      expect(find.text('Serve a cake with two swirls to fill the window.'), findsOneWidget);
    });

    testWidgets('shelves, full view and swipe', (tester) async {
      final store = await progressed();
      expect(store.window.length, 14);
      await pumpScreen(tester, store, const WindowScreen());
      expect(find.text('14 cakes'), findsOneWidget);
      final first = store.window.first;
      expect(find.bySemanticsLabel('${first.title}, ${first.stars} of 3 swirls'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('${first.title}, ${first.stars} of 3 swirls'));
      await tester.pumpAndSettle();
      expect(find.text('1 / 14'), findsOneWidget);
      expect(find.text('Points'), findsOneWidget);
      expect(find.text('${first.points}'), findsOneWidget);
      await tester.drag(find.byType(PageView), const Offset(-500, 0));
      await tester.pumpAndSettle();
      expect(find.text('2 / 14'), findsOneWidget);
      expect(find.text('${store.window[1].points}'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Back'));
      await tester.pumpAndSettle();
      expect(find.text('14 cakes'), findsOneWidget);
    });
  });

  group('The Pantry', () {
    testWidgets('fresh store: defaults equipped, cannot afford', (tester) async {
      await pumpScreen(tester, ProgressStore.memory(), const PantryScreen());
      expect(find.text('0 tips'), findsOneWidget);
      expect(find.text('Round Tip'), findsOneWidget);
      expect(find.text('Equipped'), findsOneWidget);
      expect(find.text('Need 60 more tips'), findsOneWidget);
      final buy = tester.getSemantics(find.bySemanticsLabel('Buy').first);
      expect(buy.flagsCollection.isEnabled, Tristate.isFalse);
    });

    testWidgets('singular forms: 1 tip, Need 1 more tip', (tester) async {
      final store = ProgressStore.memory()..debugGiveTips(1);
      await pumpScreen(tester, store, const PantryScreen());
      expect(find.text('1 tip'), findsOneWidget);
      store.debugGiveTips(58); // 59: one short of Star Tip
      await tester.pumpAndSettle();
      expect(find.text('Need 1 more tip'), findsOneWidget);
    });

    testWidgets('buy confirm (Not yet / Yes), then equip', (tester) async {
      final store = ProgressStore.memory()..debugGiveTips(60);
      await pumpScreen(tester, store, const PantryScreen());
      await tester.tap(find.bySemanticsLabel('Buy').first);
      await tester.pumpAndSettle();
      expect(find.text('Buy Star Tip for 60 tips?'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Not yet'));
      await tester.pumpAndSettle();
      expect(store.owned.contains('tip_star'), isFalse);
      expect(store.tips, 60);

      await tester.tap(find.bySemanticsLabel('Buy').first);
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Yes'));
      await tester.pumpAndSettle();
      expect(store.owned.contains('tip_star'), isTrue);
      expect(store.tips, 0);
      expect(find.text('0 tips'), findsOneWidget);
      expect(find.bySemanticsLabel('Equip'), findsOneWidget);

      await tester.tap(find.bySemanticsLabel('Equip'));
      await tester.pumpAndSettle();
      expect(store.equipped(PantryCategory.tips), 'tip_star');
      expect(find.bySemanticsLabel('Equip'), findsOneWidget); // now Round Tip can be re-equipped
      expect(find.text('Equipped'), findsOneWidget);
    });

    testWidgets('tabs switch category', (tester) async {
      await pumpScreen(tester, ProgressStore.memory(), const PantryScreen());
      await tester.tap(find.text('Awnings'));
      await tester.pumpAndSettle();
      expect(find.text('Pink Stripe'), findsOneWidget);
      expect(find.text('Lemon Gingham'), findsOneWidget);
      expect(find.text('Round Tip'), findsNothing);
      expect(tester.getSemantics(find.bySemanticsLabel('Awnings')).flagsCollection.isSelected, Tristate.isTrue);
    });
  });

  group('Ribbons and Baker\'s Notebook', () {
    testWidgets('count, new tags, marks ribbons seen', (tester) async {
      final store = await progressed();
      final got = store.ribbons.length;
      expect(store.unseenRibbons, greaterThan(0));
      await pumpScreen(tester, store, const RibbonsScreen());
      expect(find.text('$got/24'), findsOneWidget);
      expect(store.unseenRibbons, 0);
      expect(find.textContaining('new'), findsWidgets);
      expect(find.text('First Slice  new'), findsOneWidget);
      // An unearned ribbon shows its description only.
      await tester.scrollUntilVisible(find.text('Serve 100 cakes in total'), 300);
      expect(find.text('Serve 100 cakes in total'), findsOneWidget);
      expect(find.text('Hundred Cakes'), findsNothing);
    });

    testWidgets('fresh: 0/24, nothing to mark', (tester) async {
      final store = ProgressStore.memory();
      await pumpScreen(tester, store, const RibbonsScreen());
      expect(find.text('0/24'), findsOneWidget);
      expect(find.text('First Slice'), findsNothing);
    });

    testWidgets("Baker's Notebook shows the stats, never the word Tally", (tester) async {
      final store = await progressed();
      await pumpScreen(tester, store, const RibbonsScreen());
      await tester.tap(find.text("Baker's Notebook"));
      await tester.pumpAndSettle();
      for (final label in const [
        'Cakes served',
        'Swirls',
        'Neat marks',
        'Golden cherries',
        'Longest flow',
        'Sugar Rushes',
        'Lunch Rush best',
        'Longest streak',
        'Tips earned',
        'Minutes piping',
      ]) {
        expect(find.text(label), findsOneWidget, reason: label);
      }
      expect(find.text('${store.totalStars} / 138'), findsOneWidget);
      expect(find.text('${store.tally.cakesServed}'), findsWidgets);
      expect(find.text('0 cakes'), findsOneWidget);
      expect(find.text('0 candles'), findsOneWidget);
      expect(shownText(tester).any((t) => t.contains('Tally')), isFalse);
    });
  });

  group('The Back Room', () {
    testWidgets('toggles read ON/OFF, save, and expose switch semantics', (tester) async {
      final store = ProgressStore.memory();
      await pumpScreen(tester, store, const BackRoomScreen());
      expect(find.text('ON'), findsNWidgets(3));
      expect(find.text('OFF'), findsOneWidget); // calm motion
      expect(tester.getSemantics(find.bySemanticsLabel('Sound')).flagsCollection.isToggled, Tristate.isTrue);

      await tester.tap(find.bySemanticsLabel('Sound'));
      await tester.pumpAndSettle();
      expect(store.sound, isFalse);
      expect(tester.getSemantics(find.bySemanticsLabel('Sound')).flagsCollection.isToggled, Tristate.isFalse);

      for (final name in const ['Music', 'Vibration', 'Calm motion']) {
        await tester.tap(find.bySemanticsLabel(name));
        await tester.pumpAndSettle();
      }
      expect(store.music, isFalse);
      expect(store.vibration, isFalse);
      expect(store.calmMotion, isTrue);
      expect(find.text('OFF'), findsNWidgets(3));
      expect(find.text('ON'), findsOneWidget);
    });

    testWidgets('system reduce-motion forces Calm motion on', (tester) async {
      final store = ProgressStore.memory();
      await pumpScreen(tester, store, const BackRoomScreen(), disableAnimations: true);
      final calm = tester.getSemantics(find.bySemanticsLabel('Calm motion'));
      expect(calm.flagsCollection.isToggled, Tristate.isTrue);
      await tester.tap(find.bySemanticsLabel('Calm motion'));
      await tester.pumpAndSettle();
      expect(store.calmMotion, isFalse);
    });

    testWidgets('tap targets are at least 48 dp', (tester) async {
      await pumpScreen(tester, ProgressStore.memory(), const BackRoomScreen(), size: const Size(360, 640));
      for (final name in const [
        'Back',
        'Sound',
        'Music',
        'Vibration',
        'Calm motion',
        'Piping Lessons',
        'Privacy Note',
      ]) {
        final f = find.bySemanticsLabel(name);
        await tester.ensureVisible(f);
        final s = tester.getSize(f);
        expect(s.height, greaterThanOrEqualTo(48), reason: name);
        expect(s.width, greaterThanOrEqualTo(48), reason: name);
      }
    });

    testWidgets('links open Piping Lessons and the Privacy Note', (tester) async {
      await pumpScreen(tester, ProgressStore.memory(), const BackRoomScreen());
      await tester.tap(find.bySemanticsLabel('Piping Lessons'));
      await tester.pumpAndSettle();
      expect(find.text('LESSONS ROUTE'), findsOneWidget);
      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Privacy Note'));
      await tester.pumpAndSettle();
      expect(find.text('Nothing leaves the bakery'), findsOneWidget);
    });
  });

  group('Wipe the Counter', () {
    testWidgets('Keep Everything (default) keeps data; scrim tap keeps data', (tester) async {
      final store = await progressed();
      final tips = store.tips;
      await pumpScreen(tester, store, const BackRoomScreen(), size: const Size(360, 640));
      await tester.ensureVisible(find.bySemanticsLabel('Wipe the Counter'));
      await tester.tap(find.bySemanticsLabel('Wipe the Counter'));
      await tester.pumpAndSettle();
      expect(find.text(wipeQuestion), findsOneWidget);
      expect(
        '$wipeQuestion $wipeBody',
        "Wipe the counter? This clears every cake, swirl, tip, ribbon and window cake on this phone. It can't be undone.",
      );
      expect(tester.takeException(), isNull);
      await tester.tap(find.bySemanticsLabel('Keep Everything'));
      await tester.pumpAndSettle();
      expect(store.tips, tips);
      expect(store.window, isNotEmpty);

      await tester.tap(find.bySemanticsLabel('Wipe the Counter'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(8, 8)); // the scrim
      await tester.pumpAndSettle();
      expect(find.text(wipeQuestion), findsNothing);
      expect(store.window, isNotEmpty);
    });

    testWidgets('Wipe It clears progress, keeps settings, returns to the Shop Front', (tester) async {
      final store = await progressed();
      await store.setSound(false);
      await store.setCalmMotion(true);
      await pumpScreen(tester, store, const BackRoomScreen());
      await tester.tap(find.bySemanticsLabel('Wipe the Counter'));
      await tester.pumpAndSettle();
      await tester.tap(find.bySemanticsLabel('Wipe It'));
      await tester.pumpAndSettle();
      expect(store.tips, 0);
      expect(store.window, isEmpty);
      expect(store.ribbons, isEmpty);
      expect(store.totalStars, 0);
      expect(store.owned, pantryDefaults.values.toSet());
      expect(store.sound, isFalse);
      expect(store.calmMotion, isTrue);
      expect(find.text('SHOP ROUTE'), findsOneWidget);
    });
  });

  group('Privacy Note', () {
    final all = [
      for (final s in privacyNote) ...[s.heading, ...s.lines],
    ].join('\n');

    test('names no contact, link, ads or purchases', () {
      final lower = all.toLowerCase();
      for (final bad in const ['http', '@', 'www', '.com', 'ads', 'advert', 'purchas', 'buy', 'email', 'e-mail']) {
        expect(lower.contains(bad), isFalse, reason: bad);
      }
      expect(all.contains('Tally'), isFalse);
    });

    test('covers the brief', () {
      expect(all, contains('does not collect, store or share any personal information'));
      expect(all, contains('no account'));
      expect(all, contains('no analytics'));
      expect(all, contains('no device permissions'));
      expect(all, contains('without the internet'));
      expect(all, contains('on this phone only'));
      expect(all, contains('Back Room → Wipe the Counter'));
      // The wipe line matches ProgressStore.wipe(): all progress goes, the
      // four settings stay.
      for (final w in const [
        'cakes', 'swirls', 'tips', 'Pantry items', 'window cakes', 'streaks', 'bests', 'ribbons',
        "Baker's Notebook", 'technique cards', 'keeps your sound, music, vibration and calm motion',
      ]) {
        expect(all, contains(w), reason: w);
      }
      expect(all, contains('Which piping hints and technique cards you have already seen'));
      expect(all, contains('uninstalling'));
      expect(all, contains('children under 13'));
      expect(all, contains('Google Play listing'));
    });

    testWidgets('renders every section', (tester) async {
      await pumpScreen(tester, ProgressStore.memory(), const PrivacyNoteScreen(), size: const Size(360, 640));
      expect(find.text('Privacy Note'), findsOneWidget);
      for (final s in privacyNote) {
        await tester.scrollUntilVisible(find.text(s.heading), 200);
        expect(find.text(s.heading), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });
  });

  testWidgets('wipe dialog helper returns false when kept', (tester) async {
    final store = ProgressStore.memory()..debugGiveTips(5);
    late BuildContext ctx;
    await pumpScreen(
      tester,
      store,
      Builder(
        builder: (c) {
          ctx = c;
          return const SizedBox();
        },
      ),
    );
    final result = showWipeDialog(ctx);
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Keep Everything'));
    await tester.pumpAndSettle();
    expect(await result, isFalse);
    expect(store.tips, 5);
  });
}
