import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../engine/model.dart';
import '../engine/rules.dart';
import 'campaign_index.dart';
import 'pantry_catalog.dart';
import 'ribbon_defs.dart';
import 'ribbon_judge.dart';

/// Best result for one campaign order.
class OrderRecord {
  const OrderRecord({required this.stars, required this.best});

  /// Best swirls (1..3; only served orders have a record).
  final int stars;

  /// Best points.
  final int best;
}

/// A cake displayed in the window (a piping recording).
class WindowCake {
  const WindowCake({
    required this.id,
    required this.title,
    required this.mode,
    required this.date,
    required this.stars,
    required this.points,
    required this.runs,
    required this.endTime,
    required this.stand,
    required this.tip,
  });

  /// `order-<n>` or `special-<yyyy-mm-dd>`.
  final String id;
  final String title;
  final PlayMode mode;

  /// yyyy-mm-dd local date it was made (for a Special: the Special's date).
  final String date;
  final int stars;
  final int points;
  final List<PipedRun> runs;
  final double endTime;

  /// Stand and piping tip equipped when it was piped.
  final String stand;
  final String tip;
}

class SpecialState {
  const SpecialState({
    required this.lastServed,
    required this.streak,
    required this.bestStreak,
    required this.day,
    required this.dayBest,
    required this.dayStars,
    required this.paidToday,
  });

  /// yyyy-mm-dd of the last serve that counted for the streak, or '' if never.
  final String lastServed;
  final int streak;
  final int bestStreak;

  /// The date dayBest/dayStars refer to ('' if never served). Screens show
  /// "Today's best" only when `day == ymd(today)`.
  final String day;
  final int dayBest;
  final int dayStars;

  /// The +15 first-serve tips were paid for [day].
  final bool paidToday;

  bool servedOn(String ymd) => lastServed == ymd;
}

class RushState {
  const RushState({required this.bestCakes, required this.bestPoints, required this.milestones});
  final int bestCakes;
  final int bestPoints;

  /// Milestones paid once ever (ascending).
  final List<int> milestones;
}

/// Lifetime counters (docs/GDD.md §9). Shown on screen as "Baker's Notebook".
class Tally {
  const Tally({
    required this.cakesServed,
    required this.neatMarks,
    required this.goldenCherries,
    required this.longestFlow,
    required this.sugarRushes,
    required this.longestStreak,
    required this.tipsEarned,
    required this.secondsPiping,
    required this.itemsBought,
  });
  final int cakesServed;
  final int neatMarks;
  final int goldenCherries;
  final int longestFlow;
  final int sugarRushes;
  final int longestStreak;
  final int tipsEarned;
  final double secondsPiping;
  final int itemsBought;

  /// Whole minutes piping (for the Notebook line).
  int get minutesPiping => secondsPiping ~/ 60;
}

/// Where a share of the tips came from (GDD §8).
enum TipSource {
  /// 5 per swirl (orders and Specials).
  swirls,

  /// 3 per golden cherry piped Neat (all modes).
  golden,

  /// +10 the first time a campaign order is served.
  firstServe,

  /// +15 on the first Today's Special serve of a date.
  firstSpecialToday,

  /// 2 per cake served in a Lunch Rush.
  rushCakes,

  /// A Lunch Rush milestone paid for the first time.
  milestone,
}

/// One line of the tips breakdown.
class TipLine {
  const TipLine(this.source, this.count, this.tips);
  final TipSource source;

  /// Swirls, cherries or cakes counted; 1 for a bonus; the milestone (cakes)
  /// for [TipSource.milestone].
  final int count;

  /// Tips from this line (always > 0).
  final int tips;
}

/// What a recorded result changed, for the result screens.
class ResultReport {
  const ResultReport({
    this.tipsEarned = 0,
    this.newBest = false,
    this.firstServe = false,
    this.addedToWindow = false,
    this.newRibbons = const [],
    this.streak = 0,
    this.milestones = const [],
    this.firstSpecialToday = false,
    this.tipLines = const [],
    this.previousStreak = 0,
    this.milestonesReached = const [],
    this.newBestCakes = false,
    this.newBestPoints = false,
  });

