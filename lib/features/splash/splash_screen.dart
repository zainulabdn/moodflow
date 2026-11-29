import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../core/face/mood_face.dart';
import '../../core/motion.dart';
import '../../core/widgets/doodles.dart';
import '../../data/models/mood_type.dart';

/// The logo animation that opens the app, every time it starts.
///
/// Seven dots, one per mood, pop in on a ring, spiral into the centre and
/// burst into the character. It wakes up, the name rises in letter by
/// letter, and then the whole screen opens like an iris onto whatever is
/// underneath. A tap skips to the opening.
///
/// It is meant to sit on top of the next screen in a [Stack], not to be a
/// route of its own, so the two can overlap while it opens.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key, required this.onReveal, required this.onDone});

  /// Called when the splash starts to open. The screen underneath should
  /// begin its own entrance now.
  final VoidCallback onReveal;

  /// Called when nothing of the splash is left and it can be removed.
  final VoidCallback onDone;

  /// The native launch screens (iOS storyboard, Android launch background)
  /// use the same colour, so the hand-over from the system cannot be seen.
  static const background = AppColors.ink;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

// The timeline, in milliseconds from the first frame.
const _dotsAt = 80;
const _dotStagger = 45;
const _dotGrow = 260;
const _swirlAt = 520;
const _popAt = 1040;
const _wakeAt = 1400;
const _nameAt = 1250;
const _letterStagger = 40;
const _taglineAt = 1750;
const _exitAt = 2350;
const _total = 2900;

