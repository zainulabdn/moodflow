import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../data/models/mood_type.dart';
import '../motion.dart';

/// Where [MoodDoodles] puts its shapes.
enum DoodleLayout {
  /// Around the middle, leaving the centre (and the space under it) free
  /// for a character and its label.
  ring,

  /// All over the box. For backgrounds.
  scatter,
}

/// Small flat shapes that float around a character and say the same thing
/// the face does: sparkles for great, raindrops for sad, jittery squiggles
/// for anxious, and so on. Changing [mood] swaps one set for the next.
///
/// Flat fills and ink-like strokes only; no gradients. With reduce-motion
/// on, the shapes are drawn but hold still.
class MoodDoodles extends StatefulWidget {
  const MoodDoodles({
    super.key,
    required this.mood,
    required this.colors,
    this.layout = DoodleLayout.ring,
    this.count = 11,
    this.scale = 1,
    this.shift,
  });

  final MoodType mood;

  /// Shapes take these in turn. Use translucent colours for a quiet layer.
  final List<Color> colors;
  final DoodleLayout layout;
  final int count;

  /// Makes every shape bigger or smaller. Shapes are sized from the box, so
  /// a short box (a card) wants a value above 1.
  final double scale;

  /// Horizontal movement in pixels (for example a drag) that the shapes
  /// slide against, nearer ones more than farther ones, for parallax.
  final ValueListenable<double>? shift;

  @override
  State<MoodDoodles> createState() => _MoodDoodlesState();
}

class _MoodDoodlesState extends State<MoodDoodles>
    with TickerProviderStateMixin {
  late final AnimationController _clock;
  late final AnimationController _swap;
  late MoodType _from;

  @override
  void initState() {
    super.initState();
    _from = widget.mood;
    _clock = AnimationController(
      vsync: this,
      upperBound: 3600,
      duration: const Duration(hours: 1),
      animationBehavior: AnimationBehavior.preserve,
    );
    _swap = AnimationController.unbounded(vsync: this, value: 1);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.reduceMotion) {
      _clock.stop();
    } else if (!_clock.isAnimating) {
      _clock.repeat();
    }
  }

  @override
  void didUpdateWidget(MoodDoodles oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.mood != widget.mood) {
      _from = oldWidget.mood;
      if (context.reduceMotion) {
        _swap.value = 1;
      } else {
        _swap.value = 0;
        _swap.springTo(1);
      }
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    _swap.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _DoodlePainter(
            from: _from,
            to: widget.mood,
            swap: _swap,
            clock: _clock,
            shift: widget.shift,
            colors: widget.colors,
            layout: widget.layout,
            count: widget.count,
            sizeScale: widget.scale,
          ),
        ),
      ),
    );
  }
}

enum _Kind {
  dot,
  ring,
  plus,
  sparkle,
  heart,
  drop,
  bubble,
  squiggle,
  zigzag,
  burst,
  wave,
}

/// Which shapes each mood uses, in the order they are dealt out.
const _kinds = {
  MoodType.great: [
    _Kind.sparkle,
    _Kind.ring,
    _Kind.sparkle,
    _Kind.plus,
    _Kind.sparkle,
    _Kind.dot,
  ],
  MoodType.good: [
    _Kind.heart,
    _Kind.dot,
    _Kind.plus,
    _Kind.heart,
    _Kind.ring,
    _Kind.dot,
  ],
  MoodType.calm: [
    _Kind.bubble,
    _Kind.wave,
    _Kind.dot,
    _Kind.bubble,
    _Kind.ring,
    _Kind.wave,
  ],
  MoodType.okay: [
    _Kind.dot,
    _Kind.ring,
    _Kind.plus,
    _Kind.dot,
    _Kind.squiggle,
    _Kind.ring,
  ],
  MoodType.sad: [
    _Kind.drop,
    _Kind.drop,
    _Kind.wave,
    _Kind.drop,
    _Kind.dot,
    _Kind.drop,
  ],
  MoodType.anxious: [
    _Kind.squiggle,
    _Kind.zigzag,
    _Kind.dot,
    _Kind.squiggle,
    _Kind.plus,
    _Kind.zigzag,
  ],
  MoodType.angry: [
    _Kind.burst,
    _Kind.zigzag,
    _Kind.burst,
    _Kind.dot,
    _Kind.zigzag,
    _Kind.burst,
  ],
};