  /// Total tips added (sum of [tipLines]; never negative).
  final int tipsEarned;

  /// Beat a saved best: an order's best points (false on its first serve),
  /// the Special's best for that date, or either Lunch Rush best.
  final bool newBest;

  /// First serve of this campaign order (+10 tips).
  final bool firstServe;

  /// The window changed (a new entry, or a replay that scored more points).
  final bool addedToWindow;

  /// Ribbons newly earned by this result, in [ribbonDefs] order.
  final List<String> newRibbons;

  /// Candle streak after this result (Today's Special only; else 0).
  final int streak;

  /// Lunch Rush milestones paid for the first time now.
  final List<int> milestones;

  /// +15 tips paid for the first Today's Special serve of this date.
  final bool firstSpecialToday;

  /// The tips breakdown, in display order.
  final List<TipLine> tipLines;

  /// Candle streak before this result (Today's Special only; else 0).
  final int previousStreak;

  /// Every Lunch Rush milestone reached this run (paid now or earlier). A
  /// value here but not in [milestones] shows as "reached".
  final List<int> milestonesReached;

  /// Lunch Rush: beat the best cakes / best points.
  final bool newBestCakes;
  final bool newBestPoints;

  int get streakChange => streak - previousStreak;
}

/// Every saved value (docs/GDD.md §10), persisted with shared_preferences.
///
/// Every change is written at once; [ProgressStore.memory] keeps everything
/// in memory only. Corrupt saved values fall back to their defaults.
class ProgressStore extends ChangeNotifier {
  ProgressStore._(this._prefs);

  static const int schemaVersion = 1;
  static const int windowCap = 30;
  static const int specialFirstServeTips = 15;
  static const int orderFirstServeTips = 10;

  static const _settingKeys = {'sound', 'music', 'vibration', 'calmMotion'};
  final SharedPreferences? _prefs;

  /// Loads from SharedPreferences.
  static Future<ProgressStore> load() async {
    final prefs = await SharedPreferences.getInstance();
    final s = ProgressStore._(prefs).._readAll();
    if (s._read<int>('v') != schemaVersion) await prefs.setInt('v', schemaVersion);
    return s;
  }

  /// An in-memory store with defaults (for tests and previews).
  factory ProgressStore.memory() => ProgressStore._(null);

  // ---------------------------------------------------------------- state
  bool _sound = true, _music = true, _vibration = true, _calmMotion = false;
  final Map<int, OrderRecord> _orders = {};
  int _tips = 0;
  final Set<String> _owned = {...pantryDefaults.values};
  final Map<PantryCategory, String> _equipped = {...pantryDefaults};
  final List<WindowCake> _window = [];
  SpecialState _special = _noSpecial;
  RushState _rush = _noRush;
  final List<String> _ribbons = [];
  int _ribbonsSeen = 0;
  _Stats _stats = _Stats();
  bool _coachDone = false;
  final Set<int> _techSeen = {};

  static const _noSpecial =
      SpecialState(lastServed: '', streak: 0, bestStreak: 0, day: '', dayBest: 0, dayStars: 0, paidToday: false);
  static const _noRush = RushState(bestCakes: 0, bestPoints: 0, milestones: []);

  // ---- settings (kept by wipe)
  bool get sound => _sound;
  bool get music => _music;
  bool get vibration => _vibration;
  bool get calmMotion => _calmMotion;
  Future<void> setSound(bool v) => _setSetting('sound', v, () => _sound = v);
  Future<void> setMusic(bool v) => _setSetting('music', v, () => _music = v);
  Future<void> setVibration(bool v) => _setSetting('vibration', v, () => _vibration = v);
  Future<void> setCalmMotion(bool v) => _setSetting('calmMotion', v, () => _calmMotion = v);

