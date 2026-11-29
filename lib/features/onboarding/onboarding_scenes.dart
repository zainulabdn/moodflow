import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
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

class _Prompt {
  const _Prompt(this.minutes, this.question, this.tags, this.color);

  final String minutes;
  final String question;
  final List<String> tags;
  final Color color;
}

/// Page two: a stack of reflection cards. The front card has its question
/// typed out and its tags pop in, then it is dealt to the back and the
/// next one comes forward. A character peeks over the top.
class ReflectScene extends StatefulWidget {
  const ReflectScene({
    super.key,
    required this.appear,
    required this.active,
    required this.faceSize,
  });

  final Animation<double> appear;
  final bool active;
  final double faceSize;

  @override
  State<ReflectScene> createState() => _ReflectSceneState();
}

class _ReflectSceneState extends State<ReflectScene>
    with SingleTickerProviderStateMixin {
  static final _prompts = [
    const _Prompt('2 MIN', 'What went well today?', [
      '#work',
      '#friends',
    ], Colors.white),
    _Prompt('4 MIN', 'What is still on your mind?', const [
      '#sleep',
      '#health',
    ], MoodType.great.wash),
    _Prompt('3 MIN', 'What are you grateful for?', const [
      '#family',
      '#small wins',
    ], MoodType.anxious.wash),
  ];

  /// How far each card behind the front one sits above it.
  static const _step = 24.0;

  // One round: type the question, pop the tags, rest, deal the card.
  static const _typeUntil = 0.40;
  static const _tagsUntil = 0.56;
  static const _dealFrom = 0.72;

  late final AnimationController _round;

  /// Which prompt is at the front.
  int _front = 0;

  @override
  void initState() {
    super.initState();
    _round =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 3400),
          animationBehavior: AnimationBehavior.preserve,
        )..addStatusListener((status) {
          if (status != AnimationStatus.completed) return;
          // The dealt card is now at the back: the same picture as the
          // start of a round with the next card in front.
          setState(() => _front = (_front + 1) % _prompts.length);
          _round.value = 0;
          _sync();
        });
    widget.appear.addStatusListener(_onAppear);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(ReflectScene oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.appear != widget.appear) {
      oldWidget.appear.removeStatusListener(_onAppear);
      widget.appear.addStatusListener(_onAppear);
    }
    _sync();
  }

  void _onAppear(AnimationStatus status) {
    if (mounted) _sync();
  }

  /// Rounds start once the cards have arrived, and stop when the page
  /// is left.
  void _sync() {
    final run =
        widget.active && widget.appear.isCompleted && !context.reduceMotion;
    if (run) {
      if (!_round.isAnimating) _round.forward();
    } else {
      _round.stop();
      if (widget.appear.isDismissed) _round.value = 0;
    }
  }

  @override
  void dispose() {
    widget.appear.removeStatusListener(_onAppear);
    _round.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final still = context.reduceMotion;
    return LayoutBuilder(
      builder: (context, box) {
        final cardWidth = math.min(box.maxWidth * 0.8, 300.0);
        final cardHeight = (box.maxHeight * 0.6).clamp(146.0, 178.0);
        final face = widget.faceSize * 0.56;
        final stackTop =
            box.maxHeight - cardHeight - _step * (_prompts.length - 1);

        return AnimatedBuilder(
          animation: Listenable.merge([widget.appear, _round]),
          builder: (context, _) {
            final appear = widget.appear.value;
            final round = _round.value;
            final typed = still
                ? 1.0
                : progressBetween(round, 0.05, _typeUntil);
            final tags = still
                ? 1.0
                : progressBetween(round, _typeUntil, _tagsUntil);
            final deal = Curves.easeInOutCubic.transform(
              progressBetween(round, _dealFrom, 1),
            );
            final faceUp = Motion.springCurve.transform(
              progressBetween(appear, 0.35, 0.9),
            );

            // Back to front. The card being dealt is on top for the first
            // half of its flight and underneath for the second.
            final order = [
              if (deal >= 0.5) 0,
              for (var slot = _prompts.length - 1; slot > 0; slot--) slot,
              if (deal < 0.5) 0,
            ];

            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  right: (box.maxWidth - cardWidth) / 2 + 14,
                  top: stackTop - face * 0.62 + face * 0.7 * (1 - faceUp),
                  child: Opacity(
                    opacity: progressBetween(appear, 0.35, 0.5),
                    child: MoodFace(
                      mood: MoodType.calm,
                      size: face,
                      onDark: false,
                    ),
                  ),
                ),
                for (final slot in order)
                  _card(
                    slot: slot,
                    deal: deal,
                    appear: appear,
                    typed: slot == 0 ? typed : 0,
                    tags: slot == 0 ? tags : 0,
                    caret:
                        slot == 0 &&
                        !still &&
                        round < _tagsUntil &&
                        (round * 14).floor().isEven,
                    box: box,
                    width: cardWidth,
                    height: cardHeight,
                  ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _card({
    required int slot,
    required double deal,
    required double appear,
    required double typed,
    required double tags,
    required bool caret,
    required BoxConstraints box,
    required double width,
    required double height,
  }) {
    final prompt = _prompts[(_front + slot) % _prompts.length];
    final last = _prompts.length - 1.0;

    double dx = 0;
    double depth; // 0 = front, growing towards the back
    double spin = 0;
    if (slot == 0) {
      // Out to the side in an arc, and back in behind the others.
      final arc = math.sin(deal * math.pi);
      dx = arc * width * 0.62;
      spin = arc * 0.2;
      depth = last * deal;
    } else {
      // Everything else moves one place forward.
      depth = slot - deal;
    }

    final arrive = progressBetween(appear, 0.1 + slot * 0.1, 0.6 + slot * 0.1);
    final rise = Curves.easeOutCubic.transform(arrive);

    return Positioned(
      left: (box.maxWidth - width) / 2 + dx,
      top: box.maxHeight - height - depth * _step + 80 * (1 - rise),
      child: Opacity(
        opacity: progressBetween(arrive, 0, 0.5),
        child: Transform(
          alignment: Alignment.bottomCenter,
          transform: Matrix4.identity()
            ..rotateZ(depth * 0.035 + spin)
            ..scaleByDouble(1 - depth * 0.05, 1 - depth * 0.05, 1, 1),
          child: _PromptCard(
            prompt: prompt,
            width: width,
            height: height,
            typed: typed,
            tags: tags,
            caret: caret,
          ),
        ),
      ),
    );
  }
}

class _PromptCard extends StatelessWidget {
  const _PromptCard({
    required this.prompt,
    required this.width,
    required this.height,
    required this.typed,
    required this.tags,
    required this.caret,
  });

  final _Prompt prompt;
  final double width;
  final double height;

  /// How much of the question is written so far, 0..1.
  final double typed;

  /// How far the tags have popped in, 0..1.
  final double tags;
  final bool caret;

  @override
  Widget build(BuildContext context) {
    final question = prompt.question;
    final shown = question.substring(0, (question.length * typed).round());
    return Container(
      width: width,
      height: height,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: prompt.color,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(
          color: AppColors.ink.withValues(alpha: 0.08),
          width: 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.ink,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  prompt.minutes,
                  style: jakarta(
                    size: 10,
                    weight: FontWeight.w800,
                    color: Colors.white,
                    letterSpacing: 0.8,
                  ),
                ),
              ),
              const Spacer(),
              Icon(
                Icons.edit_note_rounded,
                size: 22,
                color: AppColors.ink.withValues(alpha: 0.35),
              ),
            ],
          ),
          const Spacer(),
          SizedBox(
            height: 44,
            child: Align(
              alignment: Alignment.topLeft,
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(text: shown),
                    TextSpan(
                      text: '|',
                      style: TextStyle(
                        color: caret ? AppColors.primary : Colors.transparent,
                      ),
                    ),
                  ],
                ),
                maxLines: 2,
                overflow: TextOverflow.clip,
                style: jakarta(
                  size: 17,
                  weight: FontWeight.w800,
                  color: AppColors.ink,
                  height: 1.25,
                  letterSpacing: -0.2,
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 26,
            child: Row(
              children: [
                for (var i = 0; i < prompt.tags.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Transform.scale(
                      scale: Motion.springCurve.transform(
                        progressBetween(tags, i * 0.35, 0.65 + i * 0.35),
                      ),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.ink.withValues(alpha: 0.07),
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: Text(
                          prompt.tags[i],
                          style: jakarta(
                            size: 11.5,
                            weight: FontWeight.w700,
                            color: AppColors.ink.withValues(alpha: 0.75),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Page three: a week of check-ins builds itself. Bars spring up one by
/// one, a face lands on each, the streak counts up, and then the bars keep
/// swaying like a slow wave.
class InsightsScene extends StatefulWidget {
  const InsightsScene({
    super.key,
    required this.appear,
    required this.active,
    required this.faceSize,
  });

  final Animation<double> appear;
  final bool active;
  final double faceSize;

  @override
  State<InsightsScene> createState() => _InsightsSceneState();
}

class _InsightsSceneState extends State<InsightsScene>
    with SingleTickerProviderStateMixin {
  static const _week = [
    (mood: MoodType.okay, height: 0.5, day: 'M'),
    (mood: MoodType.good, height: 0.72, day: 'T'),
    (mood: MoodType.sad, height: 0.3, day: 'W'),
    (mood: MoodType.calm, height: 0.62, day: 'T'),
    (mood: MoodType.good, height: 0.8, day: 'F'),
    (mood: MoodType.great, height: 0.92, day: 'S'),
    (mood: MoodType.great, height: 0.86, day: 'S'),
  ];

  /// Seconds, for the sway.
  late final AnimationController _clock;

  @override
  void initState() {
    super.initState();
    _clock = AnimationController(
      vsync: this,
      upperBound: 3600,
      duration: const Duration(hours: 1),
      animationBehavior: AnimationBehavior.preserve,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(InsightsScene oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final run = widget.active && !context.reduceMotion;
    if (run && !_clock.isAnimating) {
      _clock.repeat();
    } else if (!run && _clock.isAnimating) {
      _clock.stop();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final cardWidth = math.min(box.maxWidth, 340.0);
        final cardHeight = (box.maxHeight * 0.76).clamp(150.0, 236.0);
        final face = widget.faceSize * 0.56;

        return AnimatedBuilder(
          animation: Listenable.merge([widget.appear, _clock]),
          builder: (context, _) {
            final appear = widget.appear.value;
            final cardUp = Curves.easeOutCubic.transform(
              progressBetween(appear, 0, 0.45),
            );
            final faceUp = Motion.springCurve.transform(
              progressBetween(appear, 0.3, 0.85),
            );
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: (box.maxWidth - cardWidth) / 2 + 16,
                  top:
                      box.maxHeight -
                      cardHeight -
                      face * 0.62 +
                      face * 0.7 * (1 - faceUp),
                  child: Opacity(
                    opacity: progressBetween(appear, 0.3, 0.45),
                    child: MoodFace(
                      mood: MoodType.great,
                      size: face,
                      onDark: false,
                    ),
                  ),
                ),
                Positioned(
                  left: (box.maxWidth - cardWidth) / 2,
                  top: box.maxHeight - cardHeight + 60 * (1 - cardUp),
                  width: cardWidth,
                  height: cardHeight,
                  child: Opacity(
                    opacity: progressBetween(appear, 0, 0.25),
                    child: _weekCard(appear),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _weekCard(double appear) {
    final days = (_week.length * progressBetween(appear, 0.45, 0.95)).round();
    final time = _clock.value;
    // The sway fades in once everything has landed.
    final sway = progressBetween(appear, 0.9, 1);
    final label = jakarta(
      size: 10.5,
      weight: FontWeight.w700,
      color: AppColors.ink.withValues(alpha: 0.45),
      letterSpacing: 1,
    );

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
        border: Border.all(
          color: AppColors.ink.withValues(alpha: 0.08),
          width: 1.5,
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Text('THIS WEEK', style: label),
              const Spacer(),
              Transform(
                alignment: Alignment.bottomCenter,
                transform: Matrix4.identity()
                  ..scaleByDouble(1, 1 + 0.1 * sway * math.sin(time * 9), 1, 1),
                child: const Icon(
                  Icons.local_fire_department_rounded,
                  size: 16,
                  color: AppColors.badge,
                ),
              ),
              const SizedBox(width: 3),
              Text(
                days == 1 ? '1 day' : '$days days',
                style: jakarta(
                  size: 12,
                  weight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Expanded(
            child: LayoutBuilder(
              builder: (context, chart) {
                final faceSize = (chart.maxWidth / _week.length - 8).clamp(
                  14.0,
                  26.0,
                );
                final tallest = math.max(0.0, chart.maxHeight - faceSize - 5);
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (var i = 0; i < _week.length; i++)
                      Expanded(
                        child: _bar(
                          index: i,
                          appear: appear,
                          wave: sway * 0.04 * math.sin(time * 2.2 - i * 0.7),
                          faceSize: faceSize,
                          tallest: tallest,
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final day in _week)
                Expanded(
                  child: Center(child: Text(day.day, style: label)),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _bar({
    required int index,
    required double appear,
    required double wave,
    required double faceSize,
    required double tallest,
  }) {
    final day = _week[index];
    final start = 0.15 + index * 0.04;
    final grow = Motion.springCurve.transform(
      progressBetween(appear, start, start + 0.4),
    );
    final land = Motion.springCurve.transform(
      progressBetween(appear, start + 0.25, start + 0.55),
    );
    final height = (tallest * day.height * grow * (1 + wave)).clamp(
      0.0,
      tallest,
    );
    return Column(
      mainAxisAlignment: MainAxisAlignment.end,
      children: [
        Transform.scale(
          scale: land,
          alignment: Alignment.bottomCenter,
          child: StaticMoodFace(
            mood: day.mood,
            size: faceSize,
            simple: true,
            onDark: false,
          ),
        ),
        const SizedBox(height: 3),
        Container(
          width: faceSize,
          height: height,
          decoration: BoxDecoration(
            color: day.mood.color,
            borderRadius: BorderRadius.circular(8),
          ),
        ),
      ],
    );
  }
}

/// Page four: a character that watches the name being typed and cheers
/// when the reminder goes on.
class SetupScene extends StatelessWidget {
  const SetupScene({
    super.key,
    required this.appear,
    required this.faceSize,
    required this.look,
    required this.cheer,
  });

  final Animation<double> appear;
  final double faceSize;

  /// Where the character looks. Down, while the name field has focus.
  final ValueListenable<Offset> look;
  final Animation<double> cheer;

  static const mood = MoodType.good;

  @override
  Widget build(BuildContext context) {
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: EnterOn(
            animation: appear,
            from: 0.3,
            to: 0.85,
            offset: Offset.zero,
            scale: 0.6,
            spring: true,
            child: MoodDoodles(
              mood: mood,
              colors: _doodleColors(mood),
              scale: 1.25,
              count: 9,
            ),
          ),
        ),
        Positioned.fill(
          child: BurstLines(
            animation: appear.drive(
              CurveTween(curve: const Interval(0.25, 0.8)),
            ),
            colors: [Colors.white, mood.color],
            from: 0.5,
            to: 0.96,
          ),
        ),
        EnterOn(
          animation: appear,
          to: 0.6,
          offset: const Offset(0, 24),
          scale: 0.5,
          spring: true,
          child: AnimatedBuilder(
            animation: cheer,
            // A small hop while it cheers.
            builder: (context, child) => Transform.translate(
              offset: Offset(0, -faceSize * 0.12 * cheer.value),
              child: child,
            ),
            child: MoodFace(
              mood: mood,
              size: faceSize,
              look: look,
              cheer: cheer,
              onDark: false,
            ),
          ),
        ),
      ],
    );
  }
}
