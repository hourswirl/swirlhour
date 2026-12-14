import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:swirl_hour/data/campaign_index.dart';
import 'package:swirl_hour/data/pantry_catalog.dart';
import 'package:swirl_hour/data/progress_store.dart';
import 'package:swirl_hour/engine/model.dart';

import 'helpers.dart';

Future<void> serveOrders(ProgressStore s, int upTo, {int stars = 1}) async {
  for (var n = 1; n <= upTo; n++) {
    await s.recordOrder(n, cake(stars: stars), now: now);
  }
}

int sumTips(ResultReport r) => r.tipLines.fold(0, (a, l) => a + l.tips);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('defaults', () {
    test('fresh store', () {
      final s = ProgressStore.memory();
      expect(s.sound, isTrue);
      expect(s.music, isTrue);
      expect(s.vibration, isTrue);
      expect(s.calmMotion, isFalse);
      expect(s.tips, 0);
      expect(s.owned, {...pantryDefaults.values});
      for (final c in PantryCategory.values) {
        expect(s.equipped(c), pantryDefaults[c]);
      }
      expect(s.nextOrder, 1);
      expect(s.totalStars, 0);
      expect(s.window, isEmpty);
      expect(s.ribbons, isEmpty);
      expect(s.specialOpen, isFalse);
      expect(s.rushOpen, isFalse);
      expect(s.special.streak, 0);
      expect(s.rush.bestCakes, 0);
      expect(s.coachDone, isFalse);
      expect(s.tally.cakesServed, 0);
    });
  });

  group('tips per result type', () {
    test('order: 5 per swirl + 3 per golden + 10 first serve', () async {
      final s = ProgressStore.memory();
      final r = await s.recordOrder(1, cake(stars: 2, golden: 3), now: now);
      expect(r.tipsEarned, 10 + 9 + 10);
      expect(sumTips(r), r.tipsEarned);
      expect(r.firstServe, isTrue);
      expect(r.newBest, isFalse);
      expect([for (final l in r.tipLines) l.source], [TipSource.swirls, TipSource.golden, TipSource.firstServe]);
      expect(s.tips, 29);

      final again = await s.recordOrder(1, cake(stars: 3, golden: 1, points: 1200), now: now);
      expect(again.tipsEarned, 15 + 3);
      expect(again.firstServe, isFalse);
      expect(again.newBest, isTrue);
      expect(s.tips, 29 + 18);
      expect(s.tally.tipsEarned, 47);
    });

    test('refused and slumped runs pay nothing, never negative', () async {
      final s = ProgressStore.memory();
      final refused = await s.recordOrder(1, cake(stars: 0, points: -300, golden: 2), now: now);
      expect(refused.tipsEarned, 0);
      expect(refused.tipLines, isEmpty);
      final slumped = await s.recordOrder(1, cake(stars: 0, end: RunEnd.slumped, points: -50), now: now);
      expect(slumped.tipsEarned, 0);
      expect(s.tips, 0);
      expect(s.order(1), isNull);
      // a served cake with negative points still pays only non-negative tips
      final neg = await s.recordOrder(1, cake(stars: 1, points: -10, golden: -4), now: now);
      expect(neg.tipsEarned, 5 + 10);
      expect(s.tips, 15);
    });

    test('special: 5 per swirl + golden + 15 on first serve of the date', () async {
      final s = ProgressStore.memory();
      final r = await s.recordSpecial(day(4), cake(stars: 3, golden: 2));
      expect(r.tipsEarned, 15 + 6 + 15);
      expect(r.firstSpecialToday, isTrue);
      expect(r.tipLines.last.source, TipSource.firstSpecialToday);
      final again = await s.recordSpecial(day(4), cake(stars: 1));
      expect(again.tipsEarned, 5);
      expect(again.firstSpecialToday, isFalse);
    });

    test('rush: 2 per cake + golden + first-time milestones', () async {
      final s = ProgressStore.memory();
      final r = await s.recordRush(rushRun(served: 12, golden: 4));
      expect(r.milestones, [5, 10]);
      expect(r.milestonesReached, [5, 10]);
      expect(r.tipsEarned, 24 + 12 + 10 + 15);
      expect(sumTips(r), r.tipsEarned);
      expect(s.tips, 61);
    });

    test("rush Neat marks count in the Baker's Notebook", () async {
      final s = ProgressStore.memory();
      await s.recordOrder(1, cake(neat: 10), now: now);
      await s.recordRush(rushRun(served: 3, neat: 27));
      expect(s.tally.neatMarks, 37);
    });

    test('rush with nothing served pays nothing', () async {
      final s = ProgressStore.memory();
      final r = await s.recordRush(rushRun(served: 0, points: 0));
      expect(r.tipsEarned, 0);
      expect(r.milestones, isEmpty);
    });
  });

  group('unlock chain', () {
    test('serving opens the next order, books, Special and Rush', () async {
      final s = ProgressStore.memory();
      expect(s.isOrderOpen(1), isTrue);
      expect(s.isOrderOpen(2), isFalse);
      expect(s.isOrderOpen(0), isFalse);
      expect(s.isOrderOpen(47), isFalse);
      expect(s.isBookOpen(0), isTrue);
      expect(s.isBookOpen(1), isFalse);

      await s.recordOrder(1, cake(stars: 0), now: now); // refused: nothing opens
      expect(s.isOrderOpen(2), isFalse);
      expect(s.nextOrder, 1);

      await serveOrders(s, 4);
      expect(s.specialOpen, isFalse);
      await s.recordOrder(5, cake(stars: 1), now: now);
      expect(s.specialOpen, isTrue);
      expect(s.rushOpen, isFalse);
      await s.recordOrder(6, cake(stars: 1), now: now);
      await s.recordOrder(7, cake(stars: 1), now: now);
      await s.recordOrder(8, cake(stars: 1), now: now);
      expect(s.isBookOpen(1), isFalse);
      await s.recordOrder(9, cake(stars: 1), now: now);
      expect(s.rushOpen, isTrue);
      expect(s.isOrderOpen(10), isTrue);
      expect(s.isBookOpen(1), isTrue);
      expect(s.nextOrder, 10);
    });

    test('stars and best keep the maximum; book totals', () async {
      final s = ProgressStore.memory();
      await s.recordOrder(1, cake(stars: 3, points: 900), now: now);
      await s.recordOrder(1, cake(stars: 1, points: 1500), now: now);
      expect(s.order(1)!.stars, 3);
      expect(s.order(1)!.best, 1500);
      await s.recordOrder(2, cake(stars: 2), now: now);
      expect(s.starsInBook(0), 5);
      expect(s.starsInBook(1), 0);
      expect(s.totalStars, 5);
    });

    test('nextOrder is 47 when all served', () async {
      final s = ProgressStore.memory();
      await serveOrders(s, campaignOrders);
      expect(s.nextOrder, 47);
      expect(s.totalStars, 46);
    });
  });

  group('window', () {
    test('2-swirl rule; records tip, stand, title, date', () async {
      final s = ProgressStore.memory();
      final one = await s.recordOrder(1, cake(stars: 1), now: now);
      expect(one.addedToWindow, isFalse);
      expect(s.window, isEmpty);

      s.debugGiveTips(1000);
      await s.buy('tip_star');
      await s.equip('tip_star');
      await s.buy('stand_glass');
      await s.equip('stand_glass');
      final two = await s.recordOrder(1, cake(stars: 2, points: 800), now: now);
      expect(two.addedToWindow, isTrue);
      final w = s.window.single;
      expect(w.id, 'order-1');
      expect(w.title, "Pip's 7th Birthday");
      expect(w.mode, PlayMode.order);
      expect(w.date, '2026-12-04');
      expect(w.tip, 'tip_star');
      expect(w.stand, 'stand_glass');
      expect(w.runs.single.frosting, Frosting.pink);
      expect(w.endTime, 31.2);

      // changing equipment later does not change the saved cake
      await s.equip('tip_round');
      expect(s.window.single.tip, 'tip_star');
    });

    test('replay replaces only on more points and moves to the front', () async {
      final s = ProgressStore.memory();
      await s.recordOrder(1, cake(stars: 2, points: 800), now: now);
      await s.recordOrder(2, cake(stars: 2, points: 800), now: now);
      expect([for (final w in s.window) w.id], ['order-2', 'order-1']);

      final same = await s.recordOrder(1, cake(stars: 3, points: 800), now: now);
      expect(same.addedToWindow, isFalse);
      expect([for (final w in s.window) w.id], ['order-2', 'order-1']);
      expect(s.window[1].stars, 2);

      final less = await s.recordOrder(1, cake(stars: 3, points: 700), now: now);
      expect(less.addedToWindow, isFalse);

      final more = await s.recordOrder(1, cake(stars: 3, points: 900), now: now);
      expect(more.addedToWindow, isTrue);
      expect([for (final w in s.window) w.id], ['order-1', 'order-2']);
      expect(s.window.first.points, 900);
      expect(s.window.length, 2);
    });

    test('a 1-swirl replay never removes a window cake', () async {
      final s = ProgressStore.memory();
      await s.recordOrder(1, cake(stars: 2, points: 800), now: now);
      await s.recordOrder(1, cake(stars: 1, points: 2000), now: now);
      expect(s.window.single.points, 800);
    });

    test('Special cakes go in one per date; Rush never', () async {
      final s = ProgressStore.memory();
      await s.recordSpecial(day(1), cake(stars: 2));
      await s.recordSpecial(day(2), cake(stars: 1));
      await s.recordSpecial(day(3), cake(stars: 3));
      await s.recordRush(rushRun(served: 30));
      expect([for (final w in s.window) w.id], ['special-2026-12-03', 'special-2026-12-01']);
      expect(s.window.first.mode, PlayMode.special);
      expect(s.window.first.date, '2026-12-03');
      expect(s.window.first.title, "Today's Special");
    });

    test('cap 30, oldest dropped', () async {
      final s = ProgressStore.memory();
      await serveOrders(s, 32, stars: 2);
      expect(s.window.length, 30);
      expect(s.window.first.id, 'order-32');
      expect(s.window.last.id, 'order-3');
      expect(s.window.any((w) => w.id == 'order-1'), isFalse);
    });
  });

  group("Today's Special streak", () {
    test('consecutive days grow the streak', () async {
      final s = ProgressStore.memory();
      final a = await s.recordSpecial(day(1), cake());
      expect(a.streak, 1);
      expect(a.previousStreak, 0);
      final b = await s.recordSpecial(day(2), cake());
      expect(b.streak, 2);
      expect(b.streakChange, 1);
      final same = await s.recordSpecial(day(2), cake());
      expect(same.streak, 2);
      expect(same.streakChange, 0);
      await s.recordSpecial(day(3), cake());
      expect(s.special.streak, 3);
      expect(s.special.bestStreak, 3);
      expect(s.special.lastServed, '2026-12-03');
      expect(s.special.servedOn('2026-12-03'), isTrue);
      expect(s.tally.longestStreak, 3);
    });

    test('across a month end', () async {
      final s = ProgressStore.memory();
      await s.recordSpecial(DateTime(2026, 11, 30), cake());
      await s.recordSpecial(DateTime(2026, 12, 1), cake());
      expect(s.special.streak, 2);
    });

    test('a skipped day restarts at 1; refreshStreak resets to 0', () async {
      final s = ProgressStore.memory();
      await s.recordSpecial(day(1), cake());
      await s.recordSpecial(day(2), cake());
      await s.refreshStreak(day(3));
      expect(s.special.streak, 2, reason: 'yesterday served: still alive');
      await s.refreshStreak(day(4));
      expect(s.special.streak, 0);
      expect(s.special.bestStreak, 2);
      final r = await s.recordSpecial(day(5), cake());
      expect(r.streak, 1);
    });

    test('skipped day without refresh also restarts at 1', () async {
      final s = ProgressStore.memory();
      await s.recordSpecial(day(1), cake());
      await s.recordSpecial(day(2), cake());
      final r = await s.recordSpecial(day(4), cake());
      expect(r.streak, 1);
      expect(r.previousStreak, 2);
    });

    test('clock moved back: never reset, earlier serve updates best only', () async {
      final s = ProgressStore.memory();
      await s.recordSpecial(day(9), cake());
      await s.recordSpecial(day(10), cake());
      await s.refreshStreak(day(5));
      expect(s.special.streak, 2);
      final tipsBefore = s.tips;
      final r = await s.recordSpecial(day(5), cake(stars: 3, points: 4000));
      expect(r.streak, 2);
      expect(r.firstSpecialToday, isFalse);
      expect(r.tipsEarned, 15, reason: 'swirls only, no +15');
      expect(s.tips, tipsBefore + 15);
      expect(s.special.lastServed, '2026-12-10');
      expect(s.special.day, '2026-12-05');
      expect(s.special.dayBest, 4000);
      // the clock comes back: the streak continues
      final next = await s.recordSpecial(day(11), cake());
      expect(next.streak, 3);
      expect(next.firstSpecialToday, isTrue);
    });

    test('a run that crosses midnight is credited to its start date', () async {
      final s = ProgressStore.memory();
      await s.recordSpecial(day(1), cake());
      // started 23:59:40 on the 2nd, ended after midnight
      final started = DateTime(2026, 12, 2, 23, 59, 40);
      final r = await s.recordSpecial(started, cake());
      expect(r.streak, 2);
      expect(s.special.lastServed, '2026-12-02');
      // the 3rd is still a fresh date that pays +15 and grows the streak
      final next = await s.recordSpecial(day(3), cake());
      expect(next.firstSpecialToday, isTrue);
      expect(next.streak, 3);
    });

    test('day best and swirls; newBest only beats the same date', () async {
      final s = ProgressStore.memory();
      final a = await s.recordSpecial(day(1), cake(stars: 2, points: 900));
      expect(a.newBest, isFalse);
      final b = await s.recordSpecial(day(1), cake(stars: 1, points: 1200));
      expect(b.newBest, isTrue);
      expect(s.special.dayBest, 1200);
      expect(s.special.dayStars, 2);
      expect(s.special.paidToday, isTrue);
      final c = await s.recordSpecial(day(2), cake(stars: 1, points: 100));
      expect(c.newBest, isFalse);
      expect(s.special.day, '2026-12-02');
      expect(s.special.dayBest, 100);
    });

    test('a refused Special changes no streak and pays nothing', () async {
      final s = ProgressStore.memory();
      await s.recordSpecial(day(1), cake());
      final r = await s.recordSpecial(day(2), cake(stars: 0));
      expect(r.tipsEarned, 0);
      expect(r.streak, 1);
      expect(s.special.lastServed, '2026-12-01');
    });
  });

  group('Lunch Rush', () {
    test('milestones paid once ever; repeats reported as reached', () async {
      final s = ProgressStore.memory();
      final first = await s.recordRush(rushRun(served: 16));
      expect(first.milestones, [5, 10, 15]);
      expect(s.rush.milestones, [5, 10, 15]);

      final second = await s.recordRush(rushRun(served: 21, points: 100));
      expect(second.milestonesReached, [5, 10, 15, 20]);
      expect(second.milestones, [20]);
      expect(second.tipsEarned, 42 + 25);
      expect(second.tipLines.where((l) => l.source == TipSource.milestone).single.count, 20);

      final third = await s.recordRush(rushRun(served: 7));
      expect(third.milestones, isEmpty);
      expect(third.milestonesReached, [5]);
      expect(third.tipsEarned, 14);
      expect(s.rush.milestones, [5, 10, 15, 20]);
    });

    test('bests are kept separately', () async {
      final s = ProgressStore.memory();
      final a = await s.recordRush(rushRun(served: 10, points: 5000));
      expect(a.newBestCakes && a.newBestPoints && a.newBest, isTrue);
      final b = await s.recordRush(rushRun(served: 8, points: 6000));
      expect(b.newBestCakes, isFalse);
      expect(b.newBestPoints, isTrue);
      expect(b.newBest, isTrue);
      final c = await s.recordRush(rushRun(served: 9, points: 10));
      expect(c.newBest, isFalse);
      expect(s.rush.bestCakes, 10);
      expect(s.rush.bestPoints, 6000);
    });

    test('notebook counters from a rush', () async {
      final s = ProgressStore.memory();
      await s.recordRush(rushRun(served: 6, golden: 2, longestFlow: 33, sugarRushes: 2, seconds: 95));
      final t = s.tally;
      expect(t.cakesServed, 6);
      expect(t.goldenCherries, 2);
      expect(t.longestFlow, 33);
      expect(t.sugarRushes, 2);
      expect(t.secondsPiping, 95);
    });
  });

  group('notebook', () {
    test('counts every cake; served only for cakesServed', () async {
      final s = ProgressStore.memory();
      await s.recordOrder(1, cake(stars: 2, neat: 12, golden: 1, sugarRushes: 1, duration: 40), now: now);
      await s.recordOrder(1, cake(stars: 0, neat: 3, duration: 50, longestFlow: 9), now: now);
      await s.recordSpecial(day(1), cake(stars: 1, neat: 5, duration: 30));
      final t = s.tally;
      expect(t.cakesServed, 2);
      expect(t.neatMarks, 20);
      expect(t.goldenCherries, 1);
      expect(t.sugarRushes, 1);
      expect(t.longestFlow, 9);
      expect(t.secondsPiping, 120);
      expect(t.minutesPiping, 2);
    });
  });

  group('pantry', () {
    test('buy fails without enough tips, owned, or unknown', () async {
      final s = ProgressStore.memory();
      expect(await s.buy('tip_star'), isFalse);
      expect(await s.buy('tip_round'), isFalse);
      expect(await s.buy('nope'), isFalse);
      s.debugGiveTips(60);
      expect(await s.buy('tip_star'), isTrue);
      expect(s.tips, 0);
      expect(s.owned, contains('tip_star'));
      expect(await s.buy('tip_star'), isFalse);
      expect(s.tally.itemsBought, 1);
    });

    test('equip only owned items, per category', () async {
      final s = ProgressStore.memory();
      await s.equip('awn_mint');
      expect(s.equipped(PantryCategory.awnings), 'awn_pink');
      s.debugGiveTips(50);
      await s.buy('awn_mint');
      await s.equip('awn_mint');
      expect(s.equipped(PantryCategory.awnings), 'awn_mint');
      expect(s.equipped(PantryCategory.tips), 'tip_round');
    });
  });

  group('flags and ribbons seen', () {
    test('coach, tech, unseen ribbons', () async {
      final s = ProgressStore.memory();
      await s.markCoachDone();
      await s.markTechSeen(10);
      expect(s.coachDone, isTrue);
      expect(s.techSeen(10), isTrue);
      expect(s.techSeen(21), isFalse);
      await s.recordOrder(1, cake(stars: 3), now: now);
      expect(s.unseenRibbons, 2); // first_slice, neat_hand
      await s.markRibbonsSeen();
      expect(s.unseenRibbons, 0);
    });

    test('notifies listeners on change', () async {
      final s = ProgressStore.memory();
      var n = 0;
      s.addListener(() => n++);
      await s.recordOrder(1, cake(), now: now);
      await s.setSound(false);
      expect(n, 2);
    });
  });

  group('persistence', () {
    test('a save survives a reload', () async {
      SharedPreferences.setMockInitialValues({});
      final a = await ProgressStore.load();
      await a.setMusic(false);
      await a.setCalmMotion(true);
      await serveOrders(a, 9, stars: 2);
      await a.recordOrder(1, cake(stars: 3, golden: 2, points: 2000), now: now);
      await a.recordSpecial(day(1), cake(stars: 2));
      await a.recordSpecial(day(2), cake(stars: 3, points: 1700));
      await a.recordRush(rushRun(served: 11, points: 4200));
      await a.buy('tip_star');
      await a.equip('tip_star');
      await a.markCoachDone();
      await a.markTechSeen(1);
      await a.markRibbonsSeen();

      final b = await ProgressStore.load();
      expect(b.music, isFalse);
      expect(b.calmMotion, isTrue);
      expect(b.sound, isTrue);
      expect(b.order(1)!.stars, 3);
      expect(b.order(1)!.best, 2000);
      expect(b.totalStars, a.totalStars);
      expect(b.tips, a.tips);
      expect(b.owned, a.owned);
      expect(b.equipped(PantryCategory.tips), 'tip_star');
      expect([for (final w in b.window) w.id], [for (final w in a.window) w.id]);
      expect(b.window.first.runs.single.t1, 2.4);
      expect(b.window.first.tip, a.window.first.tip);
      expect(b.special.streak, 2);
      expect(b.special.dayBest, 1700);
      expect(b.special.lastServed, '2026-12-02');
      expect(b.rush.bestCakes, 11);
      expect(b.rush.milestones, [5, 10]);
      expect(b.ribbons, a.ribbons);
      expect(b.unseenRibbons, 0);
      expect(b.tally.cakesServed, a.tally.cakesServed);
      expect(b.tally.secondsPiping, a.tally.secondsPiping);
      expect(b.coachDone, isTrue);
      expect(b.techSeen(1), isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('v'), 1);
    });

    test('corrupt values fall back to defaults', () async {
      SharedPreferences.setMockInitialValues({
        'v': 1,
        'orders': '{not json',
        'tips': 'lots',
        'owned': '["tip_star", 5, "bogus"]',
        'equipped': '{"tips": "tip_leaf", "stands": "stand_plate"}',
        'window': '[{"id": "order-1"}, 3, {"id":"order-2","title":"x","mode":"order","date":"2026-12-01",'
            '"stars":2,"points":5,"runs":[[1,2,1]],"endTime":3,"stand":"stand_plate","tip":"tip_round"}]',
        'special': '[]',
        'rush': '{"bestCakes": "x", "milestones": [5, 7, 10]}',
        'ribbons': '["first_slice", "made_up"]',
        'ribbonsSeen': 9,
        'stats': '{"cakesServed": -4, "secondsPiping": "x", "neatMarks": 3}',
        'sound': 'yes',
      });
      final s = await ProgressStore.load();
      expect(s.order(1), isNull);
      expect(s.tips, 0);
      expect(s.owned, {...pantryDefaults.values, 'tip_star'});
      expect(s.equipped(PantryCategory.tips), 'tip_round', reason: 'tip_leaf not owned');
      expect(s.window.single.id, 'order-2');
      expect(s.special.streak, 0);
      expect(s.rush.bestCakes, 0);
      expect(s.rush.milestones, [5, 10]);
      expect(s.ribbons, {'first_slice'});
      expect(s.unseenRibbons, 0);
      expect(s.tally.cakesServed, 0);
      expect(s.tally.neatMarks, 3);
      expect(s.sound, isTrue);
    });

    test('wipe keeps the four settings and clears the rest', () async {
      SharedPreferences.setMockInitialValues({});
      final a = await ProgressStore.load();
      await a.setSound(false);
      await a.setMusic(false);
      await a.setVibration(false);
      await a.setCalmMotion(true);
      await serveOrders(a, 5, stars: 3);
      await a.recordSpecial(day(1), cake());
      await a.recordRush(rushRun(served: 12));
      await a.buy('awn_mint');
      await a.equip('awn_mint');
      await a.markCoachDone();
      await a.markTechSeen(1);
      await a.wipe();

      for (final s in [a, await ProgressStore.load()]) {
        expect(s.sound, isFalse);
        expect(s.music, isFalse);
        expect(s.vibration, isFalse);
        expect(s.calmMotion, isTrue);
        expect(s.order(1), isNull);
        expect(s.tips, 0);
        expect(s.owned, {...pantryDefaults.values});
        expect(s.equipped(PantryCategory.awnings), 'awn_pink');
        expect(s.window, isEmpty);
        expect(s.ribbons, isEmpty);
        expect(s.special.streak, 0);
        expect(s.special.lastServed, '');
        expect(s.rush.milestones, isEmpty);
        expect(s.tally.cakesServed, 0);
        expect(s.coachDone, isFalse);
        expect(s.techSeen(1), isFalse);
      }
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getKeys(), {'v', 'sound', 'music', 'vibration', 'calmMotion'});
    });

    test('memory store writes nothing', () async {
      SharedPreferences.setMockInitialValues({});
      final s = ProgressStore.memory();
      await s.recordOrder(1, cake(), now: now);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getKeys(), isEmpty);
    });
  });
}