  Future<void> _setSetting(String key, bool v, void Function() apply) async {
    apply();
    notifyListeners();
    await _prefs?.setBool(key, v);
  }

  // ---- campaign
  /// The best result of a served order, or null if never served.
  OrderRecord? order(int number) => _orders[number];
  int get totalStars => _orders.values.fold(0, (a, o) => a + o.stars);

  /// Lowest open order with no serve yet (47 when all served).
  int get nextOrder {
    for (var n = 1; n <= campaignOrders; n++) {
      if (!_orders.containsKey(n)) return n;
    }
    return campaignOrders + 1;
  }

  bool isOrderOpen(int number) {
    if (number < 1 || number > campaignOrders) return false;
    return number == 1 || _orders.containsKey(number - 1);
  }

  bool isBookOpen(int bookIndex) {
    if (bookIndex < 0 || bookIndex >= bookRanges.length) return false;
    return isOrderOpen(bookRanges[bookIndex].$1);
  }

  int starsInBook(int bookIndex) {
    if (bookIndex < 0 || bookIndex >= bookRanges.length) return 0;
    final (first, last) = bookRanges[bookIndex];
    var sum = 0;
    for (var n = first; n <= last; n++) {
      sum += _orders[n]?.stars ?? 0;
    }
    return sum;
  }

  // ---- modes
  bool get specialOpen => _orders.containsKey(5); // after order 5 served
  bool get rushOpen => _orders.containsKey(9); // after order 9 served
  SpecialState get special => _special;
  RushState get rush => _rush;

  /// Resets a broken candle streak; call when the Shop Front shows.
  /// Only when `lastServed` is more than one day before [today]; never when
  /// [today] is earlier than `lastServed` (clock moved back).
  Future<void> refreshStreak(DateTime today) async {
    final last = _dayNumber(_special.lastServed);
    if (last == null || _special.streak == 0) return;
    if (_dayNumber(ymd(today))! - last > 1) {
      _special = _specialWith(streak: 0);
      notifyListeners();
      await _write(const ['special']);
    }
  }

  // ---- tips and pantry
  int get tips => _tips;
  Set<String> get owned => Set.unmodifiable(_owned);
  String equipped(PantryCategory c) => _equipped[c] ?? pantryDefaults[c]!;

  /// False (and no change) if unknown, already owned or not enough tips.
  /// Runs the ribbon judge (shop3, shop_all); new ribbons show through
  /// [unseenRibbons].
  Future<bool> buy(String itemId) async {
    final item = _item(itemId);
    if (item == null || _owned.contains(itemId) || _tips < item.price) return false;
    _tips -= item.price;
    _owned.add(itemId);
    _stats.itemsBought++;
    _judge(null);
    notifyListeners();
    await _write(const ['tips', 'owned', 'stats', 'ribbons']);
    return true;
  }

  /// Equips an owned item in its category (ignored if not owned).
  Future<void> equip(String itemId) async {
    final item = _item(itemId);
    if (item == null || !_owned.contains(itemId) || _equipped[item.category] == itemId) return;
    _equipped[item.category] = itemId;
    notifyListeners();
    await _write(const ['equipped']);
  }

  /// Adds tips without a result (tests and previews only; not saved).
  @visibleForTesting
  void debugGiveTips(int n) {
    _tips += n < 0 ? 0 : n;
    notifyListeners();
  }

  // ---- window, ribbons, tally
  /// Newest first, at most 30.
  List<WindowCake> get window => List.unmodifiable(_window);
  Set<String> get ribbons => Set.unmodifiable(_ribbons);

  /// Ribbons earned since the hub last showed them.
  int get unseenRibbons => math.max(0, _ribbons.length - _ribbonsSeen);
  Future<void> markRibbonsSeen() async {
    if (_ribbonsSeen == _ribbons.length) return;
    _ribbonsSeen = _ribbons.length;
    notifyListeners();
    await _write(const ['ribbonsSeen']);
  }

