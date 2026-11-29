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

/// How far [value] is through the stretch [from]..[to], as 0..1. Lets one
/// animation drive several things that start and stop at different times.
double progressBetween(double value, double from, double to) =>
    ((value - from) / (to - from)).clamp(0.0, 1.0);

/// Fades and slides its child in over the [from]..[to] stretch of
/// [animation]. Unlike [Entrance.entrance] it follows a controller, so the
/// entrance can wait for a cue and be played again.
class EnterOn extends StatelessWidget {
  const EnterOn({
    super.key,
    required this.animation,
    required this.child,
    this.from = 0,
    this.to = 1,
    this.offset = const Offset(0, 18),
    this.scale = 1,
    this.spring = false,
  });

  final Animation<double> animation;
  final Widget child;
  final double from;
  final double to;

  /// Where the child starts, relative to where it ends up.
  final Offset offset;

  /// The size the child starts at. 1 means it does not grow.
  final double scale;

  /// Whether to overshoot and settle like the default spring.
  final bool spring;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: animation,
      builder: (context, child) {
        final t = progressBetween(animation.value, from, to);
        if (t >= 1) return child!;
        final moved = (spring ? Motion.springCurve : Motion.curve).transform(t);
        return Opacity(
          opacity: progressBetween(t, 0, 0.45),
          child: Transform.translate(
            offset: offset * (1 - moved),
            child: scale == 1
                ? child
                : Transform.scale(
                    scale: scale + (1 - scale) * moved,
                    child: child,
                  ),
          ),
        );
      },
      child: child,
    );
  }
}

/// A headline whose words spring up one after another over the
/// [from]..[to] stretch of [animation]. Line breaks in [text] are kept.
class RiseText extends StatelessWidget {
  const RiseText(
    this.text, {
    super.key,
    required this.animation,
    required this.style,
    this.from = 0,
    this.to = 1,
  });

  final String text;
  final Animation<double> animation;
  final TextStyle style;
  final double from;
  final double to;

  @override
  Widget build(BuildContext context) {
    final lines = [for (final line in text.split('\n')) line.split(' ')];
    final wordCount = lines.fold(0, (count, line) => count + line.length);
    final fontSize = style.fontSize ?? 14;
    // Every word takes half the stretch; the starts are spread over the
    // other half.
    final length = (to - from) / 2;
    final step = wordCount > 1 ? length / (wordCount - 1) : 0.0;

    return Semantics(
      label: text.replaceAll('\n', ' '),
      child: ExcludeSemantics(
        child: AnimatedBuilder(
          animation: animation,
          builder: (context, _) {
            var index = 0;
            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final line in lines)
                  Wrap(
                    spacing: fontSize * 0.26,
                    children: [
                      for (final word in line)
                        _word(word, from + step * index++, length, fontSize),
                    ],
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _word(String word, double start, double length, double fontSize) {
    final t = progressBetween(animation.value, start, start + length);
    final label = Text(word, style: style);
    if (t >= 1) return label;
    return Opacity(
      opacity: progressBetween(t, 0, 0.4),
      child: Transform.translate(
        offset: Offset(
          0,
          fontSize * 0.8 * (1 - Motion.springCurve.transform(t)),
        ),
        child: label,
      ),
    );
  }
}
