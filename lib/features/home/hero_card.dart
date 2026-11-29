import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sensors_plus/sensors_plus.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../core/face/mood_face.dart';
import '../../core/motion.dart';
import '../../core/widgets/doodles.dart';
import '../../core/widgets/pressable_scale.dart';
import '../../data/models/mood_type.dart';

/// How fast the device is turning, in radians per second: `dx` around its
/// horizontal axis (top edge towards or away from you), `dy` around its
/// vertical axis (left and right edges). Tests override this with an empty
/// stream, since there is no sensor to listen to.
final gyroscopeProvider = Provider<Stream<Offset>>((ref) {
  return gyroscopeEventStream(
    samplingPeriod: SensorInterval.gameInterval,
  ).map((event) => Offset(event.x, event.y));
});

/// The dark "Daily check-in" card on Home.
///
/// It tilts in 3D as the phone moves (up to 8 degrees) and also leans under
/// a finger, and its character shifts further than the card for parallax.
class HeroCard extends ConsumerStatefulWidget {
  const HeroCard({super.key, required this.todayMood, required this.onOpen});

  /// Today's mood if the user already checked in, otherwise null.
  final MoodType? todayMood;

  /// Called with the card's rectangle on screen, the starting point of the
  /// container transform into the check-in screen.
  final ValueChanged<Rect> onOpen;

  static const height = 172.0;

  @override
  ConsumerState<HeroCard> createState() => _HeroCardState();
}