  Tally get tally => _stats.toTally();

  // ---- tutorial flags
  bool get coachDone => _coachDone;
  Future<void> markCoachDone() async {
    if (_coachDone) return;
    _coachDone = true;
    notifyListeners();
    await _write(const ['coachDone']);
  }

  bool techSeen(int orderNumber) => _techSeen.contains(orderNumber);
  Future<void> markTechSeen(int orderNumber) async {
    if (!_techSeen.add(orderNumber)) return;
    notifyListeners();
    await _write(const ['techSeen']);
  }

  // ---- recording results (save immediately, judge ribbons, notify)

  /// Records any finished campaign run (served, refused or slumped; an
  /// abandoned run may be recorded too and only adds Notebook counters).
  /// [now] is the run's date for the window record.
  Future<ResultReport> recordOrder(int number, RunResult r, {required DateTime now}) async {
    if (number < 1 || number > campaignOrders) throw RangeError.range(number, 1, campaignOrders, 'number');
    _countCake(r);
    if (!_isServe(r)) {
      final ribbons = _judge(r);
      notifyListeners();
      await _write(const ['stats', 'ribbons']);
      return ResultReport(newRibbons: ribbons);
    }
    final stars = _stars(r);
    final prev = _orders[number];
    final firstServe = prev == null;
    final newBest = prev != null && r.points > prev.best;
    _orders[number] = OrderRecord(
      stars: math.max(stars, prev?.stars ?? 0),
      best: prev == null ? r.points : math.max(r.points, prev.best),
    );
    final lines = [
      ..._cakeTipLines(stars, r.goldenNeat),
      if (firstServe) const TipLine(TipSource.firstServe, 1, orderFirstServeTips),
    ];
    final tips = _pay(lines);
    final added = stars >= 2 &&
        _offerWindow(_windowCake('order-$number', orderTitle(number), PlayMode.order, ymd(now), r));
    final ribbons = _judge(r);
    notifyListeners();
    await _write(const ['orders', 'tips', 'window', 'stats', 'ribbons']);
    return ResultReport(
      tipsEarned: tips,
      tipLines: lines,
      newBest: newBest,
      firstServe: firstServe,
      addedToWindow: added,
      newRibbons: ribbons,
    );
  }

  /// Records a Today's Special run. [day] is the local date the run
  /// **started** (it may have ended after midnight).
  Future<ResultReport> recordSpecial(DateTime day, RunResult r) async {
    final d = ymd(day);
    final before = _special;
    _countCake(r);
    if (!_isServe(r)) {
      final ribbons = _judge(r);
      notifyListeners();
      await _write(const ['stats', 'ribbons']);
      return ResultReport(newRibbons: ribbons, streak: before.streak, previousStreak: before.streak);
    }
    final stars = _stars(r);
    final last = _dayNumber(before.lastServed);
    final dn = _dayNumber(d)!;
    // A date later than lastServed is a first serve: it pays and moves the
    // streak. The same date changes nothing; an earlier date (clock moved
    // back) only updates that day's best.
    final firstOfDate = last == null || dn > last;
    var streak = before.streak;
    var lastServed = before.lastServed;
    if (firstOfDate) {
      streak = (last != null && dn - last == 1) ? before.streak + 1 : 1;
      lastServed = d;
    }
    final sameDay = before.day == d;
    final newBest = sameDay && r.points > before.dayBest;
    _special = SpecialState(
      lastServed: lastServed,
      streak: streak,
      bestStreak: math.max(before.bestStreak, streak),
      day: d,
      dayBest: sameDay ? math.max(before.dayBest, r.points) : r.points,
      dayStars: sameDay ? math.max(before.dayStars, stars) : stars,
      paidToday: firstOfDate || (sameDay && before.paidToday),
    );
    _stats.longestStreak = math.max(_stats.longestStreak, _special.bestStreak);
    final lines = [
      ..._cakeTipLines(stars, r.goldenNeat),
      if (firstOfDate) const TipLine(TipSource.firstSpecialToday, 1, specialFirstServeTips),
    ];
    final tips = _pay(lines);
    final added = stars >= 2 &&
        _offerWindow(_windowCake('special-$d', "Today's Special", PlayMode.special, d, r));
    final ribbons = _judge(r);
    notifyListeners();
    await _write(const ['special', 'tips', 'window', 'stats', 'ribbons']);
    return ResultReport(
      tipsEarned: tips,
      tipLines: lines,
      newBest: newBest,
      addedToWindow: added,
      newRibbons: ribbons,
      streak: streak,
      previousStreak: before.streak,
      firstSpecialToday: firstOfDate,
    );
  }

