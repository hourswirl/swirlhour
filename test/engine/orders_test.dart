import 'package:flutter_test/flutter_test.dart';
import 'package:swirl_hour/engine/model.dart';
import 'package:swirl_hour/engine/orders.dart';
import 'package:swirl_hour/engine/rules.dart';

void main() {
  test('books and orders tables', () {
    expect(books.length, 4);
    expect(books.map((b) => b.count).toList(), [9, 11, 12, 14]);
    expect(books.map((b) => b.figure).join(), 'ABCD');
    expect(orders.length, orderCount);
    for (var n = 1; n <= orderCount; n++) {
      final o = orderInfo(n);
      expect(o.number, n);
      expect(n, inInclusiveRange(bookOf(n).first, bookOf(n).last));
      expect(o.title, isNotEmpty);
      expect(o.customer, isNotEmpty);
    }
    expect(orderInfo(1).customer, 'Pip the Wren');
    expect(orderInfo(46).title, 'Grand Finale Showpiece');
    expect(books[0].portrait, 'assets/art/customer_book1.png');
  });

  test('book first and last orders use the book end dials', () {
    expect(dialsForOrder(1).length, 14);
    expect(dialsForOrder(9).length, 22);
    expect(dialsForOrder(33).swaps, 1);
    expect(dialsForOrder(46).swaps, 3);
    expect(dailyDials.length, 30);
    expect(dailyDials.swaps, 2);
  });

  test('rush dials: speed cap and gap floors', () {
    final r0 = rushDials(0);
    expect(r0.length, 8.0);
    expect(r0.gapMin, 0.2955);
    final r60 = rushDials(60);
    expect(r60.bandMin, closeTo(0.5182 / Rules.rushSpeedCap, 1e-15));
    expect(r60.gapMin, Rules.rushGapMinFloor);
    expect(r60.gapMax, Rules.rushGapMaxFloor);
    expect(rushDials(100).bandMax, r60.bandMax);
  });

  test('cakes are inside their dials', () {
    for (var n = 1; n <= orderCount; n++) {
      final c = cakeForOrder(n);
      expect(c.marks.first.t0, greaterThanOrEqualTo(Rules.leadIn));
      expect(c.marks.last.t1, lessThanOrEqualTo(Rules.leadIn + c.length + 1e-9));
      for (final m in c.marks) {
        if (m.kind == MarkKind.dot) expect(m.golden, isFalse);
      }
    }
  });
}
