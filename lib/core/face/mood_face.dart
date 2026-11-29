import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../data/models/mood_type.dart';
import '../motion.dart';
import 'face_params.dart';
import 'mood_face_painter.dart';

/// Which colour the character's body takes.
enum FaceTone {
  /// The mood colour itself. For light or dark neutral backgrounds.
  solid,

  /// A lighter tint of the mood colour. For when the background is already
  /// the mood colour, as on the check-in screen.
  tint;

  Color colorFor(MoodType mood) => switch (this) {
    FaceTone.solid => mood.color,
    FaceTone.tint => mood.tint,
  };
}

/// The living MoodFlow character.
///
/// Changing [mood] morphs every feature (and the body colour) to the new
/// expression on a spring. While idle it blinks every 3-5 seconds, breathes,
/// glances around now and then, and moves the way its mood does: great
/// bounces, anxious jitters, sad sheds a tear. With reduce-motion on, it
/// switches expression without the spring and stays still.
class MoodFace extends StatefulWidget {
  const MoodFace({
    super.key,
    required this.mood,
    this.size = 160,
    this.tone = FaceTone.solid,
    this.look,
    this.cheer,
    this.idle = true,
    this.onDark,
  });

  final MoodType mood;
  final double size;
  final FaceTone tone;

  /// Whether the face sits on a dark background. Defaults to the theme:
  /// true in dark mode. Set it where the background does not follow the
  /// theme, e.g. false on a mood colour and true on the dark hero card.
  final bool? onDark;

  /// Where the eyes look, each axis -1..1. Usually fed from a drag.
  final ValueListenable<Offset>? look;

  /// 0..1 blend towards a delighted face, whatever the mood. Used by the
  /// save celebration.
  final Animation<double>? cheer;

  /// Whether to blink and breathe.
  final bool idle;

  @override
  State<MoodFace> createState() => _MoodFaceState();
}

class _MoodFaceState extends State<MoodFace> with TickerProviderStateMixin {
  late final AnimationController _morph;
  late final AnimationController _breath;
  late final AnimationController _blink;

  /// Seconds since the face started idling. Drives the mood's own motion.
  late final AnimationController _clock;
  late final Animation<double> _breathScale;
  late Listenable _repaint;

  late FaceParams _from;
  late FaceParams _to;
  late Color _fromColor;
  late Color _toColor;

  final _random = math.Random();
  Timer? _blinkTimer;
  bool _idling = false;

  /// Starts each face at a different point of its loop, so several faces
  /// on one screen do not move in step.
  late final double _clockOffset = 1 + _random.nextDouble() * 20;