  /// Records a finished Lunch Rush run (clock out or "Back to the Shop").
  /// Milestones follow from `s.served`; each pays once ever.
  Future<ResultReport> recordRush(RushSummary s) async {
    final served = math.max(0, s.served);
    final golden = math.max(0, s.goldenNeat);
    final reached = [for (final m in Rules.rushMilestones) if (m <= served) m];
    final paid = [for (final m in reached) if (!_rush.milestones.contains(m)) m];
    final newBestCakes = served > _rush.bestCakes;
    final newBestPoints = s.points > _rush.bestPoints;
    _rush = RushState(
      bestCakes: math.max(_rush.bestCakes, served),
      bestPoints: math.max(_rush.bestPoints, s.points),
      milestones: ({..._rush.milestones, ...paid}.toList()..sort()),
    );
    _stats
      ..cakesServed += served
      ..neatMarks += math.max(0, s.neat)
      ..goldenCherries += golden
      ..sugarRushes += math.max(0, s.sugarRushes)
      ..longestFlow = math.max(_stats.longestFlow, s.longestFlow)
      ..secondsPiping += math.max(0, s.seconds);
    final lines = [
      if (served > 0) TipLine(TipSource.rushCakes, served, 2 * served),
      if (golden > 0) TipLine(TipSource.golden, golden, 3 * golden),
      for (final m in paid)
        TipLine(TipSource.milestone, m, Rules.rushMilestoneTips[Rules.rushMilestones.indexOf(m)]),
    ];
    final tips = _pay(lines);
    final ribbons = _judge(null);
    notifyListeners();
    await _write(const ['rush', 'tips', 'stats', 'ribbons']);
    return ResultReport(
      tipsEarned: tips,
      tipLines: lines,
      newBest: newBestCakes || newBestPoints,
      newBestCakes: newBestCakes,
      newBestPoints: newBestPoints,
      milestones: paid,
      milestonesReached: reached,
      newRibbons: ribbons,
    );
  }

  /// Clears everything except the four settings.
  Future<void> wipe() async {
    _orders.clear();
    _tips = 0;
    _owned
      ..clear()
      ..addAll(pantryDefaults.values);
    _equipped
      ..clear()
      ..addAll(pantryDefaults);
    _window.clear();
    _special = _noSpecial;
    _rush = _noRush;
    _ribbons.clear();
    _ribbonsSeen = 0;
    _stats = _Stats();
    _coachDone = false;
    _techSeen.clear();
    notifyListeners();
    final p = _prefs;
    if (p == null) return;
    for (final k in p.getKeys().toList()) {
      if (!_settingKeys.contains(k)) await p.remove(k);
    }
    await p.setInt('v', schemaVersion);
  }

  // ---------------------------------------------------------------- helpers
  static bool _isServe(RunResult r) => r.served && r.stars >= 1;
  static int _stars(RunResult r) => r.stars.clamp(0, 3);

  static PantryItem? _item(String id) {
    for (final i in pantryItems) {
      if (i.id == id) return i;
    }
    return null;
  }

  static List<TipLine> _cakeTipLines(int stars, int golden) => [
        if (stars > 0) TipLine(TipSource.swirls, stars, 5 * stars),
        if (golden > 0) TipLine(TipSource.golden, golden, 3 * golden),
      ];

