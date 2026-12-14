import 'package:flutter_test/flutter_test.dart';
import 'package:swirl_hour/app.dart';
import 'package:swirl_hour/audio/sfx.dart';
import 'package:swirl_hour/routes.dart';
import 'package:swirl_hour/screens/shop_front_screen.dart';

import 'flow_helpers.dart';

/// On web the URL keeps the last route name (e.g. /#/pipe). A page reload
/// starts the app on that name with no route arguments; the app must still
/// open on the splash, then the Shop Front, with nothing stacked under it.
void main() {
  setUpAll(() => Audio.disabled = true);

  for (final name in [
    Routes.pipe,
    Routes.orderCard,
    Routes.orderUp,
    Routes.slumped,
    Routes.closing,
    Routes.pantry,
    Routes.privacy,
    '/no-such-page',
  ]) {
    testWidgets('a reload on $name opens the splash then the Shop Front', (tester) async {
      tester.platformDispatcher.defaultRouteNameTestValue = name;
      addTearDown(tester.platformDispatcher.clearDefaultRouteNameTestValue);
      final store = await memStore(served: 3);
      tester.view.physicalSize = phone;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(SwirlHourApp(store: store));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(ShopFrontScreen), findsOneWidget);
      expect(navigatorCanPop(tester), isFalse);
    });
  }
}
