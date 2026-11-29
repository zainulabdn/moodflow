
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