class _Doodle {
  const _Doodle({
    required this.kind,
    required this.x,
    required this.y,
    required this.size,
    required this.phase,
    required this.speed,
    required this.spin,
    required this.depth,
    required this.color,
  });

  final _Kind kind;

  /// Position: for the ring, -1..1 from the centre; for scatter, 0..1.
  final double x;
  final double y;

  /// In hundredths of the box's shorter side.
  final double size;

  /// 0..1, so no two shapes move in step.
  final double phase;
  final double speed;

  /// +1 or -1: which way it turns.
  final double spin;

  /// 0.3 (far) to 1 (near). Near shapes react more to [MoodDoodles.shift].
  final double depth;
  final int color;
}

final _cache = <(MoodType, DoodleLayout, int), List<_Doodle>>{};

/// The same mood always gets the same arrangement.
List<_Doodle> _doodlesFor(MoodType mood, DoodleLayout layout, int count) {
  return _cache.putIfAbsent((mood, layout, count), () {
    final random = math.Random(mood.index * 131 + layout.index * 17 + 7);
    final kinds = _kinds[mood]!;
    final doodles = <_Doodle>[];
    for (var i = 0; i < count; i++) {
      double x;
      double y;
      if (layout == DoodleLayout.ring) {
        // Spread around the centre, skipping the stretch straight below it
        // (130 to 410 degrees, measured clockwise from the right).
        final step = 280 / count;
        final degrees =
            130 + step * (i + 0.5) + (random.nextDouble() - 0.5) * step * 0.7;
        final radius = 0.7 + random.nextDouble() * 0.28;
        final angle = degrees * math.pi / 180;
        x = math.cos(angle) * radius;
        y = math.sin(angle) * radius;
      } else {
        // A loose grid, so shapes cover the box without bunching up.
        final columns = math.max(2, (count / 2).ceil());
        final column = i % columns;
        final row = i ~/ columns;
        final rows = (count / columns).ceil();
        x = (column + 0.2 + random.nextDouble() * 0.6) / columns;
        y = (row + 0.15 + random.nextDouble() * 0.7) / rows;
      }
      doodles.add(
        _Doodle(
          kind: kinds[i % kinds.length],
          x: x,
          y: y,
          size: 4.6 + random.nextDouble() * 4.2,
          phase: random.nextDouble(),
          speed: 0.7 + random.nextDouble() * 0.7,
          spin: random.nextBool() ? 1 : -1,
          depth: 0.3 + random.nextDouble() * 0.7,
          color: i,
        ),
      );
    }
    return doodles;
  });
}

class _DoodlePainter extends CustomPainter {
  _DoodlePainter({
    required this.from,
    required this.to,
    required this.swap,
    required this.clock,
    required this.shift,
    required this.colors,
    required this.layout,
    required this.count,
    required this.sizeScale,
  }) : super(repaint: Listenable.merge([swap, clock, shift]));

  final MoodType from;
  final MoodType to;

  /// 0 = the [from] set, 1 = the [to] set. Springs, so it overshoots a bit.
  final Animation<double> swap;

  /// Seconds.
  final Animation<double> clock;
  final ValueListenable<double>? shift;
  final List<Color> colors;
  final DoodleLayout layout;
  final int count;
  final double sizeScale;

