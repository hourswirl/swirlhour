import 'package:flutter/widgets.dart';

import '../../audio/sfx.dart';
import '../../routes.dart';

/// Small helpers shared by the flow screens (phase 5).

/// "1 cake" / "3 cakes": the singular form at 1 (GDD §11).
String countOf(int n, String one, String many) => n == 1 ? '1 $one' : '${fmtInt(n)} $many';

/// Whole number with thousands separators: 12450 → "12,450".
String fmtInt(int n) {
  final neg = n < 0;
  final s = n.abs().toString();
  final b = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return neg ? '-$b' : b.toString();
}

/// "+1 tip" / "+15 tips".
String plusTips(int n) => n == 1 ? '+1 tip' : '+${fmtInt(n)} tips';

/// The local calendar date of [t] (midnight).
DateTime dateOnly(DateTime t) => DateTime(t.year, t.month, t.day);

/// Pops back to the route named [name] if it is on the stack; otherwise
/// replaces the stack above the Shop Front (or everything, for the Shop
/// Front itself) with a fresh [name] route.
///
/// Every target (Shop Front, Order Books, Order Card) is a shop-music
/// screen, and the result screens that call this follow a silent run, so
/// the shop loop starts again here (an Order Books or Order Card already on
/// the stack is popped back to, not rebuilt, so it can't start it itself).
void popToOrPush(BuildContext context, String name, {Object? arguments}) {
  Audio.instance.music(MusicTrack.shop);
  final nav = Navigator.of(context);
  var found = false;
  nav.popUntil((r) {
    if (r.settings.name == name) found = true;
    return found || r.isFirst;
  });
  if (found) return;
  nav.pushNamedAndRemoveUntil(name, (r) => name != Routes.shop && r.settings.name == Routes.shop, arguments: arguments);
}

/// Back to the Shop Front (the hub refreshes itself when it shows again).
void goShop(BuildContext context) => popToOrPush(context, Routes.shop);

/// Lays [child] out at the full available width and scales it down (never
/// up) when it is taller than the space it gets. Keeps scene labels from
/// overflowing on 360×640 while wrapping text normally.
class FitWidth extends StatelessWidget {
  const FitWidth({super.key, required this.child, this.alignment = Alignment.center});
  final Widget child;
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, k) => FittedBox(
      fit: BoxFit.scaleDown,
      alignment: alignment,
      child: SizedBox(width: k.maxWidth, child: child),
    ),
  );
}
