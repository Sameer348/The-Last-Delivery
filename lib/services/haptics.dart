import 'package:flutter/services.dart';

/// All haptic feedback goes through here so the Settings switch can turn
/// it off everywhere at once.
abstract final class Haptics {
  /// Mirrors `GameSettings.haptics` (kept in sync by `bindSettings`).
  static bool enabled = true;

  static void selection() {
    if (enabled) HapticFeedback.selectionClick();
  }

  static void light() {
    if (enabled) HapticFeedback.lightImpact();
  }

  static void medium() {
    if (enabled) HapticFeedback.mediumImpact();
  }

  static void heavy() {
    if (enabled) HapticFeedback.heavyImpact();
  }

  static void vibrate() {
    if (enabled) HapticFeedback.vibrate();
  }
}