  static const _turn = 2 * math.pi;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty || colors.isEmpty) return;
    final progress = swap.value;
    final shown = progress.clamp(0.0, 1.0);
    if (from != to && shown < 1) {
      // The old set shrinks away while the new one pops in.
      _paintSet(
        canvas,
        size,
        from,
        opacity: 1 - shown,
        scale: 1 - 0.55 * shown,
      );
    }
    _paintSet(
      canvas,
      size,
      to,
      opacity: from == to ? 1 : shown,
      scale: from == to ? 1 : 0.3 + 0.7 * progress,
    );
  }

  void _paintSet(
    Canvas canvas,
    Size size,
    MoodType mood, {
    required double opacity,
    required double scale,
  }) {
    if (opacity <= 0.01) return;
    final t = clock.value;
    final u = size.shortestSide / 100 * sizeScale;
    final slide = shift?.value ?? 0;
    final strokeWidth = math.max(0.85 * u, 1.6);

    for (final doodle in _doodlesFor(mood, layout, count)) {
      final home = layout == DoodleLayout.ring
          ? Offset(
              size.width / 2 + doodle.x * size.width / 2,
              size.height / 2 + doodle.y * size.height / 2,
            )
          : Offset(doodle.x * size.width, doodle.y * size.height);
      final move = _motion(doodle, t, u);
      final alpha = opacity * move.alpha;
      if (alpha <= 0.01) continue;

      final base = colors[doodle.color % colors.length];
      final color = base.withValues(alpha: base.a * alpha);
      final fill = Paint()..color = color;
      final line = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;

      canvas.save();
      canvas.translate(
        home.dx + move.offset.dx - slide * 0.45 * doodle.depth,
        home.dy + move.offset.dy,
      );
      canvas.scale(scale * move.scale);
      _shape(canvas, doodle, doodle.size * u, t, fill, line);
      canvas.restore();
    }
  }

  /// How a shape travels: most float, drops fall, bubbles rise, nervous
  /// ones shiver.
  ({Offset offset, double alpha, double scale}) _motion(
    _Doodle d,
    double t,
    double u,
  ) {
    final phase = d.phase * _turn;
    switch (d.kind) {
      case _Kind.drop:
        // Falls on a slant, fading in at the top and out at the bottom.
        final fall = (t * 0.38 * d.speed + d.phase) % 1.0;
        return (
          offset: Offset(-(fall - 0.5) * 5 * u, (fall - 0.5) * 26 * u),
          alpha: math.sin(fall * math.pi),
          scale: 1,
        );
      case _Kind.bubble:
        final rise = (t * 0.16 * d.speed + d.phase) % 1.0;
        return (
          offset: Offset(
            math.sin(t * 1.2 + phase) * 2.5 * u,
            -(rise - 0.5) * 22 * u,
          ),
          alpha: math.sin(rise * math.pi),
          scale: 0.7 + 0.5 * rise,
        );
      case _Kind.squiggle || _Kind.zigzag || _Kind.burst:
        return (
          offset: Offset(
            math.sin(t * 29 + phase) * 0.7 * u +
                math.sin(t * 0.8 * d.speed + phase) * 3 * u,
            math.cos(t * 23 + phase) * 0.7 * u +
                math.cos(t * 0.7 * d.speed + phase) * 3 * u,
          ),
          alpha: 1,
          scale: 1,
        );
      default:
        return (
          offset: Offset(
            math.sin(t * 0.8 * d.speed + phase) * 3.2 * u,
            math.cos(t * 0.65 * d.speed + phase * 1.7) * 4 * u,
          ),
          alpha: 1,
          scale: 1,
        );
    }
  }

  /// Draws one shape of size [s] around the origin.
  void _shape(
    Canvas canvas,
    _Doodle d,
    double s,
    double t,
    Paint fill,
    Paint line,
  ) {
    final phase = d.phase * _turn;
    switch (d.kind) {
      case _Kind.dot:
        canvas.drawCircle(
          Offset.zero,
          s * 0.28 * (1 + 0.18 * math.sin(t * 2 + phase)),
          fill,
        );

      case _Kind.ring:
        canvas.drawCircle(
          Offset.zero,
          s * 0.42 * (0.85 + 0.15 * math.sin(t * 1.6 + phase)),
          line,
        );

      case _Kind.plus:
        canvas.rotate(t * 0.7 * d.spin + phase);
        canvas.drawLine(Offset(-s / 2, 0), Offset(s / 2, 0), line);
        canvas.drawLine(Offset(0, -s / 2), Offset(0, s / 2), line);

      case _Kind.sparkle:
        // A four-pointed star with curved sides that turns and twinkles.
        canvas.rotate(t * 0.5 * d.spin + phase);
        final k = s * (0.5 + 0.32 * (0.5 + 0.5 * math.sin(t * 2.6 + phase)));
        canvas.drawPath(
          Path()
            ..moveTo(0, -k)
            ..quadraticBezierTo(0, 0, k, 0)
            ..quadraticBezierTo(0, 0, 0, k)
            ..quadraticBezierTo(0, 0, -k, 0)
            ..quadraticBezierTo(0, 0, 0, -k)
            ..close(),
          fill,
        );

      case _Kind.heart:
        // Tilts a little and beats.
        canvas.rotate(math.sin(t * 0.9 + phase) * 0.25);
        final beat = math.max(0.0, math.sin(t * 3.2 + phase));
        final k = s * 0.5 * (1 + 0.16 * beat * beat);
        canvas.drawPath(
          Path()
            ..moveTo(0, k * 0.9)
            ..cubicTo(-k * 1.5, -k * 0.2, -k * 0.7, -k * 1.2, 0, -k * 0.45)
            ..cubicTo(k * 0.7, -k * 1.2, k * 1.5, -k * 0.2, 0, k * 0.9)
            ..close(),
          fill,
        );

      case _Kind.drop:
        canvas.rotate(0.18);
        final r = s * 0.3;
        canvas.drawPath(
          Path()
            ..moveTo(0, -s * 0.55)
            ..quadraticBezierTo(r * 1.25, 0, r, s * 0.25)
            ..arcToPoint(Offset(-r, s * 0.25), radius: Radius.circular(r))
            ..quadraticBezierTo(-r * 1.25, 0, 0, -s * 0.55)
            ..close(),
          fill,
        );

      case _Kind.bubble:
        final r = s * 0.42;
        canvas.drawCircle(Offset.zero, r, line);
        // A short arc inside, like a highlight drawn with a pen.
        canvas.drawArc(
          Rect.fromCircle(center: Offset.zero, radius: r * 0.55),
          -2.5,
          0.9,
          false,
          line,
        );

      case _Kind.squiggle:
        canvas.rotate(d.spin * 0.4);
        final path = Path();
        const steps = 18;
        for (var i = 0; i <= steps; i++) {
          final f = i / steps;
          final x = (f - 0.5) * s * 2;
          final y = math.sin(f * _turn * 2 + t * 6 + phase) * s * 0.2;
          i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
        }
        canvas.drawPath(path, line);

      case _Kind.zigzag:
        // A little lightning bolt that twitches.
        canvas.rotate(d.spin * 0.5 + math.sin(t * 17 + phase) * 0.07);
        canvas.drawPath(
          Path()
            ..moveTo(s * 0.18, -s * 0.6)
            ..lineTo(-s * 0.26, s * 0.02)
            ..lineTo(s * 0.14, s * 0.02)
            ..lineTo(-s * 0.16, s * 0.6),
          line,
        );

      case _Kind.burst:
        // Short rays around a point that swell and shrink.
        canvas.rotate(math.sin(t * 2 + phase) * 0.4);
        final k = s * (0.75 + 0.3 * math.sin(t * 3.2 + phase).abs());
        for (var ray = 0; ray < 6; ray++) {
          canvas.drawLine(Offset(0, -k * 0.2), Offset(0, -k * 0.55), line);
          canvas.rotate(_turn / 6);
        }

      case _Kind.wave:
        final path = Path();
        const steps = 20;
        for (var i = 0; i <= steps; i++) {
          final f = i / steps;
          final x = (f - 0.5) * s * 2.8;
          final y =
              math.sin(f * _turn * 1.6 + t * 1.4 * d.spin + phase) * s * 0.17;
          i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
        }
        canvas.drawPath(path, line);
    }
  }

  @override
  bool shouldRepaint(_DoodlePainter oldDelegate) =>
      oldDelegate.from != from ||
      oldDelegate.to != to ||
      oldDelegate.layout != layout ||
      oldDelegate.count != count ||
      oldDelegate.sizeScale != sizeScale ||
      !listEquals(oldDelegate.colors, colors);
}

