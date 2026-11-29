import 'package:flutter/foundation.dart';

import '../../data/models/mood_type.dart';

/// Everything that defines one expression of the MoodFlow character.
///
/// Each mood is a single set of these numbers. Morphing between moods is a
/// plain [lerp] of every field, which is why accessories are weights from
/// 0 (hidden) to 1 (shown) instead of an on/off switch.
@immutable
class FaceParams {
  const FaceParams({
    this.browAngle = 0,
    this.browHeight = 0.5,
    this.eyeOpen = 1,
    this.eyeArc = 0,
    this.pupil = 1,
    this.mouthCurve = 0,
    this.mouthWidth = 0.5,
    this.mouthOpen = 0,
    this.mouthWobble = 0,
    this.blush = 0,
    this.sunglasses = 0,
    this.tear = 0,
    this.sweat = 0,
    this.steam = 0,
    this.squash = 1,
    this.corner = 2.6,
    this.tilt = 0,
    this.tuft = 0,
    this.bob = 0,
    this.sway = 0,
    this.jitter = 0,
    this.drip = 0,
    this.pulse = 0,
    this.glint = 0,
  });

  /// Brow rotation in radians. Positive pulls the inner ends down (angry),
  /// negative lifts them (sad, worried).
  final double browAngle;

  /// 0 = brows resting on the eyes, 1 = raised high.
  final double browHeight;

  /// 0 = closed, 1 = wide open.
  final double eyeOpen;

  /// Shape of a closed eye: 1 arches up (a happy squint), -1 curves down
  /// (resting, peaceful).
  final double eyeArc;

  /// Pupil size, 1 = normal. Smaller reads as startled.
  final double pupil;

  /// -1 = full frown, 1 = full smile.
  final double mouthCurve;

  /// 0 = tiny mouth, 1 = wide.
  final double mouthWidth;

  /// 0 = closed line, 1 = wide open.
  final double mouthOpen;

  /// 0 = smooth mouth, 1 = wavy, uneasy line.
  final double mouthWobble;

  /// Cheek colour, 0..1.
  final double blush;

  /// Accessory weights, 0..1.
  final double sunglasses;
  final double tear;
  final double sweat;
  final double steam;

  /// Body width over height. Above 1 is wider and flatter.
  final double squash;

  /// Body roundness as a superellipse exponent: 2 is an ellipse, larger
  /// values get boxier.
  final double corner;

  /// Head tilt in radians.
  final double tilt;

  /// The hair tuft: -1 droops, 0 rests, 1 stands up spiky.
  final double tuft;

  // How the mood moves while idle, each 0 (not at all) to 1 (fully). They
  // are part of the expression, so they blend when the mood changes.

  /// Bouncing up and down.
  final double bob;

  /// Rocking slowly from side to side.
  final double sway;

  /// Fast, small shaking.
  final double jitter;

  /// Tear or sweat drop swelling, running down and falling.
  final double drip;

  /// The anger mark throbbing.
  final double pulse;

  /// A shine sweeping across the sunglasses.
  final double glint;

  /// Linear blend from [a] to [b]. [t] may go outside 0..1; a spring that
  /// overshoots gives the features a little bounce, and the painter clamps
  /// whatever must stay in range.
  static FaceParams lerp(FaceParams a, FaceParams b, double t) {
    double mix(double from, double to) => from + (to - from) * t;
    return FaceParams(
      browAngle: mix(a.browAngle, b.browAngle),
      browHeight: mix(a.browHeight, b.browHeight),
      eyeOpen: mix(a.eyeOpen, b.eyeOpen),
      eyeArc: mix(a.eyeArc, b.eyeArc),
      pupil: mix(a.pupil, b.pupil),
      mouthCurve: mix(a.mouthCurve, b.mouthCurve),
      mouthWidth: mix(a.mouthWidth, b.mouthWidth),
      mouthOpen: mix(a.mouthOpen, b.mouthOpen),
      mouthWobble: mix(a.mouthWobble, b.mouthWobble),
      blush: mix(a.blush, b.blush),
      sunglasses: mix(a.sunglasses, b.sunglasses),
      tear: mix(a.tear, b.tear),
      sweat: mix(a.sweat, b.sweat),
      steam: mix(a.steam, b.steam),
      squash: mix(a.squash, b.squash),
      corner: mix(a.corner, b.corner),
      tilt: mix(a.tilt, b.tilt),
      tuft: mix(a.tuft, b.tuft),
      bob: mix(a.bob, b.bob),
      sway: mix(a.sway, b.sway),
      jitter: mix(a.jitter, b.jitter),
      drip: mix(a.drip, b.drip),
      pulse: mix(a.pulse, b.pulse),
      glint: mix(a.glint, b.glint),
    );
  }

