import 'composer.dart';
import 'model.dart';
import 'rng.dart';
import 'rules.dart';

/// One Order Book (chapter).
class BookInfo {
  const BookInfo({
    required this.index,
    required this.name,
    required this.first,
    required this.last,
    required this.figure,
    required this.technique,
    required this.portrait,
  });

  /// 0..3
  final int index;
  final String name;

  /// First and last order numbers (1-based, inclusive).
  final int first;
  final int last;

  /// Technique plate letter: A, B, C or D.
  final String figure;

  /// Technique plate text (copy sheet).
  final String technique;

  /// `assets/art/customer_bookN.png`
  final String portrait;

  int get count => last - first + 1;
}

/// One campaign order.
class OrderInfo {
  const OrderInfo({required this.number, required this.book, required this.title, required this.customer});
  final int number; // 1..46
  final int book; // 0..3
  final String title;
  final String customer; // "Pip the Wren" (shown as "for Pip the Wren")
}

const int orderCount = 46;

const List<BookInfo> _books = [
  BookInfo(
    index: 0,
    name: 'Birthday Counter',
    first: 1,
    last: 9,
    figure: 'A',
    technique: 'Left thumb pink, right thumb mint. Lift between marks.',
    portrait: 'assets/art/customer_book1.png',
  ),
  BookInfo(
    index: 1,
    name: 'Wedding Tiers',
    first: 10,
    last: 20,
    figure: 'B',
    technique: 'Both thumbs together pipe cream.',
    portrait: 'assets/art/customer_book2.png',
  ),
  BookInfo(
    index: 2,
    name: 'Carnival Stall',
    first: 21,
    last: 32,
    figure: 'C',
    technique: 'Dots are quick taps. Hold too long and you smudge.',
    portrait: 'assets/art/customer_book3.png',
  ),
  BookInfo(
    index: 3,
    name: 'Grand Bake Show',
    first: 33,
    last: 46,
    figure: 'D',
    technique: 'When the bell rings, your bags swap sides.',
    portrait: 'assets/art/customer_book4.png',
  ),
];

const _coco = 'Coco the Parrot', _barnaby = 'Barnaby Bear', _storks = 'the Stilt Storks';
const _mouflon = 'Madame Mouflon', _maple = 'Mister Maple Tortoise';

