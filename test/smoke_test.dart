import 'package:flutter_test/flutter_test.dart';
import 'package:swirl_hour/routes.dart';
import 'package:swirl_hour/screens/shop_front_screen.dart';
import 'package:flutter/material.dart';

void main() {
  testWidgets('shell builds a placeholder screen', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: ShopFrontScreen()));
    expect(find.text('Sprinkleforge Bakery'), findsOneWidget);
    expect(Routes.shop, '/shop');
  });
}
