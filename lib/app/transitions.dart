import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/motion.dart';

/// Default page transition: fade in while sliding up a little.
CustomTransitionPage<T> fadeUpPage<T>({
  required LocalKey key,
  required Widget child,
  Duration duration = Motion.page,
}) {
  return CustomTransitionPage<T>(
    key: key,
    child: child,
    transitionDuration: duration,
    reverseTransitionDuration: Motion.standard,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final fade = animation.drive(CurveTween(curve: Motion.curve));
      if (context.reduceMotion) {
        return FadeTransition(opacity: fade, child: child);
      }
      return FadeTransition(
        opacity: fade,
        child: SlideTransition(
          position: animation.drive(
            Tween(
              begin: const Offset(0, 0.06),
              end: Offset.zero,
            ).chain(CurveTween(curve: Motion.curve)),
          ),
          child: child,
        ),
      );
    },
  );
}

/// A plain fade lasting [Motion.hero], for pages whose real transition is a
/// Hero flight. The Hero takes its duration from the page.
CustomTransitionPage<T> heroPage<T>({
  required LocalKey key,
  required Widget child,
}) {
  return CustomTransitionPage<T>(
    key: key,
    child: child,
    transitionDuration: Motion.hero,
    reverseTransitionDuration: Motion.page,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      return FadeTransition(
        opacity: animation.drive(CurveTween(curve: Motion.curve)),
        child: child,
      );
    },
  );
}

/// The page opens as a growing circle centred on [center], e.g. the "+"
/// button that was tapped.
CustomTransitionPage<T> circularRevealPage<T>({
  required LocalKey key,
  required Widget child,
  required Offset center,
}) {
  return CustomTransitionPage<T>(
    key: key,
    child: child,
    transitionDuration: Motion.page,
    reverseTransitionDuration: Motion.page,
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      if (context.reduceMotion) {
        return FadeTransition(opacity: animation, child: child);
      }
      return AnimatedBuilder(
        animation: animation,
        builder: (context, child) {
          return ClipPath(
            clipper: _CircleClipper(
              center: center,
              progress: Curves.easeInOutCubic.transform(animation.value),
            ),
            child: child,
          );
        },
        child: child,
      );
    },
  );
}

class _CircleClipper extends CustomClipper<Path> {
  const _CircleClipper({required this.center, required this.progress});

  final Offset center;
  final double progress;

  /// Starts at the size of the "+" button.
  static const _startRadius = 30.0;

  @override
  Path getClip(Size size) {
    // Far enough to cover the corner furthest from the centre.
    final dx = math.max(center.dx, size.width - center.dx);
    final dy = math.max(center.dy, size.height - center.dy);
    final full = math.sqrt(dx * dx + dy * dy);
    final radius = lerpDouble(_startRadius, full, progress)!;
    return Path()..addOval(Rect.fromCircle(center: center, radius: radius));
  }

  @override
  bool shouldReclip(_CircleClipper oldClipper) =>
      oldClipper.progress != progress || oldClipper.center != center;
}