/// A ring that grows out from the centre and thins away, once, as
/// [animation] runs from 0 to 1. Marks a change, e.g. a new mood.
class PulseRing extends StatelessWidget {
  const PulseRing({
    super.key,
    required this.animation,
    required this.color,
    this.from = 0.5,
    this.to = 1,
  });

  final Animation<double> animation;
  final Color color;

  /// Start and end radius, as fractions of half the box's shorter side.
  final double from;
  final double to;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        size: Size.infinite,
        painter: _RingPainter(animation, color, from, to),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.animation, this.color, this.from, this.to)
    : super(repaint: animation);

  final Animation<double> animation;
  final Color color;
  final double from;
  final double to;

  @override
  void paint(Canvas canvas, Size size) {
    final t = animation.value;
    if (t <= 0 || t >= 1) return;
    final eased = Curves.easeOutCubic.transform(t);
    final half = size.shortestSide / 2;
    canvas.drawCircle(
      size.center(Offset.zero),
      half * lerpDouble(from, to, eased)!,
      Paint()
        ..color = color.withValues(alpha: color.a * (1 - t))
        ..style = PaintingStyle.stroke
        ..strokeWidth = lerpDouble(half * 0.09, 1, eased)!,
    );
  }

  @override
  bool shouldRepaint(_RingPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.from != from ||
      oldDelegate.to != to;
}