  int _pay(List<TipLine> lines) {
    final t = lines.fold(0, (a, l) => a + math.max(0, l.tips));
    _tips += t;
    _stats.tipsEarned += t;
    return t;
  }

  /// Notebook counters for one cake (any outcome).
  void _countCake(RunResult r) {
    _stats
      ..neatMarks += math.max(0, r.neat)
      ..goldenCherries += math.max(0, r.goldenNeat)
      ..sugarRushes += math.max(0, r.sugarRushes)
      ..longestFlow = math.max(_stats.longestFlow, r.longestFlow)
      ..secondsPiping += math.max(0, r.duration);
    if (_isServe(r)) _stats.cakesServed++;
  }

  WindowCake _windowCake(String id, String title, PlayMode mode, String date, RunResult r) => WindowCake(
        id: id,
        title: title,
        mode: mode,
        date: date,
        stars: _stars(r),
        points: r.points,
        runs: List.unmodifiable(r.piped),
        endTime: r.endTime,
        stand: equipped(PantryCategory.stands),
        tip: equipped(PantryCategory.tips),
      );

  /// Adds or replaces (only on more points) the entry; true if changed.
  bool _offerWindow(WindowCake c) {
    final i = _window.indexWhere((w) => w.id == c.id);
    if (i >= 0) {
      if (c.points <= _window[i].points) return false;
      _window.removeAt(i);
    }
    _window.insert(0, c);
    if (_window.length > windowCap) _window.removeRange(windowCap, _window.length);
    return true;
  }

  RibbonSnapshot get _snapshot => RibbonSnapshot(
        orderStars: {for (final e in _orders.entries) e.key: e.value.stars},
        cakesServed: _stats.cakesServed,
        goldenCherries: _stats.goldenCherries,
        longestFlow: _stats.longestFlow,
        sugarRushes: _stats.sugarRushes,
        bestStreak: _special.bestStreak,
        specialServed: _special.lastServed.isNotEmpty || _special.day.isNotEmpty,
        rushBestCakes: _rush.bestCakes,
        windowCount: _window.length,
        owned: _owned,
        itemsBought: _stats.itemsBought,
        earned: _ribbons.toSet(),
      );

  List<String> _judge(RunResult? cake) {
    final fresh = judgeRibbons(_snapshot, cake: cake);
    _ribbons.addAll(fresh);
    return fresh;
  }

  SpecialState _specialWith({required int streak}) => SpecialState(
        lastServed: _special.lastServed,
        streak: streak,
        bestStreak: _special.bestStreak,
        day: _special.day,
        dayBest: _special.dayBest,
        dayStars: _special.dayStars,
        paidToday: _special.paidToday,
      );

  // ---------------------------------------------------------------- persistence
  Future<void> _write(List<String> keys) async {
    final p = _prefs;
    if (p == null) return;
    for (final k in keys) {
      switch (k) {
        case 'orders':
          await p.setString(k, jsonEncode({
            for (final e in _orders.entries) '${e.key}': {'stars': e.value.stars, 'best': e.value.best},
          }));
        case 'tips':
          await p.setInt(k, _tips);
        case 'owned':
          await p.setString(k, jsonEncode(_owned.toList()));
        case 'equipped':
          await p.setString(k, jsonEncode({for (final e in _equipped.entries) e.key.name: e.value}));
        case 'window':
          await p.setString(k, jsonEncode([for (final w in _window) _windowToJson(w)]));
        case 'special':
          await p.setString(k, jsonEncode({
            'lastServed': _special.lastServed,
            'streak': _special.streak,
            'bestStreak': _special.bestStreak,
            'day': _special.day,
            'dayBest': _special.dayBest,
            'dayStars': _special.dayStars,
            'paidToday': _special.paidToday,
          }));
        case 'rush':
          await p.setString(k, jsonEncode({
            'bestCakes': _rush.bestCakes,
            'bestPoints': _rush.bestPoints,
            'milestones': _rush.milestones,
          }));
        case 'ribbons':
          await p.setString(k, jsonEncode(_ribbons));
        case 'ribbonsSeen':
          await p.setInt(k, _ribbonsSeen);
        case 'stats':
          await p.setString(k, jsonEncode(_stats.toJson()));
        case 'coachDone':
          await p.setBool(k, _coachDone);
        case 'techSeen':
          await p.setString(k, jsonEncode(_techSeen.toList()..sort()));
      }
    }
  }

