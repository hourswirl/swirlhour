import 'package:flutter_test/flutter_test.dart';
import 'package:swirl_hour/data/campaign_index.dart';
import 'package:swirl_hour/data/pantry_catalog.dart';
import 'package:swirl_hour/data/progress_store.dart';
import 'package:swirl_hour/data/ribbon_defs.dart';
import 'package:swirl_hour/data/ribbon_judge.dart';
import 'package:swirl_hour/engine/model.dart';

import 'helpers.dart';

RibbonSnapshot snap({
  Map<int, int> orderStars = const {},
  int cakesServed = 0,
  int goldenCherries = 0,
  int longestFlow = 0,
  int sugarRushes = 0,
  int bestStreak = 0,
  bool specialServed = false,
  int rushBestCakes = 0,
  int windowCount = 0,
  Set<String>? owned,
  int itemsBought = 0,
  Set<String> earned = const {},
}) =>
    RibbonSnapshot(
      orderStars: orderStars,
      cakesServed: cakesServed,
      goldenCherries: goldenCherries,
      longestFlow: longestFlow,
      sugarRushes: sugarRushes,
      bestStreak: bestStreak,
      specialServed: specialServed,
      rushBestCakes: rushBestCakes,
      windowCount: windowCount,
      owned: owned ?? {...pantryDefaults.values},
      itemsBought: itemsBought,
      earned: earned,
    );

Map<int, int> range(int first, int last, int stars) => {for (var n = first; n <= last; n++) n: stars};

