import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

/// Motion constants from SPEC.md section 5.
abstract final class Motion {
  /// The default spring. Slightly underdamped, so it overshoots a little.
  static const spring = SpringDescription(mass: 1, stiffness: 300, damping: 22);

  static const micro = Duration(milliseconds: 150);
  static const standard = Duration(milliseconds: 300);
  static const page = Duration(milliseconds: 450);
  static const hero = Duration(milliseconds: 600);

  /// Delay between items of a staggered entrance.
  static const stagger = Duration(milliseconds: 60);

  /// Fallback for places where a spring cannot be used.
  static const curve = Curves.easeOutCubic;

  /// [spring] as a curve, for implicit animations and tweens.
  static const springCurve = SpringCurve();
}

/// A unit curve that follows the default spring from 0 to 1.
///
/// It overshoots past 1 before settling, like the real simulation. Use it
/// with a duration of about [Motion.page].
class SpringCurve extends Curve {
  const SpringCurve({this.spring = Motion.spring, this.settleSeconds = 0.62});

  final SpringDescription spring;

  /// How much simulated time the 0..1 range covers. The default spring is
  /// within 0.1% of rest after 0.62s.
  final double settleSeconds;

  @override
  double transformInternal(double t) {
    final time = t * settleSeconds;
    final omega0 = math.sqrt(spring.stiffness / spring.mass);
    final zeta =
        spring.damping / (2 * math.sqrt(spring.stiffness * spring.mass));
    if (zeta >= 1) {
      // Critically damped or overdamped: no oscillation.
      return 1 - math.exp(-omega0 * time) * (1 + omega0 * time);
    }
    final omegaD = omega0 * math.sqrt(1 - zeta * zeta);
    final decay = math.exp(-zeta * omega0 * time);
    return 1 -
        decay *
            (math.cos(omegaD * time) +
                (zeta * omega0 / omegaD) * math.sin(omegaD * time));
  }
}

extension SpringController on AnimationController {
  /// Drives this (unbounded) controller to [target] with real spring physics,
  /// carrying over [velocity] from a drag.
  TickerFuture springTo(
    double target, {
    double velocity = 0,
    SpringDescription spring = Motion.spring,
  }) {
    return animateWith(SpringSimulation(spring, value, target, velocity));
  }
}

extension MotionContext on BuildContext {
  /// True when the user asked the system to reduce motion.
  bool get reduceMotion => MediaQuery.disableAnimationsOf(this);
}

/// iOS-style rubber banding: the further you drag past the edge, the less the
/// content follows. Returns the distance to actually show.
double rubberBand(double overscroll, double dimension, {double c = 0.55}) {
  if (overscroll <= 0 || dimension <= 0) return 0;
  return (1 - (1 / ((overscroll * c / dimension) + 1))) * dimension;
}
