import 'package:flutter_test/flutter_test.dart';
import 'package:swirl_hour/engine/orders.dart';
import 'package:swirl_hour/engine/run.dart';
import 'package:swirl_hour/game/run_controller.dart';

void main() {
  test('the bags land exactly on the bell, when the colours swap', () {
    final cake = [for (var n = 1; n <= orderCount; n++) cakeForOrder(n)].firstWhere((c) => c.bells.isNotEmpty);
    final run = PipingRun(cake);
    final b = cake.bells.first;
    expect(bagSwapAt(cake, b - 0.61), 0);
    expect(bagSwapAt(cake, b - 0.3), closeTo(0.5, 1e-9)); // crossing mid-way
    expect(bagSwapAt(cake, b - 0.001), lessThan(1));
    expect(run.swappedAt(b - 0.001), isFalse);
    expect(bagSwapAt(cake, b), 1);
    expect(run.swappedAt(b), isTrue);
    // Calm motion: no travel, a jump at the bell.
    expect(bagSwapAt(cake, b - 0.001, calm: true), 0);
    expect(bagSwapAt(cake, b, calm: true), 1);
  });
}
