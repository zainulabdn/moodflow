import 'package:flutter/services.dart';

/// Haptic feedback, switchable from Profile.
abstract final class Haptics {
  static bool enabled = true;

  /// Mood change, tab change, chip toggle.
  static void selection() {
    if (enabled) HapticFeedback.selectionClick();
  }

  /// Small confirmations.
  static void light() {
    if (enabled) HapticFeedback.lightImpact();
  }

  /// Saving a check-in.
  static void medium() {
    if (enabled) HapticFeedback.mediumImpact();
  }
}