class _HeroCardState extends ConsumerState<HeroCard>
    with SingleTickerProviderStateMixin {
  /// 8 degrees.
  static const _maxTilt = 8 * math.pi / 180;

  /// Slow turns below this are sensor noise, not movement.
  static const _deadZone = 0.03;

  /// Moods the character cycles through while waiting for a check-in.
  static const _showcase = [
    MoodType.good,
    MoodType.great,
    MoodType.calm,
    MoodType.okay,
  ];

  /// Current tilt in radians. `dx` leans the right edge away, `dy` leans the
  /// bottom edge away.
  final _tilt = ValueNotifier(Offset.zero);

  late final Ticker _ticker;
  Duration _lastTick = Duration.zero;
  StreamSubscription<Offset>? _gyro;
  Offset _rate = Offset.zero;
  DateTime _rateAt = DateTime.fromMillisecondsSinceEpoch(0);
  Offset _gyroTilt = Offset.zero;
  Offset _touchTilt = Offset.zero;
  Offset? _touchTarget;

  Timer? _showcaseTimer;
  int _showcaseIndex = 0;
  bool _motion = true;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    _showcaseTimer = Timer.periodic(const Duration(milliseconds: 3600), (_) {
      if (!mounted || widget.todayMood != null || !_motion) return;
      setState(() => _showcaseIndex = (_showcaseIndex + 1) % _showcase.length);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motion = !context.reduceMotion;
    if (_motion && _gyro == null) {
      _gyro = ref
          .read(gyroscopeProvider)
          .listen(
            _onGyro,
            // No gyroscope (or no permission): the card simply stays flat.
            onError: (Object _) {},
            cancelOnError: true,
          );
    } else if (!_motion) {
      _gyro?.cancel();
      _gyro = null;
      _tilt.value = Offset.zero;
    }
  }

  void _onGyro(Offset rate) {
    _rate = rate;
    _rateAt = DateTime.now();
    if (rate.distance > _deadZone) _wake();
  }

  void _wake() {
    if (!_ticker.isActive && _motion) {
      _lastTick = Duration.zero;
      _ticker.start();
    }
  }

  void _onTick(Duration elapsed) {
    final dt = _lastTick == Duration.zero
        ? 1 / 60
        : (elapsed - _lastTick).inMicroseconds / 1e6;
    _lastTick = elapsed;

    // A reading older than a fifth of a second means the sensor went quiet.
    final fresh = DateTime.now().difference(_rateAt).inMilliseconds < 200;
    final rate = fresh && _rate.distance > _deadZone ? _rate : Offset.zero;

    // The card has inertia: when the phone turns, the card stays behind for
    // a moment (it turns the opposite way on screen), then eases back.
    _gyroTilt -= Offset(rate.dy, rate.dx) * (dt * 0.7);
    _gyroTilt *= math.exp(-dt * 2.6);

    final target = _touchTarget ?? Offset.zero;
    _touchTilt += (target - _touchTilt) * (1 - math.exp(-dt * 14));

    final total = _gyroTilt + _touchTilt;
    final clamped = Offset(
      total.dx.clamp(-_maxTilt, _maxTilt),
      total.dy.clamp(-_maxTilt, _maxTilt),
    );
    _tilt.value = clamped;

    // Stop ticking once everything is back at rest, so an idle Home screen
    // does not keep drawing frames.
    final resting =
        _touchTarget == null &&
        rate == Offset.zero &&
        clamped.distance < 0.0008;
    if (resting) {
      _gyroTilt = Offset.zero;
      _touchTilt = Offset.zero;
      _tilt.value = Offset.zero;
      _ticker.stop();
    }
  }

  /// Leans the card towards the finger: the side being touched goes down.
  void _onPointer(Offset local, Size size) {
    if (!_motion) return;
    final nx = (local.dx / size.width * 2 - 1).clamp(-1.0, 1.0);
    final ny = (local.dy / size.height * 2 - 1).clamp(-1.0, 1.0);
    _touchTarget = Offset(nx, ny) * (_maxTilt * 0.85);
    _wake();
  }

  void _onPointerEnd() {
    _touchTarget = null;
    _wake();
  }

  void _open() {
    final box = context.findRenderObject()! as RenderBox;
    widget.onOpen(box.localToGlobal(Offset.zero) & box.size);
  }

  @override
  void dispose() {
    _showcaseTimer?.cancel();
    _gyro?.cancel();
    _ticker.dispose();
    _tilt.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final today = widget.todayMood;
    final mood = today ?? _showcase[_showcaseIndex];

    return PressableScale(
      onTap: _open,
      pressedScale: 0.97,
      semanticLabel: 'Daily check-in',
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = Size(constraints.maxWidth, HeroCard.height);
          return Listener(
            onPointerDown: (e) => _onPointer(e.localPosition, size),
            onPointerMove: (e) => _onPointer(e.localPosition, size),
            onPointerUp: (_) => _onPointerEnd(),
            onPointerCancel: (_) => _onPointerEnd(),
            child: SizedBox(
              height: HeroCard.height,
              child: ValueListenableBuilder<Offset>(
                valueListenable: _tilt,
                builder: (context, tilt, _) {
                  // How far along the 8 degrees we are, -1..1 per axis.
                  final lean = tilt / _maxTilt;
                  return Transform(
                    alignment: Alignment.center,
                    transform: Matrix4.identity()
                      ..setEntry(3, 2, 0.0011)
                      ..rotateX(tilt.dy)
                      ..rotateY(-tilt.dx),
                    child: Stack(
                      clipBehavior: Clip.none,
                      children: [
                        Positioned.fill(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: palette.card,
                              borderRadius: BorderRadius.circular(
                                AppRadius.card,
                              ),
                              boxShadow: palette.softShadow,
                            ),
                          ),
                        ),
                        // A quiet moving pattern on the card's surface. It
                        // changes with the character's mood and sits one
                        // layer above the card for parallax.
                        Positioned.fill(
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(AppRadius.card),
                            child: Transform.translate(
                              offset: lean * -8,
                              child: MoodDoodles(
                                mood: mood,
                                layout: DoodleLayout.scatter,
                                count: 9,
                                scale: 1.9,
                                colors: [
                                  AppColors.primary.withValues(alpha: 0.62),
                                  AppColors.sun.withValues(alpha: 0.42),
                                  Colors.white.withValues(alpha: 0.16),
                                ],
                              ),
                            ),
                          ),
                        ),
                        // Text floats a little above the card.
                        Positioned.fill(
                          child: Transform.translate(
                            offset: lean * -4,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(
                                AppSpace.lg,
                                22,
                                138,
                                20,
                              ),
                              child: _CardText(today: today),
                            ),
                          ),
                        ),
                        // The character floats highest: it moves the most
                        // and pokes out past the card's top and right edges.
                        Positioned(
                          right: -30,
                          top: -22,
                          child: Transform.translate(
                            offset: lean * -13,
                            child: MoodFace(
                              mood: mood,
                              size: 164,
                              onDark: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          );
        },
      ),
    );
  }
}

class _CardText extends StatelessWidget {
  const _CardText({required this.today});

  final MoodType? today;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Daily\ncheck-in',
          style: jakarta(
            size: 24,
            weight: FontWeight.w800,
            color: palette.onCard,
            height: 1.1,
            letterSpacing: -0.4,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          today == null
              ? 'A minute for yourself'
              : 'Today: ${today!.label.toLowerCase()}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: jakarta(
            size: 12,
            weight: FontWeight.w500,
            color: palette.onCard.withValues(alpha: 0.6),
          ),
        ),
        const Spacer(),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Text(
                today == null ? "Let's Go" : 'Check in again',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: jakarta(
                  size: 15,
                  weight: FontWeight.w800,
                  color: AppColors.sun,
                ),
              ),
            ),
            const SizedBox(width: 6),
            const Icon(
              Icons.arrow_forward_rounded,
              color: AppColors.sun,
              size: 18,
            ),
          ],
        ),
      ],
    );
  }
}
