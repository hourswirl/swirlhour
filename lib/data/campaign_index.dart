/// Campaign facts the store needs: book ranges and order titles (GDD §4).
///
/// A local copy on purpose: `lib/engine/orders.dart` (`books`, `orders`) was
/// still stubbed while phase 3 was built, and the store must not throw when
/// the engine tables are missing. Keep this in sync with `orders.dart`
/// (`test/data/` checks the shape; phase 9 can cross-check the two).
library;

/// Number of campaign orders (equals `orderCount` in `lib/engine/orders.dart`).
const int campaignOrders = 46;

/// Total swirls available in the campaign (46 × 3).
const int campaignSwirls = campaignOrders * 3;

/// First and last order (1-based, inclusive) of each Order Book, by index 0..3.
const List<(int first, int last)> bookRanges = [(1, 9), (10, 20), (21, 32), (33, 46)];

/// Order Book index (0..3) of order [number] (1..46).
int bookIndexOf(int number) {
  for (var b = 0; b < bookRanges.length; b++) {
    if (number >= bookRanges[b].$1 && number <= bookRanges[b].$2) return b;
  }
  throw RangeError.range(number, 1, campaignOrders, 'number');
}

/// Order titles 1..46 (index = number - 1), as in GDD §4.
const List<String> orderTitles = [
  "Pip's 7th Birthday",
  "Grandpa Badger's 80th",
  'The Otter Twins Turn 5',
  "Hazel's Half-Birthday",
  "Moss's Surprise Party",
  "Little Fennec's First",
  "Captain Puffin's 60th",
  "Juniper's Sweet Sixteen",
  'The Big Burrow Bash',
  'Daisy & Dorian',
  'The Heron Vows',
  "The Badgers' Big Day",
  'Clover & Quill',
  'The Lakeside Swans',
  'Bramble & Bea',
  'The Moonlit Moths',
  'Pebble & Pike',
  'The Orchard Owls',
  'Sorrel & Saffron',
  'The Grand Tiered Gala',
  'Ferris Wheel Fairy Cake',
  'Hook-a-Duck Sponge',
  "Juggler's Jumble",
  'Candy Stripe Stack',
  'Tightrope Torte',
  'Carousel Crown',
  'Big Top Bundt',
  "Strongbear's Slab",
  "Acrobat's Angel Cake",
  'Lantern Parade Loaf',
  'Helter-Skelter Spiral',
  'The Midway Marvel',
  'Heat One: Sugar Rush Sponge',
  'Heat Two: Lemon Lattice',
  "The Judges' Teatime",
  'Ribbon Roll Round',
  'Quarter-Final Gâteau',
  'The Swap Shuffle',
  "Bell-Ringer's Battenberg",
  'Semi-Final Spire',
  'The Crowd Pleaser',
  'Golden Whisk Sponge',
  'The Final Proof',
  'Gilded Gâteau',
  'The Tallest Tier',
  'Grand Finale Showpiece',
];

/// Title of order [number] (1..46).
String orderTitle(int number) => orderTitles[number - 1];
