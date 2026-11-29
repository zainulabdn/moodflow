import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';

import '../motion.dart';

/// Entrance animations. Everything that comes on screen should use one of
/// these so nothing just "appears". With reduce-motion on they do nothing.
extension Entrance on Widget {
  /// Fade in while moving from [from] to rest. [index] staggers a list by
  /// 60ms per item.
  Widget entrance(
    BuildContext context, {
    int index = 0,
    Offset from = const Offset(0, 18),
    Duration delay = Duration.zero,
  }) {
    if (context.reduceMotion) return this;
    final start = delay + Motion.stagger * index;
    return animate()
        .fadeIn(delay: start, duration: Motion.standard, curve: Motion.curve)
        .move(
          delay: start,
          duration: Motion.page,
          curve: Motion.curve,
          begin: from,
          end: Offset.zero,
        );
  }

  /// Fade in while growing from [from] to full size on the default spring.
  Widget entranceScale(
    BuildContext context, {
    double from = 0.92,
    int index = 0,
    Duration delay = Duration.zero,
    Alignment alignment = Alignment.center,
  }) {
    if (context.reduceMotion) return this;
    final start = delay + Motion.stagger * index;
    return animate()
        .fadeIn(delay: start, duration: Motion.standard, curve: Motion.curve)
        .scaleXY(
          delay: start,
          duration: Motion.page,
          curve: Motion.springCurve,
          begin: from,
          end: 1,
          alignment: alignment,
        );
  }
}
