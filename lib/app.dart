import 'package:flutter/material.dart';

import 'data/progress_store.dart';
import 'data/store_scope.dart';
import 'routes.dart';
import 'screens/back_room_screen.dart';
import 'screens/order_books_screen.dart';
import 'screens/order_card_screen.dart';
import 'screens/pantry_screen.dart';
import 'screens/piping/piping_screen.dart';
import 'screens/piping_lessons_screen.dart';
import 'screens/privacy_note_screen.dart';
import 'screens/results/cake_slumped_screen.dart';
import 'screens/results/closing_time_screen.dart';
import 'screens/results/order_up_screen.dart';
import 'screens/ribbons_screen.dart';
import 'screens/shop_front_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/window_screen.dart';
import 'theme/motion.dart';
import 'theme/theme.dart';

class SwirlHourApp extends StatelessWidget {
  const SwirlHourApp({super.key, required this.store, this.initialRoute = Routes.splash});
  final ProgressStore store;
  final String initialRoute;

  @override
  Widget build(BuildContext context) => StoreScope(
    store: store,
    child: MaterialApp(
      title: 'Swirl Hour',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      initialRoute: initialRoute,
      // Only this app's own initial route, never the platform's: on web the
      // URL keeps the last route name (/#/pipe), and a page reload must not
      // rebuild a screen without its arguments or stack '/' under it.
      onGenerateInitialRoutes: (_) => [onGenerateRoute(RouteSettings(name: initialRoute))],
      onGenerateRoute: onGenerateRoute,
    ),
  );
}

Route<dynamic> onGenerateRoute(RouteSettings s) {
  final a = s.arguments;
  final Widget page = switch ((s.name, a)) {
    (Routes.splash, _) => const SplashScreen(),
    (Routes.books, _) => OrderBooksScreen(args: a is BooksArgs ? a : const BooksArgs()),
    (Routes.orderCard, OrderCardArgs a) => OrderCardScreen(args: a),
    (Routes.pipe, PipeArgs a) => PipingScreen(args: a),
    (Routes.orderUp, OrderUpArgs a) => OrderUpScreen(args: a),
    (Routes.slumped, SlumpedArgs a) => CakeSlumpedScreen(args: a),
    (Routes.closing, ClosingArgs a) => ClosingTimeScreen(args: a),
    (Routes.window, _) => const WindowScreen(),
    (Routes.pantry, _) => const PantryScreen(),
    (Routes.ribbons, _) => const RibbonsScreen(),
    (Routes.backRoom, _) => const BackRoomScreen(),
    (Routes.lessons, _) => const PipingLessonsScreen(),
    (Routes.privacy, _) => const PrivacyNoteScreen(),
    // The Shop Front, an unknown name, or a screen whose arguments are lost.
    _ => const ShopFrontScreen(),
  };
  return ManualPageRoute(builder: (_) => page, settings: s);
}

/// The screen transition (DESIGN_LANGUAGE motion table): the new page fades
/// in while rising 6% of the screen, 280 ms, easeOutCubic, like a plate laid
/// on the counter. Calm motion (setting or system flag): a 150 ms fade only.
class ManualPageRoute<T> extends MaterialPageRoute<T> {
  ManualPageRoute({required super.builder, super.settings});

  @override
  Duration get transitionDuration => Motion.transition;

  @override
  Duration get reverseTransitionDuration => Motion.transition;

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (calmMotion(context)) {
      final share = Motion.calmTransition.inMicroseconds / Motion.transition.inMicroseconds;
      return FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Interval(0, share)),
        child: child,
      );
    }
    final a = CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
    return FadeTransition(
      opacity: a,
      child: SlideTransition(
        position: Tween(begin: const Offset(0, 0.06), end: Offset.zero).animate(a),
        child: child,
      ),
    );
  }
}
