import 'package:flutter/painting.dart';

/// Every colour in the game. Each has exactly one job (docs/DESIGN_LANGUAGE.md).
abstract final class Palette {
  static const paper = Color(0xFFFFF4E0); // screen background
  static const paperDeep = Color(0xFFF8E2BC); // plates, panels, counter, pressed
  static const ink = Color(0xFF3A2117); // text, linework, dotted guides, icons
  static const inkSoft = Color(0xFF6E4A3A); // secondary text, captions, disabled
  static const pink = Color(0xFFEE6F98); // pink frosting (with stripes)
  static const pinkDeep = Color(0xFFB93A64); // pink outlines / pink text
  static const mint = Color(0xFF4FBF9F); // mint frosting (with dots)
  static const mintDeep = Color(0xFF1F7A60); // mint outlines, success, Neat!
  static const cream = Color(0xFFFFFBF2); // cream frosting (outlined in ink)
  static const cherry = Color(0xFFC9283E); // primary action buttons
  static const caramel = Color(0xFFB4541F); // fail: blob, smudge, slump, can't afford
  static const gold = Color(0xFFE3A12B); // the accent: cherries, Sugar Rush, tips
  static const sponge = Color(0xFFF1C27A); // cake body
  static const board = Color(0xFF8A5537); // turntable, stand wood, shelf edges
}