/// Short lines that shoot outwards from the centre, once, as [animation]
/// runs from 0 to 1. A comic-book "pop".
class BurstLines extends StatelessWidget {
  const BurstLines({
    super.key,
    required this.animation,
    required this.colors,
    this.count = 14,
    this.from = 0.55,
    this.to = 1,
  });

  final Animation<double> animation;

  /// Lines take these in turn.
  final List<Color> colors;
  final int count;
  final double from;
  final double to;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: CustomPaint(
        size: Size.infinite,
        painter: _BurstPainter(animation, colors, count, from, to),
      ),
    );
  }
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(this.animation, this.colors, this.count, this.from, this.to)
    : super(repaint: animation);

  final Animation<double> animation;
  final List<Color> colors;
  final int count;
  final double from;
  final double to;

  @override
  void paint(Canvas canvas, Size size) {
    final t = animation.value;
    if (t <= 0 || t >= 1 || colors.isEmpty) return;
    final eased = Curves.easeOutCubic.transform(t);
    final half = size.shortestSide / 2;
    final inner = half * lerpDouble(from, to, eased)!;
    // Lines start long and shrink to nothing as they fly out.
    final length = half * 0.2 * (1 - eased);
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    for (var i = 0; i < count; i++) {
      final color = colors[i % colors.length];
      // Every other line is shorter, for a hand-drawn rhythm.
      final scale = i.isEven ? 1.0 : 0.6;
      canvas.drawLine(
        Offset(0, -inner),
        Offset(0, -inner - length * scale),
        Paint()
          ..color = color.withValues(alpha: color.a * (1 - t * t))
          ..strokeWidth = math.max(half * 0.028, 2)
          ..strokeCap = StrokeCap.round,
      );
      canvas.rotate(2 * math.pi / count);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_BurstPainter oldDelegate) =>
      !listEquals(oldDelegate.colors, colors) || oldDelegate.count != count;
}
