import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/tokens.dart';
import 'face_params.dart';

/// One frame of the character: the expression plus the live bits layered on
/// top of it by the idle loop.
@immutable
class FaceFrame {
  const FaceFrame({
    required this.params,
    this.bodyColor,
    this.look = Offset.zero,
    this.blink = 0,
    this.time = 0,
  });

  final FaceParams params;

  /// Body fill. Null draws the features only.
  final Color? bodyColor;

  /// Where the eyes look, each axis -1..1.
  final Offset look;

  /// 0 = eyes as [params] says, 1 = fully shut.
  final double blink;

  /// Seconds on the idle clock. Drives the mood's own movement (bouncing,
  /// shaking, dripping). At 0 the face is perfectly still.
  final double time;

  @override
  bool operator ==(Object other) =>
      other is FaceFrame &&
      identical(other.params, params) &&
      other.bodyColor == bodyColor &&
      other.look == look &&
      other.blink == blink &&
      other.time == time;

  @override
  int get hashCode => Object.hash(params, bodyColor, look, blink, time);
}

/// Draws the MoodFlow character entirely in code: a soft blob with a hair
/// tuft, eyes, brows, mouth, cheeks and a few accessories. No image assets.
///
/// Everything is laid out on a 100-unit square and scaled to the canvas, so
/// the same painter serves a 24px calendar dot and a 280px hero face.
class MoodFacePainter extends CustomPainter {
  /// A painter that asks [frame] for the current expression on every paint.
  /// Pass the animations that drive it as [repaint]; the widget tree then
  /// does not rebuild while the face moves.
  MoodFacePainter({
    required this.frame,
    this.ink = AppColors.ink,
    this.simple = false,
    this.onDark = false,
    super.repaint,
  }) : _fixed = null;

  /// A painter for a face that does not move.
  MoodFacePainter.fixed(
    FaceFrame fixed, {
    this.ink = AppColors.ink,
    this.simple = false,
    this.onDark = false,
  }) : frame = (() => fixed),
       _fixed = fixed;

  /// Returns the expression to draw right now.
  final FaceFrame Function() frame;
  final FaceFrame? _fixed;

  /// Colour of brows, pupils, mouth and tuft.
  final Color ink;

  /// Fewer, bolder details for very small faces.
  final bool simple;

  /// Whether the face sits on a dark background. The hair tuft is the only
  /// part outside the body; ink would vanish there, so it takes the body's
  /// colour instead.
  final bool onDark;

  static const _white = Color(0xFFFFFFFF);
  static const _blush = Color(0xFFFF8FA3);
  static const _tongue = Color(0xFFFF7A8A);
  static const _water = Color(0xFFD4EEFF);
  static const _vein = Color(0xFF9E1B1B);

