import 'package:flutter/services.dart';

/// Haptics, gated by the Vibration setting. Never throws.
class Haptics {
  Haptics._();

  /// Mirrors the Vibration setting; changes apply at once.
  static bool enabled = true;

  /// Button and region taps.
  static void tap() => _fire(HapticFeedback.selectionClick);

  /// A Neat, a swirl landing, a Pantry buy (earned tips only).
  static void neat() => _fire(HapticFeedback.lightImpact);

  /// A Blob or Smudge.
  static void slip() => _fire(HapticFeedback.mediumImpact);

  /// Sugar Rush, a slump, Wipe It.
  static void heavy() => _fire(HapticFeedback.heavyImpact);

  static void _fire(Future<void> Function() f) {
    if (!enabled) return;
    try {
      f().catchError((Object _) {});
    } catch (_) {}
  }
}