const List<OrderInfo> _orders = [
  // Book 1: Birthday Counter
  OrderInfo(number: 1, book: 0, title: "Pip's 7th Birthday", customer: 'Pip the Wren'),
  OrderInfo(number: 2, book: 0, title: "Grandpa Badger's 80th", customer: 'Grandpa Badger'),
  OrderInfo(number: 3, book: 0, title: 'The Otter Twins Turn 5', customer: 'the Otter Twins'),
  OrderInfo(number: 4, book: 0, title: "Hazel's Half-Birthday", customer: 'Hazel Hare'),
  OrderInfo(number: 5, book: 0, title: "Moss's Surprise Party", customer: 'Moss the Mole'),
  OrderInfo(number: 6, book: 0, title: "Little Fennec's First", customer: 'Little Fennec'),
  OrderInfo(number: 7, book: 0, title: "Captain Puffin's 60th", customer: 'Captain Puffin'),
  OrderInfo(number: 8, book: 0, title: "Juniper's Sweet Sixteen", customer: 'Juniper Fox'),
  OrderInfo(number: 9, book: 0, title: 'The Big Burrow Bash', customer: 'the whole warren'),
  // Book 2: Wedding Tiers
  OrderInfo(number: 10, book: 1, title: 'Daisy & Dorian', customer: 'Daisy & Dorian'),
  OrderInfo(number: 11, book: 1, title: 'The Heron Vows', customer: 'the Herons'),
  OrderInfo(number: 12, book: 1, title: "The Badgers' Big Day", customer: 'the Badgers'),
  OrderInfo(number: 13, book: 1, title: 'Clover & Quill', customer: 'Clover & Quill'),
  OrderInfo(number: 14, book: 1, title: 'The Lakeside Swans', customer: 'the Lakeside Swans'),
  OrderInfo(number: 15, book: 1, title: 'Bramble & Bea', customer: 'Bramble & Bea'),
  OrderInfo(number: 16, book: 1, title: 'The Moonlit Moths', customer: 'the Moonlit Moths'),
  OrderInfo(number: 17, book: 1, title: 'Pebble & Pike', customer: 'Pebble & Pike'),
  OrderInfo(number: 18, book: 1, title: 'The Orchard Owls', customer: 'the Orchard Owls'),
  OrderInfo(number: 19, book: 1, title: 'Sorrel & Saffron', customer: 'Sorrel & Saffron'),
  OrderInfo(number: 20, book: 1, title: 'The Grand Tiered Gala', customer: 'the whole wedding party'),
  // Book 3: Carnival Stall
  OrderInfo(number: 21, book: 2, title: 'Ferris Wheel Fairy Cake', customer: _coco),
  OrderInfo(number: 22, book: 2, title: 'Hook-a-Duck Sponge', customer: _barnaby),
  OrderInfo(number: 23, book: 2, title: "Juggler's Jumble", customer: _storks),
  OrderInfo(number: 24, book: 2, title: 'Candy Stripe Stack', customer: _coco),
  OrderInfo(number: 25, book: 2, title: 'Tightrope Torte', customer: _barnaby),
  OrderInfo(number: 26, book: 2, title: 'Carousel Crown', customer: _storks),
  OrderInfo(number: 27, book: 2, title: 'Big Top Bundt', customer: _coco),
  OrderInfo(number: 28, book: 2, title: "Strongbear's Slab", customer: _barnaby),
  OrderInfo(number: 29, book: 2, title: "Acrobat's Angel Cake", customer: _storks),
  OrderInfo(number: 30, book: 2, title: 'Lantern Parade Loaf', customer: _coco),
  OrderInfo(number: 31, book: 2, title: 'Helter-Skelter Spiral', customer: _barnaby),
  OrderInfo(number: 32, book: 2, title: 'The Midway Marvel', customer: _storks),
  // Book 4: Grand Bake Show
  OrderInfo(number: 33, book: 3, title: 'Heat One: Sugar Rush Sponge', customer: _mouflon),
  OrderInfo(number: 34, book: 3, title: 'Heat Two: Lemon Lattice', customer: _maple),
  OrderInfo(number: 35, book: 3, title: "The Judges' Teatime", customer: _mouflon),
  OrderInfo(number: 36, book: 3, title: 'Ribbon Roll Round', customer: _maple),
  OrderInfo(number: 37, book: 3, title: 'Quarter-Final Gâteau', customer: _mouflon),
  OrderInfo(number: 38, book: 3, title: 'The Swap Shuffle', customer: _maple),
  OrderInfo(number: 39, book: 3, title: "Bell-Ringer's Battenberg", customer: _mouflon),
  OrderInfo(number: 40, book: 3, title: 'Semi-Final Spire', customer: _maple),
  OrderInfo(number: 41, book: 3, title: 'The Crowd Pleaser', customer: _mouflon),
  OrderInfo(number: 42, book: 3, title: 'Golden Whisk Sponge', customer: _maple),
  OrderInfo(number: 43, book: 3, title: 'The Final Proof', customer: _mouflon),
  OrderInfo(number: 44, book: 3, title: 'Gilded Gâteau', customer: _maple),
  OrderInfo(number: 45, book: 3, title: 'The Tallest Tier', customer: _mouflon),
  OrderInfo(number: 46, book: 3, title: 'Grand Finale Showpiece', customer: _mouflon),
];

List<BookInfo> get books => _books;
List<OrderInfo> get orders => _orders;
OrderInfo orderInfo(int number) => orders[number - 1];
BookInfo bookOf(int number) => books[orderInfo(number).book];

// ------------------------------------------------------------------ dials
// Each book's first (a) and last (b) dial sets, prototype `BOOKS`.
const List<(Dials, Dials)> _bookDials = [
  (
    Dials(length: 14, bandMin: 0.9, bandMax: 1.6, gapMin: 0.55, gapMax: 0.9, dot: 0.0, cream: 0.0, golden: 0.0, joined: 0.0, swaps: 0, ramp: 0.0),
    Dials(length: 22, bandMin: 0.5, bandMax: 1.0, gapMin: 0.3, gapMax: 0.5, dot: 0.0, cream: 0.0, golden: 0.05, joined: 0.0, swaps: 0, ramp: 0.0),
  ),
  (
    Dials(length: 20, bandMin: 0.6, bandMax: 1.1, gapMin: 0.34, gapMax: 0.55, dot: 0.0, cream: 0.3, golden: 0.05, joined: 0.0, swaps: 0, ramp: 0.15),
    Dials(length: 30, bandMin: 0.42, bandMax: 0.85, gapMin: 0.24, gapMax: 0.42, dot: 0.0, cream: 0.4, golden: 0.08, joined: 0.3, swaps: 0, ramp: 0.45),
  ),
  (
    Dials(length: 24, bandMin: 0.6, bandMax: 1.1, gapMin: 0.35, gapMax: 0.55, dot: 0.2, cream: 0.25, golden: 0.1, joined: 0.15, swaps: 0, ramp: 0.2),
    Dials(length: 34, bandMin: 0.45, bandMax: 0.9, gapMin: 0.25, gapMax: 0.45, dot: 0.35, cream: 0.3, golden: 0.12, joined: 0.3, swaps: 0, ramp: 0.4),
  ),
  (
    Dials(length: 28, bandMin: 0.55, bandMax: 1.0, gapMin: 0.3, gapMax: 0.5, dot: 0.25, cream: 0.3, golden: 0.1, joined: 0.25, swaps: 1, ramp: 0.3),
    Dials(length: 44, bandMin: 0.42, bandMax: 0.8, gapMin: 0.24, gapMax: 0.4, dot: 0.35, cream: 0.3, golden: 0.12, joined: 0.35, swaps: 3, ramp: 0.5),
  ),
];