  /// The parameter set for [mood].
  static FaceParams of(MoodType mood) => switch (mood) {
    MoodType.great => _great,
    MoodType.good => _good,
    MoodType.calm => _calm,
    MoodType.okay => _okay,
    MoodType.sad => _sad,
    MoodType.anxious => _anxious,
    MoodType.angry => _angry,
  };

  static const _great = FaceParams(
    browAngle: -0.10,
    browHeight: 1.0,
    eyeOpen: 1,
    mouthCurve: 1,
    mouthWidth: 0.95,
    mouthOpen: 0.7,
    blush: 0.5,
    sunglasses: 1,
    squash: 1.03,
    corner: 2.5,
    tilt: -0.05,
    tuft: 0.5,
    bob: 1,
    sway: 0.25,
    glint: 1,
  );

  static const _good = FaceParams(
    browAngle: -0.06,
    browHeight: 0.7,
    eyeOpen: 0.92,
    mouthCurve: 0.85,
    mouthWidth: 0.7,
    mouthOpen: 0.14,
    blush: 0.85,
    corner: 2.4,
    tuft: 0.2,
    bob: 0.3,
    sway: 0.8,
  );

  static const _calm = FaceParams(
    browAngle: -0.03,
    browHeight: 0.6,
    eyeOpen: 0,
    eyeArc: -1,
    mouthCurve: 0.42,
    mouthWidth: 0.36,
    blush: 0.45,
    squash: 1.05,
    corner: 2.2,
    tuft: -0.15,
    sway: 0.35,
  );

  static const _okay = FaceParams(
    browHeight: 0.5,
    eyeOpen: 0.8,
    mouthCurve: 0.06,
    mouthWidth: 0.42,
    corner: 2.8,
    sway: 0.2,
  );

  static const _sad = FaceParams(
    browAngle: -0.42,
    browHeight: 0.5,
    eyeOpen: 0.72,
    pupil: 0.95,
    mouthCurve: -0.8,
    mouthWidth: 0.5,
    tear: 1,
    squash: 1.04,
    corner: 3.0,
    tilt: 0.06,
    tuft: -0.7,
    sway: 0.55,
    drip: 1,
  );

  static const _anxious = FaceParams(
    browAngle: -0.28,
    browHeight: 0.95,
    eyeOpen: 1,
    pupil: 0.58,
    mouthCurve: -0.15,
    mouthWidth: 0.58,
    mouthWobble: 1,
    sweat: 1,
    squash: 0.96,
    corner: 2.6,
    tuft: 0.85,
    jitter: 1,
    drip: 1,
  );

  static const _angry = FaceParams(
    browAngle: 0.5,
    browHeight: 0.02,
    eyeOpen: 0.62,
    pupil: 0.85,
    mouthCurve: -0.65,
    mouthWidth: 0.5,
    steam: 1,
    squash: 1.06,
    corner: 3.7,
    tuft: 1,
    jitter: 0.75,
    pulse: 1,
  );

  /// This face, delighted. Blended in for the save celebration, so every
  /// mood ends on a smile. Sunglasses stay on if they were on.
  FaceParams get cheering => FaceParams(
    browAngle: -0.12,
    browHeight: 1,
    eyeOpen: 0.04,
    eyeArc: 1,
    pupil: 1,
    mouthCurve: 1,
    mouthWidth: 0.92,
    mouthOpen: 0.8,
    blush: 0.95,
    sunglasses: sunglasses,
    squash: 1.02,
    corner: 2.4,
    tuft: 0.5,
    bob: 1,
    glint: glint,
  );
}
