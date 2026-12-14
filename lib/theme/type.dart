import 'package:flutter/painting.dart';

import 'palette.dart';

/// Baloo 2 type scale (docs/DESIGN_LANGUAGE.md "Typography").
abstract final class TypeScale {
  static const family = 'Baloo2';
  static const _tab = [FontFeature.tabularFigures()];

  static const display = TextStyle(
      fontFamily: family, fontSize: 44, fontWeight: FontWeight.w800, height: 1.0, letterSpacing: -0.5, color: Palette.ink);
  static const title = TextStyle(fontFamily: family, fontSize: 28, fontWeight: FontWeight.w800, height: 1.1, color: Palette.ink);
  static const heading = TextStyle(fontFamily: family, fontSize: 20, fontWeight: FontWeight.w800, height: 1.2, color: Palette.ink);
  static const body = TextStyle(fontFamily: family, fontSize: 16, fontWeight: FontWeight.w400, height: 1.4, color: Palette.ink);
  static const caption = TextStyle(fontFamily: family, fontSize: 13, fontWeight: FontWeight.w600, height: 1.3, color: Palette.inkSoft);
  static const button = TextStyle(fontFamily: family, fontSize: 18, fontWeight: FontWeight.w800, height: 1.0, color: Palette.ink);
  static const hud = TextStyle(
      fontFamily: family, fontSize: 18, fontWeight: FontWeight.w800, height: 1.0, color: Palette.ink, fontFeatures: _tab);
  static const clock = TextStyle(
      fontFamily: family, fontSize: 40, fontWeight: FontWeight.w800, height: 1.0, color: Palette.ink, fontFeatures: _tab);
  static const grade = TextStyle(fontFamily: family, fontSize: 26, fontWeight: FontWeight.w800, height: 1.0, color: Palette.ink);
}