  @override
  void initState() {
    super.initState();
    _from = _to = FaceParams.of(widget.mood);
    _fromColor = _toColor = widget.tone.colorFor(widget.mood);
    _morph = AnimationController.unbounded(vsync: this, value: 1);
    _breath = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    );
    _blink = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 80),
      reverseDuration: const Duration(milliseconds: 130),
    );
    _clock = AnimationController(
      vsync: this,
      // Counts seconds for an hour, then starts over.
      upperBound: 3600,
      duration: const Duration(hours: 1),
      // Reduce-motion must not speed this up; it is simply never started.
      animationBehavior: AnimationBehavior.preserve,
    );
    _breathScale = Tween<double>(
      begin: 1,
      end: 1.03,
    ).animate(CurvedAnimation(parent: _breath, curve: Curves.easeInOut));
    _bindRepaint();
  }

  void _bindRepaint() {
    _repaint = Listenable.merge([
      _morph,
      _blink,
      _clock,
      widget.look,
      widget.cheer,
    ]);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncIdle();
  }

  @override
  void didUpdateWidget(MoodFace oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.look != widget.look || oldWidget.cheer != widget.cheer) {
      _bindRepaint();
    }
    if (oldWidget.mood != widget.mood || oldWidget.tone != widget.tone) {
      // Start from wherever the face is right now, so a change in the
      // middle of a morph carries on smoothly.
      _from = _params;
      _fromColor = _bodyColor;
      _to = FaceParams.of(widget.mood);
      _toColor = widget.tone.colorFor(widget.mood);
      if (context.reduceMotion) {
        _morph.value = 1;
      } else {
        _morph.value = 0;
        _morph.springTo(1);
      }
    }
    if (oldWidget.idle != widget.idle) _syncIdle();
  }

  void _syncIdle() {
    final shouldIdle = widget.idle && !context.reduceMotion;
    if (shouldIdle == _idling) return;
    _idling = shouldIdle;
    if (shouldIdle) {
      _breath.repeat(reverse: true);
      _clock.repeat();
      _scheduleBlink();
    } else {
      _breath.stop();
      _breath.value = 0;
      _clock.stop();
      _blinkTimer?.cancel();
      _blink.value = 0;
    }
  }

  void _scheduleBlink() {
    _blinkTimer?.cancel();
    _blinkTimer = Timer(
      Duration(milliseconds: 3000 + _random.nextInt(2000)),
      () {
        if (!mounted || !_idling) return;
        _blink.forward().whenCompleteOrCancel(() {
          if (mounted) _blink.reverse();
        });
        _scheduleBlink();
      },
    );
  }

  FaceParams get _params => FaceParams.lerp(_from, _to, _morph.value);

  Color get _bodyColor =>
      Color.lerp(_fromColor, _toColor, _morph.value.clamp(0.0, 1.0))!;

  FaceFrame _frame() {
    var params = _params;
    final cheer = widget.cheer?.value ?? 0;
    if (cheer > 0) params = FaceParams.lerp(params, params.cheering, cheer);
    final time = _idling ? _clock.value + _clockOffset : 0.0;
    final look = widget.look?.value ?? Offset.zero;
    return FaceFrame(
      params: params,
      bodyColor: _bodyColor,
      // A drag decides where the eyes look; otherwise they wander.
      look: look == Offset.zero ? _glance(time) : look,
      blink: _blink.value,
      time: time,
    );
  }

  /// Every few seconds the eyes drift to a new spot and back.
  Offset _glance(double time) {
    if (time <= 0) return Offset.zero;
    const period = 4.3;
    final cycle = (time / period).floor();
    final f = time / period - cycle;
    if (f > 0.32) return Offset.zero;
    final ease = math.sin(f / 0.32 * math.pi);
    double random(int n) {
      final x = math.sin(n * 12.9898) * 43758.5453;
      return x - x.floorToDouble();
    }

    return Offset(random(cycle) * 2 - 1, (random(cycle + 31) * 2 - 1) * 0.5) *
        (ease * 0.85);
  }

  @override
  void dispose() {
    _blinkTimer?.cancel();
    _morph.dispose();
    _breath.dispose();
    _blink.dispose();
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '${widget.mood.label} face',
      image: true,
      child: ScaleTransition(
        scale: _breathScale,
        // Breathe from the ground up rather than from the middle.
        alignment: const Alignment(0, 0.85),
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size.square(widget.size),
            painter: MoodFacePainter(
              frame: _frame,
              repaint: _repaint,
              onDark: widget.onDark ?? isDarkTheme(context),
            ),
          ),
        ),
      ),
    );
  }
}

/// The character without any animation. Cheap enough to use by the dozen,
/// e.g. one per calendar day.
class StaticMoodFace extends StatelessWidget {
  const StaticMoodFace({
    super.key,
    required this.mood,
    required this.size,
    this.tone = FaceTone.solid,
    this.simple = false,
    this.onDark,
  });

  final MoodType mood;
  final double size;
  final FaceTone tone;

  /// See [MoodFace.onDark].
  final bool? onDark;

  /// Bolder, simpler features for faces under about 48px.
  final bool simple;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: Size.square(size),
      painter: MoodFacePainter.fixed(
        FaceFrame(params: FaceParams.of(mood), bodyColor: tone.colorFor(mood)),
        simple: simple,
        onDark: onDark ?? isDarkTheme(context),
      ),
    );
  }
}

bool isDarkTheme(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark;