/// How far [ms] is through the stretch [from]..[to], 0 to 1.
double _unit(double ms, num from, num to) =>
    ((ms - from) / (to - from)).clamp(0.0, 1.0);

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _timeline;
  late final Animation<double> _burst;
  late final Animation<double> _ring;

  final _stageKey = GlobalKey();
  Timer? _hold;
  bool _started = false;
  bool _reduceMotion = false;

  /// Whether the character has opened its eyes.
  bool _awake = false;
  bool _revealed = false;
  Offset? _irisCenter;

  double get _ms => _timeline.value * _total;

  @override
  void initState() {
    super.initState();
    _timeline =
        AnimationController(
            vsync: this,
            duration: const Duration(milliseconds: _total),
            // The system's reduce-motion setting must not fast-forward
            // this; it gets its own still version below.
            animationBehavior: AnimationBehavior.preserve,
          )
          ..addListener(_onTick)
          ..addStatusListener((status) {
            if (status == AnimationStatus.completed) widget.onDone();
          });
    _burst = CurvedAnimation(
      parent: _timeline,
      curve: const Interval(_popAt / _total, (_popAt + 520) / _total),
    );
    _ring = CurvedAnimation(
      parent: _timeline,
      curve: const Interval(_popAt / _total, (_popAt + 600) / _total),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _reduceMotion = context.reduceMotion;
    if (_reduceMotion) {
      // No show: the finished logo, held for a moment, then a fade.
      _awake = true;
      _timeline.value = _exitAt / _total;
      _hold = Timer(const Duration(milliseconds: 900), _timeline.forward);
    } else {
      _timeline.forward();
    }
  }

  void _onTick() {
    final ms = _ms;
    if (!_awake && ms >= _wakeAt) setState(() => _awake = true);
    if (!_revealed && ms > _exitAt) {
      _revealed = true;
      _irisCenter = _stageCenter();
      widget.onReveal();
    }
  }

  /// The middle of the character, which is where the iris opens from.
  Offset? _stageCenter() {
    final stage = _stageKey.currentContext?.findRenderObject();
    final self = context.findRenderObject();
    if (stage is! RenderBox || self is! RenderBox || !stage.hasSize) {
      return null;
    }
    return stage.localToGlobal(stage.size.center(Offset.zero), ancestor: self);
  }

  void _skip() {
    if (_revealed) return;
    _hold?.cancel();
    if (!_awake) setState(() => _awake = true);
    if (_ms < _exitAt) _timeline.value = _exitAt / _total;
    _timeline.forward();
  }

  @override
  void dispose() {
    _hold?.cancel();
    _timeline.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final stage = (screen.shortestSide * 0.62).clamp(190.0, 300.0);

    // Text needs a Material above it, and the splash sits outside any
    // Scaffold.
    return Material(
      type: MaterialType.transparency,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: Colors.transparent,
        ),
        child: Semantics(
          label: 'MoodFlow',
          child: ExcludeSemantics(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _skip,
              child: AnimatedBuilder(
                animation: _timeline,
                builder: (context, _) {
                  final ms = _ms;
                  final exit = _unit(ms, _exitAt, _total);
                  final content = _content(ms, exit, stage);
                  if (_reduceMotion) {
                    return Opacity(
                      opacity: 1 - exit,
                      child: ColoredBox(
                        color: SplashScreen.background,
                        child: content,
                      ),
                    );
                  }
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      CustomPaint(
                        painter: _CurtainPainter(
                          color: SplashScreen.background,
                          center: _irisCenter,
                          open: Curves.easeInOutCubic.transform(exit),
                        ),
                      ),
                      content,
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _content(double ms, double exit, double stage) {
    // As the iris opens, everything on the splash lifts off and fades.
    final leaving = _reduceMotion ? 0.0 : exit;
    final pop = Motion.springCurve.transform(_unit(ms, _popAt, _popAt + 460));
    final doodles = Motion.springCurve.transform(
      _unit(ms, _wakeAt, _wakeAt + 450),
    );
    final tagline = Motion.curve.transform(
      _unit(ms, _taglineAt, _taglineAt + 400),
    );

    return Opacity(
      opacity: 1 - _unit(leaving, 0, 0.42),
      child: Transform.scale(
        scale: 1 + 0.14 * Curves.easeIn.transform(leaving),
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox.square(
                key: _stageKey,
                dimension: stage,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Positioned.fill(
                      child: Opacity(
                        opacity: doodles.clamp(0.0, 1.0),
                        child: Transform.scale(
                          scale: 0.6 + 0.4 * doodles,
                          child: MoodDoodles(
                            mood: MoodType.great,
                            colors: [
                              AppColors.sun,
                              Colors.white.withValues(alpha: 0.8),
                              AppColors.primary,
                            ],
                          ),
                        ),
                      ),
                    ),
                    Positioned.fill(
                      child: CustomPaint(painter: _SwirlPainter(ms)),
                    ),
                    Positioned.fill(
                      child: PulseRing(
                        animation: _ring,
                        color: Colors.white.withValues(alpha: 0.9),
                        from: 0.3,
                        to: 0.98,
                      ),
                    ),
                    Positioned.fill(
                      child: BurstLines(
                        animation: _burst,
                        colors: const [AppColors.sun, Colors.white],
                        from: 0.5,
                        to: 0.96,
                      ),
                    ),
                    Transform.scale(
                      scale: pop,
                      child: MoodFace(
                        // Pops out asleep, then wakes up delighted.
                        mood: _awake ? MoodType.great : MoodType.calm,
                        size: stage * 0.6,
                        onDark: true,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.sm),
              _Wordmark(ms: ms),
              const SizedBox(height: 10),
              Opacity(
                opacity: tagline,
                child: Transform.translate(
                  offset: Offset(0, 12 * (1 - tagline)),
                  child: Text(
                    'Every feeling gets a face.',
                    style: jakarta(
                      size: 15,
                      weight: FontWeight.w500,
                      color: Colors.white.withValues(alpha: 0.62),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "MoodFlow", each letter springing up from below a beat after the last.
class _Wordmark extends StatelessWidget {
  const _Wordmark({required this.ms});

  final double ms;

  static const _letters = 'MoodFlow';

  @override
  Widget build(BuildContext context) {
    return MediaQuery.withNoTextScaling(
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [for (var i = 0; i < _letters.length; i++) _letter(i)],
      ),
    );
  }

  Widget _letter(int index) {
    final start = _nameAt + index * _letterStagger;
    final rise = Motion.springCurve.transform(_unit(ms, start, start + 420));
    final fade = _unit(ms, start, start + 160);
    return Opacity(
      opacity: fade,
      child: Transform.translate(
        offset: Offset(0, 30 * (1 - rise)),
        child: Text(
          _letters[index],
          style: jakarta(
            size: 42,
            weight: FontWeight.w800,
            // "Mood" in white, "Flow" in yellow.
            color: index < 4 ? Colors.white : AppColors.sun,
            height: 1.1,
            letterSpacing: -1,
          ),
        ),
      ),
    );
  }
}

/// The seven mood dots: they pop in on a ring, then spiral into the centre,
/// each trailing a few fading copies of itself.
class _SwirlPainter extends CustomPainter {
  const _SwirlPainter(this.ms);

  final double ms;

  @override
  void paint(Canvas canvas, Size size) {
    // Once the character has popped out, the dots have become it.
    if (ms >= _popAt + 80) return;
    final center = size.center(Offset.zero);
    final ringRadius = size.shortestSide * 0.32;
    final dotRadius = size.shortestSide * 0.04;
    final swirl = _unit(ms, _swirlAt, _popAt);
    const moods = MoodType.values;

    for (var i = 0; i < moods.length; i++) {
      final start = _dotsAt + i * _dotStagger;
      final grown = Curves.easeOutBack.transform(
        _unit(ms, start, start + _dotGrow),
      );
      if (grown <= 0) continue;
      // Trailing copies first, so the dot itself is painted on top.
      for (var ghost = 3; ghost >= 0; ghost--) {
        if (ghost > 0 && swirl <= 0) continue;
        final s = (swirl - ghost * 0.05).clamp(0.0, 1.0);
        final radius = ringRadius * (1 - Curves.easeInCubic.transform(s));
        final angle =
            -math.pi / 2 +
            i * 2 * math.pi / moods.length +
            // A slow drift while they wait, then a turn and a quarter in.
            ms / 1000 * 0.5 +
            Curves.easeIn.transform(s) * 2 * math.pi * 1.25;
        canvas.drawCircle(
          center + Offset(math.cos(angle), math.sin(angle)) * radius,
          dotRadius * grown * (1 - 0.3 * s) * (1 - ghost * 0.2),
          Paint()
            ..color = moods[i].color.withValues(
              alpha: ghost == 0 ? 1 : 0.34 / ghost,
            ),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_SwirlPainter oldDelegate) => oldDelegate.ms != ms;
}

/// The splash background, with a round hole that grows from [center] until
/// nothing of the background is left.
class _CurtainPainter extends CustomPainter {
  const _CurtainPainter({
    required this.color,
    required this.center,
    required this.open,
  });

  final Color color;
  final Offset? center;

  /// 0 = closed, 1 = fully open.
  final double open;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final rect = Offset.zero & size;
    if (open <= 0) {
      canvas.drawRect(rect, paint);
      return;
    }
    final middle = center ?? rect.center;
    // Far enough to clear the corner furthest from the middle.
    final dx = math.max(middle.dx, size.width - middle.dx);
    final dy = math.max(middle.dy, size.height - middle.dy);
    final full = math.sqrt(dx * dx + dy * dy);
    canvas.drawPath(
      Path()
        ..fillType = PathFillType.evenOdd
        ..addRect(rect)
        ..addOval(Rect.fromCircle(center: middle, radius: full * open)),
      paint,
    );
  }

  @override
  bool shouldRepaint(_CurtainPainter oldDelegate) =>
      oldDelegate.open != open ||
      oldDelegate.center != center ||
      oldDelegate.color != color;
}
