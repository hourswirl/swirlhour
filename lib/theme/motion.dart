import 'package:flutter/widgets.dart';

import '../data/store_scope.dart';

/// True when non-essential motion should be removed: the in-game "Calm motion"
/// setting, or the system's disable-animations accessibility flag.
bool calmMotion(BuildContext context) {
  final sys = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
  final store = StoreScope.maybeOf(context);
  return sys || (store?.calmMotion ?? false);
}

/// Motion tokens (docs/DESIGN_LANGUAGE.md "Motion rules").
abstract final class Motion {
  static const transition = Duration(milliseconds: 280);
  static const calmTransition = Duration(milliseconds: 150);
  static const press = Duration(milliseconds: 80);
  static const release = Duration(milliseconds: 220);
  static const gradePop = Duration(milliseconds: 600);
  static const bagSwap = Duration(milliseconds: 600);
}