  @override
  void paint(Canvas canvas, Size size) {
    final frame = this.frame();
    final p = frame.params;
    final u = size.shortestSide / 100;

    // Idle movement. Every term is zero at time 0, so a face that is not
    // animated looks exactly like its parameters say.
    final t = frame.time;
    const turn = 2 * math.pi;
    // 0 on the ground, 1 at the top of the bounce.
    final hop = math.sin(t * turn * 1.35).abs();
    final bobY = -hop * p.bob * 3.4 * u;
    final rock = math.sin(t * turn * 0.3) * p.sway * 0.06;
    final shakeX = math.sin(t * 53) * math.cos(t * 31) * p.jitter * 1.15 * u;
    final shakeY = math.sin(t * 47) * math.cos(t * 29) * p.jitter * 0.6 * u;
    final tuft =
        p.tuft +
        math.sin(t * 5.3) * 0.1 +
        math.sin(t * turn * 2.7) * 0.18 * p.bob +
        math.sin(t * 41) * 0.16 * p.jitter;

    canvas.save();
    canvas.translate(size.width / 2 + shakeX, size.height / 2 + bobY + shakeY);

    // The body sits a little below centre to leave room for the tuft. It
    // flattens a touch each time a bounce lands.
    final cy = 5 * u;
    final landing = t > 0 ? (1 - hop) * p.bob * 0.035 : 0.0;
    final squash = (p.squash + landing).clamp(0.8, 1.25);
    final a = 42 * u * squash;
    final b = 42 * u / squash;

    // Tilt and rock around the feet, like something standing on the ground.
    final feet = cy + 42 * u;
    canvas.translate(0, feet);
    canvas.rotate(p.tilt + rock);
    canvas.translate(0, -feet);

    final fill = Paint()..color = ink;
    final stroke = Paint()
      ..color = ink
      ..style = PaintingStyle.stroke
      ..strokeWidth = (simple ? 5.0 : 3.1) * u
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    final bodyColor = frame.bodyColor;
    if (bodyColor != null) {
      if (!simple) {
        final tuftStroke = onDark
            ? (Paint()
                ..color = bodyColor
                ..style = PaintingStyle.stroke
                ..strokeWidth = stroke.strokeWidth
                ..strokeCap = StrokeCap.round
                ..strokeJoin = StrokeJoin.round)
            : stroke;
        _paintTuft(canvas, u, Offset(0, cy - b), tuft, tuftStroke);
      }
      canvas.drawPath(
        _superellipse(Offset(0, cy), a, b, p.corner),
        Paint()..color = bodyColor,
      );
    }

    final eyeX = 16.5 * u;
    final eyeY = cy - 9 * u;
    final eyeRx = 8.6 * u;
    final eyeRy = 10.6 * u;

    // Cheeks: a deeper shade of the body's own colour, so they look right
    // on every mood (pink turns muddy on green and blue).
    final blush = p.blush.clamp(0.0, 1.0);
    if (blush > 0.02 && !simple) {
      final cheek = Paint()
        ..color = _cheekColor(bodyColor).withValues(alpha: 0.9 * blush);
      for (final side in const [-1.0, 1.0]) {
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(side * (eyeX + 10 * u), eyeY + 15 * u),
            width: 11.5 * u,
            height: 7 * u,
          ),
          cheek,
        );
      }
    }

    final glasses = p.sunglasses.clamp(0.0, 1.0);

    // Eyes. They narrow behind sunglasses so no white shows around the
    // lenses.
    final open = (p.eyeOpen * (1 - frame.blink) * (1 - 0.4 * glasses)).clamp(
      0.0,
      1.15,
    );
    for (final side in const [-1.0, 1.0]) {
      _paintEye(
        canvas,
        u: u,
        center: Offset(side * eyeX, eyeY),
        rx: eyeRx,
        ry: eyeRy,
        open: open,
        arc: p.eyeArc,
        pupil: p.pupil,
        look: frame.look,
        fill: fill,
        stroke: stroke,
      );
    }

    // Brows. The left brow turns clockwise for a positive angle, which
    // lowers its inner end; the right brow mirrors it.
    final browY = eyeY - eyeRy - (2.5 + 6.5 * p.browHeight) * u;
    for (final side in const [-1.0, 1.0]) {
      canvas.save();
      canvas.translate(side * eyeX, browY);
      canvas.rotate(-side * p.browAngle);
      final half = 7.6 * u;
      canvas.drawPath(
        Path()
          ..moveTo(-half, 0)
          ..quadraticBezierTo(0, -2.2 * u, half, 0),
        stroke,
      );
      canvas.restore();
    }

    if (glasses > 0.01) {
      // Every few seconds a shine crosses the lenses.
      final cycle = (t / 3.4) % 1.0;
      final shine = t > 0 && p.glint > 0.01 && cycle < 0.2 ? cycle / 0.2 : null;
      _paintSunglasses(canvas, u, eyeX, eyeY, a, glasses, shine, p.glint);
    }

    _paintMouth(canvas, u, cy + 15.5 * u, p, fill, stroke);

    if (!simple) {
      final tear = p.tear.clamp(0.0, 1.0);
      if (tear > 0.02) {
        final drip = _drip(t, p.drip, rate: 0.42);
        canvas.drawPath(
          _drop(
            Offset(-eyeX - 4.5 * u, eyeY + eyeRy + (1.5 + 10 * drip.fall) * u),
            12 * u * tear * drip.size,
          ),
          Paint()..color = _water.withValues(alpha: tear * drip.alpha),
        );
      }
      final sweat = p.sweat.clamp(0.0, 1.0);
      if (sweat > 0.02) {
        final drip = _drip(t, p.drip, rate: 0.55, phase: 0.4);
        canvas.drawPath(
          _drop(
            Offset(a * 0.66, cy - b * 0.82 + 9 * u * drip.fall),
            13 * u * sweat * drip.size,
          ),
          Paint()..color = _water.withValues(alpha: sweat * drip.alpha),
        );
      }
      final steam = p.steam.clamp(0.0, 1.0);
      if (steam > 0.02) {
        final throb = 1 + 0.2 * math.sin(t * turn * 1.7) * p.pulse;
        _paintVein(canvas, u, Offset(a * 0.62, cy - b * 0.68), steam, throb);
      }
    }

    canvas.restore();
  }

  void _paintEye(
    Canvas canvas, {
    required double u,
    required Offset center,
    required double rx,
    required double ry,
    required double open,
    required double arc,
    required double pupil,
    required Offset look,
    required Paint fill,
    required Paint stroke,
  }) {
    if (simple) {
      // Tiny faces get plain ink eyes; whites and pupils would turn to mud.
      final height = math.max(5.4 * u * open, 0.0);
      if (height > 1.2 * u) {
        canvas.drawOval(
          Rect.fromCenter(center: center, width: 9.5 * u, height: height * 2),
          fill,
        );
      } else {
        canvas.drawPath(_lid(center, 5.5 * u, arc * 4 * u), stroke);
      }
      return;
    }

    final height = ry * open;
    if (height > 0.7 * u) {
      final rect = Rect.fromCenter(
        center: center,
        width: rx * 2,
        height: height * 2,
      );
      canvas.drawOval(rect, Paint()..color = _white);
      canvas.save();
      canvas.clipPath(Path()..addOval(rect));
      final pupilCenter = center + Offset(look.dx * 3.4 * u, look.dy * 3.0 * u);
      canvas.drawCircle(pupilCenter, 5 * u * pupil.clamp(0.3, 1.3), fill);
      canvas.drawCircle(
        pupilCenter + Offset(-1.7 * u, -1.9 * u),
        1.5 * u,
        Paint()..color = _white,
      );
      canvas.restore();
    }

    // As the eye closes, a lid line fades in over the thinning white.
    final lid = (1 - open / 0.24).clamp(0.0, 1.0);
    if (lid > 0) {
      canvas.drawPath(
        _lid(center, rx * 0.95, arc * 6.5 * u),
        Paint()
          ..color = stroke.color.withValues(alpha: lid)
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke.strokeWidth
          ..strokeCap = StrokeCap.round,
      );
    }
  }

  /// One cycle of a drop: it swells, runs down, then fades out. Returns
  /// neutral values when the face is not animated.
  ({double size, double fall, double alpha}) _drip(
    double t,
    double amount, {
    required double rate,
    double phase = 0,
  }) {
    if (t <= 0 || amount <= 0.01) return (size: 1, fall: 0, alpha: 1);
    final f = (t * rate + phase) % 1.0;
    final swell = (f / 0.25).clamp(0.0, 1.0);
    final run = ((f - 0.25) / 0.55).clamp(0.0, 1.0);
    final fade = ((f - 0.8) / 0.2).clamp(0.0, 1.0);
    return (
      size: 1 - amount * (1 - swell) * 0.7,
      fall: amount * run * run,
      alpha: 1 - amount * fade,
    );
  }

  Color _cheekColor(Color? body) {
    if (body == null) return _blush;
    final hsl = HSLColor.fromColor(body);
    return hsl
        .withLightness((hsl.lightness - 0.1).clamp(0.0, 1.0))
        .withSaturation((hsl.saturation + 0.03).clamp(0.0, 1.0))
        .toColor();
  }

  /// A closed-eye line. Positive [bulge] arches up, negative curves down.
  Path _lid(Offset center, double half, double bulge) {
    return Path()
      ..moveTo(center.dx - half, center.dy + bulge * 0.35)
      ..quadraticBezierTo(
        center.dx,
        center.dy - bulge,
        center.dx + half,
        center.dy + bulge * 0.35,
      );
  }

  void _paintSunglasses(
    Canvas canvas,
    double u,
    double eyeX,
    double eyeY,
    double bodyHalfWidth,
    double weight,
    double? shine,
    double shineStrength,
  ) {
    canvas.save();
    // Drop in from above as the weight rises.
    canvas.translate(0, -(1 - weight) * 26 * u);
    final dark = Paint()..color = ink.withValues(alpha: weight);
    final frame = Paint()
      ..color = ink.withValues(alpha: weight)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3 * u
      ..strokeCap = StrokeCap.round;
    final glint = Paint()
      ..color = _white.withValues(alpha: 0.85 * weight)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2 * u
      ..strokeCap = StrokeCap.round;

    final top = eyeY - 4 * u;
    for (final side in const [-1.0, 1.0]) {
      final lens = Rect.fromCenter(
        center: Offset(side * eyeX, eyeY + 0.5 * u),
        width: 23.5 * u,
        height: 20 * u,
      );
      final lensShape = RRect.fromRectAndCorners(
        lens,
        topLeft: Radius.circular(5 * u),
        topRight: Radius.circular(5 * u),
        bottomLeft: Radius.circular(9 * u),
        bottomRight: Radius.circular(9 * u),
      );
      canvas.drawRRect(lensShape, dark);
      if (shine != null && !simple) {
        // A slanted flat band that slides across both lenses together.
        final x = -eyeX - 18 * u + (2 * eyeX + 44 * u) * shine;
        canvas.save();
        canvas.clipRRect(lensShape);
        canvas.drawPath(
          Path()
            ..moveTo(x + 5 * u, lens.top)
            ..lineTo(x + 11 * u, lens.top)
            ..lineTo(x + 5 * u, lens.bottom)
            ..lineTo(x - 1 * u, lens.bottom)
            ..close(),
          Paint()
            ..color = _white.withValues(alpha: 0.42 * weight * shineStrength),
        );
        canvas.restore();
      }
      if (!simple) {
        // Arm running back to the edge of the head.
        canvas.drawLine(
          Offset(side * (eyeX + 11 * u), top),
          Offset(side * bodyHalfWidth * 0.97, top - 2.5 * u),
          frame,
        );
        canvas.drawLine(
          Offset(side * eyeX - 6 * u, eyeY - 1 * u),
          Offset(side * eyeX - 1.5 * u, eyeY - 5 * u),
          glint,
        );
      }
    }
    // Bridge.
    canvas.drawLine(
      Offset(-eyeX + 11 * u, top),
      Offset(eyeX - 11 * u, top),
      frame,
    );
    canvas.restore();
  }

  void _paintMouth(
    Canvas canvas,
    double u,
    double y,
    FaceParams p,
    Paint fill,
    Paint stroke,
  ) {
    final half = (5 + 13 * p.mouthWidth.clamp(0.0, 1.2)) * u;
    final curve = p.mouthCurve.clamp(-1.3, 1.3);
    final open = p.mouthOpen.clamp(0.0, 1.2);
    final wobble = simple ? 0.0 : p.mouthWobble.clamp(0.0, 1.0);

    // Upper lip: a parabola whose middle drops for a smile and rises for a
    // frown, while the corners move the other way.
    double upper(double x) {
      final n = x / half;
      final arc = 1 - n * n;
      return y +
          curve * 7 * u * arc * (1 - 0.5 * open) -
          curve * 2.6 * u +
          wobble * math.sin(n * math.pi * 2.5) * 1.9 * u * (1 - n * n * n * n);
    }

    double lower(double x) {
      final n = x / half;
      return upper(x) + open * 11.5 * u * (1 - n * n);
    }

    const steps = 22;
    final lip = Path();
    for (var i = 0; i <= steps; i++) {
      final x = -half + 2 * half * i / steps;
      i == 0 ? lip.moveTo(x, upper(x)) : lip.lineTo(x, upper(x));
    }

    if (open > 0.03) {
      final mouth = Path.from(lip);
      for (var i = steps; i >= 0; i--) {
        final x = -half + 2 * half * i / steps;
        mouth.lineTo(x, lower(x));
      }
      mouth.close();
      canvas.drawPath(mouth, fill);
      if (!simple && open > 0.2) {
        canvas.save();
        canvas.clipPath(mouth);
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(0, lower(0) + 1.5 * u),
            width: half * 1.15,
            height: open * 10 * u,
          ),
          Paint()..color = _tongue,
        );
        canvas.restore();
      }
      canvas.drawPath(mouth, stroke);
    } else {
      canvas.drawPath(lip, stroke);
    }
  }

  void _paintTuft(
    Canvas canvas,
    double u,
    Offset root,
    double tuft,
    Paint stroke,
  ) {
    final t = tuft.clamp(-1.2, 1.3);
    final spread = 0.42 + 0.3 * t.abs();
    final length = (9 + 4 * math.max(t, 0)) * u;
    final droop = math.max(-t, 0) * 1.5;
    // Start a little inside the body so the roots stay hidden behind it.
    final base = root + Offset(0, 3 * u);

    for (final strand in const [-1.0, 0.0, 1.0]) {
      final angle = strand * spread + t * 0.12;
      final bend = angle + (strand == 0 ? droop * 0.5 : strand * droop);
      final start = base + Offset(strand * 3.2 * u, 0);
      final mid = start + _up(angle) * (length * 0.55);
      final tip = mid + _up(bend) * (length * 0.6);
      canvas.drawPath(
        Path()
          ..moveTo(start.dx, start.dy)
          ..quadraticBezierTo(mid.dx, mid.dy, tip.dx, tip.dy),
        stroke,
      );
    }
  }

  /// Unit vector pointing up, rotated clockwise by [angle].
  Offset _up(double angle) => Offset(math.sin(angle), -math.cos(angle));

  /// The anger mark: four little hooks around a centre, like a throbbing
  /// vein in a comic.
  void _paintVein(
    Canvas canvas,
    double u,
    Offset center,
    double weight,
    double throb,
  ) {
    final paint = Paint()
      ..color = _vein.withValues(alpha: weight)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6 * u
      ..strokeCap = StrokeCap.round;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(weight * throb);
    canvas.rotate(0.3);
    final gap = 1.9 * u;
    final arm = 6.4 * u;
    for (var quarter = 0; quarter < 4; quarter++) {
      canvas.drawPath(
        Path()
          ..moveTo(gap, arm)
          ..quadraticBezierTo(gap, gap, arm, gap),
        paint,
      );
      canvas.rotate(math.pi / 2);
    }
    canvas.restore();
  }

  /// A water drop with its point at [top].
  Path _drop(Offset top, double height) {
    final r = height * 0.36;
    final cy = top.dy + height - r;
    return Path()
      ..moveTo(top.dx, top.dy)
      ..quadraticBezierTo(
        top.dx + r * 1.25,
        top.dy + height * 0.5,
        top.dx + r,
        cy,
      )
      ..arcToPoint(Offset(top.dx - r, cy), radius: Radius.circular(r))
      ..quadraticBezierTo(
        top.dx - r * 1.25,
        top.dy + height * 0.5,
        top.dx,
        top.dy,
      )
      ..close();
  }

  /// `|x/a|^n + |y/b|^n = 1`: an ellipse at n = 2, boxier as n grows.
  Path _superellipse(Offset center, double a, double b, double n) {
    final exponent = 2 / n.clamp(2.0, 6.0);
    const steps = 96;
    final path = Path();
    for (var i = 0; i < steps; i++) {
      final angle = i / steps * 2 * math.pi;
      final c = math.cos(angle);
      final s = math.sin(angle);
      final x = center.dx + a * c.sign * math.pow(c.abs(), exponent);
      final y = center.dy + b * s.sign * math.pow(s.abs(), exponent);
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    return path..close();
  }

  @override
  bool shouldRepaint(MoodFacePainter oldDelegate) {
    if (_fixed == null || oldDelegate._fixed == null) return true;
    return oldDelegate._fixed != _fixed ||
        oldDelegate.ink != ink ||
        oldDelegate.simple != simple ||
        oldDelegate.onDark != onDark;
  }
}