/// Exactly `a + (b - a) * (i / (n - 1))` per dial; swaps rounded half away
/// from zero (no value lands on .5, so it equals the prototype's `round`).
Dials _interpolate(int book, int i) {
  final (a, b) = _bookDials[book];
  final f = i / (_books[book].count - 1);
  double lerp(double x, double y) => x + (y - x) * f;
  return Dials(
    length: lerp(a.length, b.length),
    bandMin: lerp(a.bandMin, b.bandMin),
    bandMax: lerp(a.bandMax, b.bandMax),
    gapMin: lerp(a.gapMin, b.gapMin),
    gapMax: lerp(a.gapMax, b.gapMax),
    dot: lerp(a.dot, b.dot),
    cream: lerp(a.cream, b.cream),
    golden: lerp(a.golden, b.golden),
    joined: lerp(a.joined, b.joined),
    swaps: lerp(a.swaps.toDouble(), b.swaps.toDouble()).round(),
    ramp: lerp(a.ramp, b.ramp),
  );
}

/// Dials for campaign order [number] (1..46).
Dials dialsForOrder(int number) {
  final info = orderInfo(number);
  return _interpolate(info.book, number - _books[info.book].first);
}

/// Per-order seed bumps (index 0 = order 1), GDD §3, prototype `SEED_BUMP`.
const List<int> seedBump = [
  22, 27, 1, 54, 6, 56, 1, 2, 32, // book 1 (orders 1-9)
  53, 52, 36, 10, 49, 42, 3, 52, 51, 57, 8, // book 2 (orders 10-20)
  45, 41, 23, 1, 28, 17, 46, 44, 5, 43, 26, 52, // book 3 (orders 21-32)
  40, 41, 58, 38, 33, 6, 0, 15, 8, 41, 52, 7, 1, 25, // book 4 (orders 33-46)
];

int orderSeed(int number) => 1000 + number * 7919 + seedBump[number - 1] * Rules.seedBumpStep;
CakeSpec cakeForOrder(int number) => compose(orderSeed(number), dialsForOrder(number));

// ------------------------------------------------------------------ Today's Special
/// Seed for the local date [day] (only year, month and day are used).
int dailySeed(DateTime day) => imul32(day.year * 10000 + day.month * 100 + day.day, 2654435761);

/// Book 4, order index 4 dials with length 30.
Dials get dailyDials => _interpolate(3, 4).copyWith(length: 30.0);
CakeSpec cakeForDate(DateTime day) => compose(dailySeed(day), dailyDials);

// ------------------------------------------------------------------ Lunch Rush
const Dials _rushBase = Dials(
  length: 8.0,
  bandMin: 0.5182,
  bandMax: 0.9909,
  gapMin: 0.2955,
  gapMax: 0.4955,
  dot: 0.2818,
  cream: 0.2773,
  golden: 0.1109,
  joined: 0.2318,
  swaps: 0,
  ramp: 0.3091,
);

/// Lunch Rush cake [k] (0-based) of a run: band and gap dials divided by
/// `sp = min(1.9, 1 + 0.045*k)`, gaps then floored at 0.22 / 0.3 s.
Dials rushDials(int k) {
  final sp = _min(Rules.rushSpeedCap, 1 + Rules.rushSpeedStep * k);
  final b = _rushBase;
  return b.copyWith(
    bandMin: b.bandMin / sp,
    bandMax: b.bandMax / sp,
    gapMin: _max(Rules.rushGapMinFloor, b.gapMin / sp),
    gapMax: _max(Rules.rushGapMaxFloor, b.gapMax / sp),
  );
}

/// Seed of Lunch Rush cake [k]: `(runSeed*131 + k) & 0xFFFFFFFF`. [runSeed]
/// is the run's start time in ms masked to 31 bits.
int rushSeed(int runSeed, int k) => (runSeed * 131 + k) & 0xFFFFFFFF;
CakeSpec cakeForRush(int runSeed, int k) => compose(rushSeed(runSeed, k), rushDials(k));

// Python's min/max keep the first argument on ties; equal doubles are
// identical anyway, so these are plain comparisons.
double _min(double a, double b) => b < a ? b : a;
double _max(double a, double b) => b > a ? b : a;
