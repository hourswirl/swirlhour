/// The ribbon judge (GDD §9): a pure function from a progress snapshot plus
/// the latest result to the ribbons newly earned.
library;

import '../engine/model.dart';
import 'campaign_index.dart';
import 'pantry_catalog.dart';
import 'ribbon_defs.dart';

/// Everything the judge reads, taken *after* the latest result was applied.
class RibbonSnapshot {
  const RibbonSnapshot({
    required this.orderStars,
    required this.cakesServed,
    required this.goldenCherries,
    required this.longestFlow,
    required this.sugarRushes,
    required this.bestStreak,
    required this.specialServed,
    required this.rushBestCakes,
    required this.windowCount,
    required this.owned,
    required this.itemsBought,
    required this.earned,
  });

  /// Best swirls per served campaign order (order number → 1..3).
  final Map<int, int> orderStars;

  /// Lifetime counters (all modes).
  final int cakesServed;
  final int goldenCherries;
  final int longestFlow;
  final int sugarRushes;

  /// Best candle streak ever reached.
  final int bestStreak;

  /// True once any Today's Special was served.
  final bool specialServed;

  /// Most cakes served in one Lunch Rush.
  final int rushBestCakes;
  final int windowCount;
  final Set<String> owned;
  final int itemsBought;

  /// Ribbons already earned (never returned again).
  final Set<String> earned;
}

/// Newly earned ribbon ids, in [ribbonDefs] order.
///
/// [cake] is the single cake just piped (campaign order or Today's Special;
/// null for a Lunch Rush run or a purchase). Only `sugar3` and `flawless`
/// need it; every other ribbon follows from the snapshot.
List<String> judgeRibbons(RibbonSnapshot s, {RunResult? cake}) {
  bool bookServed(int b) {
    final (first, last) = bookRanges[b];
    for (var n = first; n <= last; n++) {
      if ((s.orderStars[n] ?? 0) < 1) return false;
    }
    return true;
  }

  bool all3(int first, int last) {
    for (var n = first; n <= last; n++) {
      if ((s.orderStars[n] ?? 0) < 3) return false;
    }
    return true;
  }

  final met = <String, bool>{
    'first_slice': s.orderStars.values.any((v) => v >= 1),
    'neat_hand': s.orderStars.values.any((v) => v >= 3),
    'book1': bookServed(0),
    'book2': bookServed(1),
    'book3': bookServed(2),
    'book4': bookServed(3),
    'all3_book1': all3(bookRanges[0].$1, bookRanges[0].$2),
    'all3_all': all3(1, campaignOrders),
    'sugar1': s.sugarRushes >= 1,
    'sugar3': cake != null && cake.sugarRushes >= 3,
    'flow30': s.longestFlow >= 30,
    'flawless': cake != null && cake.flawless,
    'cherry10': s.goldenCherries >= 10,
    'cherry50': s.goldenCherries >= 50,
    'rush10': s.rushBestCakes >= 10,
    'rush25': s.rushBestCakes >= 25,
    'rush40': s.rushBestCakes >= 40,
    'special1': s.specialServed,
    'streak3': s.bestStreak >= 3,
    'streak7': s.bestStreak >= 7,
    'window12': s.windowCount >= 12,
    'shop3': s.itemsBought >= 3,
    'shop_all': pantryItems.every((i) => s.owned.contains(i.id)),
    'cakes100': s.cakesServed >= 100,
  };
  return [
    for (final r in ribbonDefs)
      if ((met[r.id] ?? false) && !s.earned.contains(r.id)) r.id,
  ];
}
