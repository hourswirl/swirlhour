// RNG, imul32 and composer against docs/prototype/fixtures.json. Also run
// with `flutter test --platform chrome test/engine/rng_test.dart` to prove
// the web build gets the same bits.
import 'package:flutter_test/flutter_test.dart';
import 'package:swirl_hour/engine/composer.dart';
import 'package:swirl_hour/engine/orders.dart';
import 'package:swirl_hour/engine/rng.dart';

import 'fixtures_data.dart';
import 'helpers.dart';

void main() {
  final f = fixtures();

  test('fixture format 2; embedded copy equals the file', () {
    expect(f['format'], 2);
    final file = fixturesFileText();
    if (file != null) expect(fixturesJson, file);
  });

  test('Mulberry32(12345) sequence', () {
    final r = f['rng'] as Map<String, dynamic>;
    final rng = Mulberry32(r['seed'] as int);
    for (final v in r['next'] as List) {
      expect(rng.next(), d(v));
    }
  });

  test('range and chance use next()', () {
    final a = Mulberry32(99), b = Mulberry32(99);
    expect(a.range(2, 5), 2 + 3 * b.next());
    final v = b.next();
    expect(a.chance(0.5), v < 0.5);
  });

  test('imul32 table', () {
    for (final row in f['imul32'] as List) {
      final r = row as List;
      expect(imul32(r[0] as int, r[1] as int), r[2], reason: '$r');
    }
    expect(imul32(-1, -1), 1);
    expect(imul32(0x1FFFFFFFF, 3), imul32(0xFFFFFFFF, 3));
  });

  test('seedBump equals the fixture table', () {
    expect(seedBump, f['seedBump']);
    expect(seedBump.length, orderCount);
  });

  test('all 46 orders compose exactly as the prototype', () {
    final orders = f['orders'] as Map<String, dynamic>;
    expect(orders.length, 46);
    for (var n = 1; n <= orderCount; n++) {
      final j = orders['$n'] as Map<String, dynamic>;
      expect(orderSeed(n), j['seed'], reason: 'order $n seed');
      expectDials(dialsForOrder(n), j['dials'] as Map<String, dynamic>, 'order $n');
      expectCake(cakeForOrder(n), j, 'order $n');
    }
  });

  test("Today's Special for 2026-12-04", () {
    final j = (f['daily'] as Map<String, dynamic>)['2026-12-04'] as Map<String, dynamic>;
    expect(j['ymd'], 20261204);
    final day = DateTime(2026, 12, 4, 23, 59);
    expect(dailySeed(day), 2941667092);
    expect(dailySeed(day), j['seed']);
    expectDials(dailyDials, j['dials'] as Map<String, dynamic>, 'daily');
    expectCake(cakeForDate(day), j, 'daily');
    expect(cakeForDate(day).bells.length, 2);
  });

  test('Lunch Rush cakes k = 0, 10, 25', () {
    final rush = f['rush'] as Map<String, dynamic>;
    for (final k in [0, 10, 25]) {
      final j = rush['$k'] as Map<String, dynamic>;
      final runSeed = j['runSeed'] as int;
      expect(j['k'], k);
      expect(rushSeed(runSeed, k), j['seed'], reason: 'rush $k seed');
      expectDials(rushDials(k), j['dials'] as Map<String, dynamic>, 'rush $k');
      expectCake(cakeForRush(runSeed, k), j, 'rush $k');
      expectCake(compose(j['seed'] as int, rushDials(k)), j, 'rush $k via compose');
    }
  });

  test('rush seed masks to 32 bits', () {
    expect(rushSeed(0x7FFFFFFF, 5), (0x7FFFFFFF * 131 + 5) % 4294967296);
  });
}
