import 'dart:async';

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../core/face/mood_face.dart';
import '../../core/haptics.dart';
import '../../core/motion.dart';
import '../../core/widgets/doodles.dart';
import '../../core/widgets/entrance.dart';
import '../../data/models/mood_type.dart';

// The little acted-out scenes at the top of each onboarding page. Each one
// takes `appear`, which the screen plays from 0 to 1 every time the page
// comes into view, and `active`, which is true while the page is the
// current one. Scenes loop only while active.

/// Colours for the shapes around a character. They have to show up on the
/// page's pastel and on the white shape behind the character alike.
List<Color> _doodleColors(MoodType mood) => [
  mood.color,
  AppColors.ink.withValues(alpha: 0.22),
  AppColors.primary.withValues(alpha: 0.6),
];

/// Page one: the character runs through all seven moods by itself, and the
/// shapes around it change with it. Tapping it moves on straight away.
class MoodCycleScene extends StatefulWidget {
  const MoodCycleScene({
    super.key,
    required this.mood,
    required this.appear,
    required this.active,
    required this.faceSize,
  });

  /// The mood on show. The screen listens to it to colour the page.
  final ValueNotifier<MoodType> mood;
  final Animation<double> appear;
  final bool active;
  final double faceSize;

  @override
  State<MoodCycleScene> createState() => _MoodCycleSceneState();
}

class _MoodCycleSceneState extends State<MoodCycleScene>
    with SingleTickerProviderStateMixin {
  static const _every = Duration(milliseconds: 1900);

  late final AnimationController _pulse;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 620),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(MoodCycleScene oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final run = widget.active && !context.reduceMotion;
    if (run && _timer == null) {
      _timer = Timer.periodic(_every, (_) => _advance());
    } else if (!run && _timer != null) {
      _timer!.cancel();
      _timer = null;
    }
  }

  void _advance() {
    widget.mood.value = widget.mood.value.next;
    _pulse.forward(from: 0);
  }

  void _tap() {
    Haptics.selection();
    // Start the wait again, so the next change is a full beat away.
    _timer?.cancel();
    _timer = null;
    _advance();
    _sync();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<MoodType>(
      valueListenable: widget.mood,
      builder: (context, mood, _) => Column(
        children: [
          Expanded(
            child: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: EnterOn(
                    animation: widget.appear,
                    from: 0.3,
                    to: 0.85,
                    offset: Offset.zero,
                    scale: 0.6,
                    spring: true,
                    child: MoodDoodles(
                      mood: mood,
                      colors: _doodleColors(mood),
                      scale: 1.25,
                    ),
                  ),
                ),
                Positioned.fill(
                  child: PulseRing(
                    animation: _pulse,
                    color: Colors.white,
                    from: 0.42,
                    to: 0.98,
                  ),
                ),
                EnterOn(
                  animation: widget.appear,
                  to: 0.6,
                  offset: const Offset(0, 30),
                  scale: 0.5,
                  spring: true,
                  child: GestureDetector(
                    onTap: _tap,
                    child: MoodFace(
                      mood: mood,
                      size: widget.faceSize,
                      onDark: false,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          EnterOn(
            animation: widget.appear,
            from: 0.4,
            to: 0.9,
            child: _MoodDial(mood: mood),
          ),
        ],
      ),
    );
  }
}

/// Seven dots, one per mood. The current one opens into a labelled pill.
class _MoodDial extends StatelessWidget {
  const _MoodDial({required this.mood});

  final MoodType mood;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 28,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final each in MoodType.values)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: AnimatedSize(
                duration: Motion.standard,
                curve: Motion.curve,
                child: each == mood ? _pill(each) : _dot(each),
              ),
            ),
        ],
      ),
    );
  }

  Widget _dot(MoodType mood) {
    return Container(
      width: 10,
      height: 10,
      decoration: BoxDecoration(color: mood.color, shape: BoxShape.circle),
    );
  }

  Widget _pill(MoodType mood) {
    return Container(
      height: 28,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _dot(mood),
          const SizedBox(width: 6),
          Text(
            mood.label,
            style: jakarta(
              size: 12,
              weight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}