  static Map<String, Object?> _windowToJson(WindowCake w) => {
        'id': w.id,
        'title': w.title,
        'mode': w.mode.name,
        'date': w.date,
        'stars': w.stars,
        'points': w.points,
        'runs': [for (final r in w.runs) r.toJson()],
        'endTime': w.endTime,
        'stand': w.stand,
        'tip': w.tip,
      };

  T? _read<T>(String key) {
    try {
      final v = _prefs?.get(key);
      return v is T ? v : null;
    } catch (_) {
      return null;
    }
  }

  Object? _json(String key) {
    final s = _read<String>(key);
    if (s == null) return null;
    try {
      return jsonDecode(s);
    } catch (_) {
      return null;
    }
  }

  void _readAll() {
    _sound = _read<bool>('sound') ?? true;
    _music = _read<bool>('music') ?? true;
    _vibration = _read<bool>('vibration') ?? true;
    _calmMotion = _read<bool>('calmMotion') ?? false;

    final orders = _json('orders');
    if (orders is Map) {
      for (final e in orders.entries) {
        final n = int.tryParse('${e.key}');
        final v = e.value;
        if (n == null || n < 1 || n > campaignOrders || v is! Map) continue;
        final stars = _int(v['stars']);
        if (stars == null || stars < 1) continue;
        _orders[n] = OrderRecord(stars: stars.clamp(1, 3), best: _int(v['best']) ?? 0);
      }
    }

    _tips = math.max(0, _read<int>('tips') ?? 0);

    final owned = _json('owned');
    if (owned is List) {
      for (final id in owned) {
        if (id is String && _item(id) != null) _owned.add(id);
      }
    }
    final equipped = _json('equipped');
    if (equipped is Map) {
      for (final c in PantryCategory.values) {
        final id = equipped[c.name];
        if (id is String && _owned.contains(id) && _item(id)?.category == c) _equipped[c] = id;
      }
    }

    final window = _json('window');
    if (window is List) {
      for (final w in window) {
        final cake = _windowFromJson(w);
        if (cake != null && _window.every((x) => x.id != cake.id) && _window.length < windowCap) {
          _window.add(cake);
        }
      }
    }

    final sp = _json('special');
    if (sp is Map) {
      _special = SpecialState(
        lastServed: _ymdOrEmpty(sp['lastServed']),
        streak: math.max(0, _int(sp['streak']) ?? 0),
        bestStreak: math.max(0, _int(sp['bestStreak']) ?? 0),
        day: _ymdOrEmpty(sp['day']),
        dayBest: _int(sp['dayBest']) ?? 0,
        dayStars: (_int(sp['dayStars']) ?? 0).clamp(0, 3),
        paidToday: sp['paidToday'] == true,
      );
    }

    final rush = _json('rush');
    if (rush is Map) {
      final ms = rush['milestones'];
      _rush = RushState(
        bestCakes: math.max(0, _int(rush['bestCakes']) ?? 0),
        bestPoints: math.max(0, _int(rush['bestPoints']) ?? 0),
        milestones: ms is List
            ? ({for (final m in ms) ?_int(m)}.where(Rules.rushMilestones.contains).toList()..sort())
            : const [],
      );
    }

    final ribbons = _json('ribbons');
    if (ribbons is List) {
      for (final id in ribbons) {
        if (id is String && !_ribbons.contains(id) && _isRibbon(id)) _ribbons.add(id);
      }
    }
    _ribbonsSeen = (_read<int>('ribbonsSeen') ?? 0).clamp(0, _ribbons.length);

    final stats = _json('stats');
    if (stats is Map) _stats = _Stats.fromJson(stats);

    _coachDone = _read<bool>('coachDone') ?? false;
    final tech = _json('techSeen');
    if (tech is List) {
      for (final n in tech) {
        final i = _int(n);
        if (i != null) _techSeen.add(i);
      }
    }
  }