void main() {
  test('nothing earned on an empty snapshot', () {
    expect(judgeRibbons(snap()), isEmpty);
  });

  test('every ribbon id has a rule and the defs have 24', () {
    expect(ribbonDefs.length, 24);
    final all = judgeRibbons(
      snap(
        orderStars: range(1, 46, 3),
        cakesServed: 100,
        goldenCherries: 50,
        longestFlow: 30,
        sugarRushes: 1,
        bestStreak: 7,
        specialServed: true,
        rushBestCakes: 40,
        windowCount: 12,
        owned: {for (final i in pantryItems) i.id},
        itemsBought: 3,
      ),
      cake: cake(stars: 3, fine: 0, sugarRushes: 3),
    );
    expect(all, [for (final r in ribbonDefs) r.id]);
  });

  final cases = <String, (RibbonSnapshot, RunResult?, RibbonSnapshot, RunResult?)>{
    'first_slice': (snap(orderStars: {1: 1}), null, snap(), null),
    'neat_hand': (snap(orderStars: {7: 3}), null, snap(orderStars: {7: 2}), null),
    'book1': (snap(orderStars: range(1, 9, 1)), null, snap(orderStars: range(1, 8, 3)), null),
    'book2': (snap(orderStars: range(10, 20, 1)), null, snap(orderStars: range(10, 19, 3)), null),
    'book3': (snap(orderStars: range(21, 32, 1)), null, snap(orderStars: range(22, 32, 3)), null),
    'book4': (snap(orderStars: range(33, 46, 1)), null, snap(orderStars: range(33, 45, 3)), null),
    'all3_book1': (snap(orderStars: range(1, 9, 3)), null, snap(orderStars: {...range(1, 9, 3), 5: 2}), null),
    'all3_all': (snap(orderStars: range(1, 46, 3)), null, snap(orderStars: {...range(1, 46, 3), 46: 2}), null),
    'sugar1': (snap(sugarRushes: 1), null, snap(), null),
    'sugar3': (snap(), cake(sugarRushes: 3), snap(sugarRushes: 9), cake(sugarRushes: 2)),
    'flow30': (snap(longestFlow: 30), null, snap(longestFlow: 29), null),
    'flawless': (snap(), cake(fine: 0), snap(), cake(fine: 1)),
    'cherry10': (snap(goldenCherries: 10), null, snap(goldenCherries: 9), null),
    'cherry50': (snap(goldenCherries: 50), null, snap(goldenCherries: 49), null),
    'rush10': (snap(rushBestCakes: 10), null, snap(rushBestCakes: 9), null),
    'rush25': (snap(rushBestCakes: 25), null, snap(rushBestCakes: 24), null),
    'rush40': (snap(rushBestCakes: 40), null, snap(rushBestCakes: 39), null),
    'special1': (snap(specialServed: true), null, snap(), null),
    'streak3': (snap(bestStreak: 3), null, snap(bestStreak: 2), null),
    'streak7': (snap(bestStreak: 7), null, snap(bestStreak: 6), null),
    'window12': (snap(windowCount: 12), null, snap(windowCount: 11), null),
    'shop3': (snap(itemsBought: 3), null, snap(itemsBought: 2), null),
    'shop_all': (
      snap(owned: {for (final i in pantryItems) i.id}),
      null,
      snap(owned: {for (final i in pantryItems.skip(1)) i.id}),
      null
    ),
    'cakes100': (snap(cakesServed: 100), null, snap(cakesServed: 99), null),
  };

  for (final e in cases.entries) {
    test('${e.key}: earned at the threshold, not below', () {
      final (yes, yesCake, no, noCake) = e.value;
      expect(judgeRibbons(yes, cake: yesCake), contains(e.key));
      expect(judgeRibbons(no, cake: noCake), isNot(contains(e.key)));
    });
  }

  test('covers all 24 ribbons', () {
    expect(cases.keys.toSet(), {for (final r in ribbonDefs) r.id});
  });

  test('already earned ribbons are not returned again', () {
    expect(judgeRibbons(snap(orderStars: {1: 3}, earned: {'first_slice'})), ['neat_hand']);
  });

  test('a slumped or refused cake is never flawless', () {
    expect(judgeRibbons(snap(), cake: cake(stars: 0, fine: 0)), isEmpty);
  });

  test('book ranges match the 9/11/12/14 split', () {
    expect([for (final (a, b) in bookRanges) b - a + 1], [9, 11, 12, 14]);
    expect(orderTitles.length, campaignOrders);
    expect(bookIndexOf(9), 0);
    expect(bookIndexOf(10), 1);
    expect(bookIndexOf(46), 3);
  });

  group('inside the store', () {
    test('order ribbons reported once', () async {
      final s = ProgressStore.memory();
      final a = await s.recordOrder(1, cake(stars: 3, fine: 0, sugarRushes: 3), now: now);
      expect(a.newRibbons, ['first_slice', 'neat_hand', 'sugar1', 'sugar3', 'flawless']);
      final b = await s.recordOrder(1, cake(stars: 3, fine: 0, sugarRushes: 3), now: now);
      expect(b.newRibbons, isEmpty);
    });

    test('a refused cake can still earn piping ribbons, not serving ones', () async {
      final s = ProgressStore.memory();
      final r = await s.recordOrder(1, cake(stars: 0, sugarRushes: 1, longestFlow: 31), now: now);
      expect(r.newRibbons, ['sugar1', 'flow30']);
    });

    test('rush, special, streak, window, shop ribbons', () async {
      final s = ProgressStore.memory();
      expect((await s.recordRush(rushRun(served: 26))).newRibbons, ['rush10', 'rush25']);
      expect((await s.recordSpecial(day(1), cake(stars: 2))).newRibbons, ['special1']);
      await s.recordSpecial(day(2), cake(stars: 1));
      expect((await s.recordSpecial(day(3), cake(stars: 1))).newRibbons, ['streak3']);

      for (var n = 1; n <= 11; n++) {
        final r = await s.recordOrder(n, cake(stars: 2), now: now);
        if (n == 9) expect(r.newRibbons, contains('book1'));
        if (n == 11) expect(r.newRibbons, contains('window12'));
      }
      expect(s.window.length, 12); // 11 orders + the 2-swirl Special

      s.debugGiveTips(5000);
      await s.buy('awn_mint');
      await s.buy('awn_cocoa');
      expect(s.ribbons, isNot(contains('shop3')));
      await s.buy('awn_lemon');
      expect(s.ribbons, contains('shop3'));
      for (final i in pantryItems) {
        await s.buy(i.id);
      }
      expect(s.ribbons, contains('shop_all'));
    });

    test('cakes100 counts across modes', () async {
      final s = ProgressStore.memory();
      await s.recordRush(rushRun(served: 98));
      await s.recordOrder(1, cake(stars: 1), now: now);
      final r = await s.recordSpecial(day(1), cake(stars: 1));
      expect(r.newRibbons, contains('cakes100'));
    });
  });
}