  static bool _isRibbon(String id) => ribbonDefs.any((r) => r.id == id);

  static WindowCake? _windowFromJson(Object? w) {
    if (w is! Map) return null;
    try {
      final id = w['id'];
      if (id is! String) return null;
      final mode = PlayMode.values.firstWhere((m) => m.name == w['mode'], orElse: () => PlayMode.order);
      final runs = [for (final r in (w['runs'] as List)) PipedRun.fromJson(r as List)];
      final stand = w['stand'];
      final tip = w['tip'];
      return WindowCake(
        id: id,
        title: w['title'] is String ? w['title'] as String : '',
        mode: mode,
        date: _ymdOrEmpty(w['date']),
        stars: (_int(w['stars']) ?? 0).clamp(0, 3),
        points: _int(w['points']) ?? 0,
        runs: List.unmodifiable(runs),
        endTime: (w['endTime'] as num).toDouble(),
        stand: stand is String && _item(stand) != null ? stand : pantryDefaults[PantryCategory.stands]!,
        tip: tip is String && _item(tip) != null ? tip : pantryDefaults[PantryCategory.tips]!,
      );
    } catch (_) {
      return null;
    }
  }
}

class _Stats {
  _Stats();
  int cakesServed = 0;
  int neatMarks = 0;
  int goldenCherries = 0;
  int longestFlow = 0;
  int sugarRushes = 0;
  int longestStreak = 0;
  int tipsEarned = 0;
  double secondsPiping = 0;
  int itemsBought = 0;

  factory _Stats.fromJson(Map<dynamic, dynamic> j) {
    int i(String k) => math.max(0, _int(j[k]) ?? 0);
    final secs = j['secondsPiping'];
    return _Stats()
      ..cakesServed = i('cakesServed')
      ..neatMarks = i('neatMarks')
      ..goldenCherries = i('goldenCherries')
      ..longestFlow = i('longestFlow')
      ..sugarRushes = i('sugarRushes')
      ..longestStreak = i('longestStreak')
      ..tipsEarned = i('tipsEarned')
      ..secondsPiping = secs is num && secs.isFinite ? math.max(0, secs.toDouble()) : 0
      ..itemsBought = i('itemsBought');
  }

  Map<String, Object> toJson() => {
        'cakesServed': cakesServed,
        'neatMarks': neatMarks,
        'goldenCherries': goldenCherries,
        'longestFlow': longestFlow,
        'sugarRushes': sugarRushes,
        'longestStreak': longestStreak,
        'tipsEarned': tipsEarned,
        'secondsPiping': secondsPiping,
        'itemsBought': itemsBought,
      };

  Tally toTally() => Tally(
        cakesServed: cakesServed,
        neatMarks: neatMarks,
        goldenCherries: goldenCherries,
        longestFlow: longestFlow,
        sugarRushes: sugarRushes,
        longestStreak: longestStreak,
        tipsEarned: tipsEarned,
        secondsPiping: secondsPiping,
        itemsBought: itemsBought,
      );
}

int? _int(Object? v) => v is int ? v : (v is num && v.isFinite ? v.toInt() : null);

/// Day number (days since epoch, calendar-only) of a yyyy-mm-dd string.
int? _dayNumber(String s) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(s);
  if (m == null) return null;
  final d = DateTime.utc(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
  return d.millisecondsSinceEpoch ~/ Duration.millisecondsPerDay;
}

String _ymdOrEmpty(Object? v) => v is String && _dayNumber(v) != null ? v : '';

/// yyyy-mm-dd for a local date.
String ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
