import 'dart:math' as math;
import 'dart:ui';

import 'package:confetti/confetti.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../core/dates.dart';
import '../../core/face/mood_face.dart';
import '../../core/haptics.dart';
import '../../core/motion.dart';
import '../../core/widgets/bits.dart';
import '../../core/widgets/doodles.dart';
import '../../core/widgets/entrance.dart';
import '../../data/catalog.dart';
import '../../data/models/mood_entry.dart';
import '../../data/models/mood_type.dart';
import '../../data/providers.dart';
import 'checkin_launch.dart';
import 'checkin_sheet.dart';

/// The signature screen: a big face on its mood colour. Swipe the face to
/// change mood, drag the sheet up for details, save to celebrate.
class CheckinScreen extends ConsumerStatefulWidget {
  const CheckinScreen({super.key, this.launch = const CheckinLaunch()});

  final CheckinLaunch launch;

  /// The mood the screen opens on. Its colour is coral, the spec's check-in
  /// background, and it sits in the middle of the swipe order.
  static const initialMood = MoodType.okay;

  @override
  ConsumerState<CheckinScreen> createState() => _CheckinScreenState();
}

class _CheckinScreenState extends ConsumerState<CheckinScreen>
    with TickerProviderStateMixin {
  MoodType _mood = CheckinScreen.initialMood;
  int _energy = 3;
  final _activities = <String>{};
  final _people = <String>{};

  /// Background colour morph, 0..1 from [_bgFrom] to [_bgTo].
  late final AnimationController _bg;
  Color _bgFrom = CheckinScreen.initialMood.color;
  Color _bgTo = CheckinScreen.initialMood.color;

  /// Sheet position: 0 collapsed, 1 open. Unbounded so the spring can
  /// overshoot and the drag can rubber-band.
  late final AnimationController _sheet;
  double _sheetRaw = 0;
  bool _sheetOpen = false;

  /// Sideways offset of the face while it is being swiped, in pixels.
  late final AnimationController _faceX;
  double _dragDx = 0;
  final _look = ValueNotifier(Offset.zero);

  /// Plays once on every mood change: a ring rippling out from the face.
  late final AnimationController _pulse;

  /// Timeline of the save celebration.
  late final AnimationController _celebrate;
  late final Animation<double> _cheer;
  late final ConfettiController _confetti;

  bool _saving = false;
  MoodEntry? _saved;
  int _streakShown = 0;
  int _streakAfter = 0;
  bool _confettiFired = false;
  bool _left = false;

  static const _sheetBleed = 220.0;
  static const _topBarHeight = 56.0;
  static const _questionHeight = 104.0;
  static const _labelHeight = 72.0;

  @override
  void initState() {
    super.initState();
    _bg = AnimationController.unbounded(vsync: this, value: 1);
    _sheet = AnimationController.unbounded(vsync: this);
    _faceX = AnimationController.unbounded(vsync: this)
      ..addListener(() {
        // The eyes lead the way while the face is dragged.
        _look.value = Offset((_faceX.value / 56).clamp(-1.0, 1.0), 0);
      });
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _celebrate = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 3200),
      // Keep real time even with reduce-motion on, so the result stays
      // readable; the bouncy parts are skipped separately.
      animationBehavior: AnimationBehavior.preserve,
    )..addListener(_onCelebrateTick);
    _cheer = CurvedAnimation(
      parent: _celebrate,
      curve: const Interval(0.03, 0.14, curve: Curves.easeOut),
    );
    _confetti = ConfettiController(duration: const Duration(milliseconds: 450));
  }

  @override
  void dispose() {
    _bg.dispose();
    _sheet.dispose();
    _faceX.dispose();
    _pulse.dispose();
    _celebrate.dispose();
    _confetti.dispose();
    _look.dispose();
    super.dispose();
  }

  Color get _background =>
      Color.lerp(_bgFrom, _bgTo, _bg.value.clamp(0.0, 1.0))!;

  // ── Mood ────────────────────────────────────────────────────────────────

  void _setMood(MoodType mood) {
    if (mood == _mood || _saved != null) return;
    Haptics.selection();
    _bgFrom = _background;
    _bgTo = mood.color;
    if (context.reduceMotion) {
      _bg.value = 1;
    } else {
      // Same spring, started on the same frame as the face morph, so the
      // colour and the expression change together.
      _bg.value = 0;
      _bg.springTo(1);
      _pulse.forward(from: 0);
    }
    setState(() => _mood = mood);
  }

  void _onFaceDragStart(DragStartDetails details) {
    _faceX.stop();
    _dragDx = _faceX.value / 0.55;
  }

  void _onFaceDragUpdate(DragUpdateDetails details) {
    _dragDx += details.primaryDelta ?? 0;
    _faceX.value = _dragDx * 0.55;
  }

  void _onFaceDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    final far = _dragDx.abs() > 48;
    if (far || velocity.abs() > 420) {
      final towardsLeft = (far ? _dragDx : velocity) < 0;
      _setMood(towardsLeft ? _mood.next : _mood.previous);
    }
    _dragDx = 0;
    if (context.reduceMotion) {
      _faceX.value = 0;
    } else {
      _faceX.springTo(0, velocity: velocity * 0.55);
    }
  }

  // ── Sheet ───────────────────────────────────────────────────────────────

  double _banded(double raw, double travel) {
    if (raw > 1) return 1 + rubberBand((raw - 1) * travel, travel) / travel;
    if (raw < 0) return -rubberBand(-raw * travel, travel) / travel;
    return raw;
  }

  void _onSheetDragStart(DragStartDetails details) {
    _sheet.stop();
    _sheetRaw = _sheet.value;
  }

  void _onSheetDragUpdate(DragUpdateDetails details, double travel) {
    _sheetRaw -= (details.primaryDelta ?? 0) / travel;
    _sheet.value = _banded(_sheetRaw, travel);
  }

  void _onSheetDragEnd(DragEndDetails details, double travel) {
    final velocity = details.primaryVelocity ?? 0;
    // A flick decides by direction; a slow release by the halfway point.
    final open = velocity.abs() > 600 ? velocity < 0 : _sheet.value > 0.5;
    _snapSheet(open ? 1 : 0, velocity: -velocity / travel);
  }

  void _snapSheet(double target, {double velocity = 0}) {
    final open = target >= 1;
    if (open != _sheetOpen) setState(() => _sheetOpen = open);
    if (context.reduceMotion) {
      _sheet.animateTo(target, duration: Motion.micro);
    } else {
      _sheet.springTo(target, velocity: velocity);
    }
  }

  // ── Save ────────────────────────────────────────────────────────────────

  Future<void> _save() async {
    if (_saving || _saved != null) return;
    setState(() => _saving = true);

    final launch = widget.launch;
    final now = ref.read(clockProvider)();
    final entry = MoodEntry(
      id: MoodEntry.newId(now),
      createdAt: now,
      mood: _mood,
      energy: _energy,
      activities: _activities.toList()..sort(),
      people: _people.toList()..sort(),
      tags: launch.draftTags,
      note: launch.draftNote,
      reflectionPromptId: launch.promptId,
    );
    final before = ref.read(streakProvider);
    await ref.read(entriesProvider.notifier).save(entry);
    if (!mounted) return;

    Haptics.medium();
    setState(() {
      _saving = false;
      _saved = entry;
      _streakShown = before;
      _streakAfter = ref.read(streakProvider);
    });
    // Drop the sheet off the bottom and let the face take the stage.
    _snapSheet(-0.6);
    _celebrate.forward().whenCompleteOrCancel(_leave);
  }

  void _onCelebrateTick() {
    final t = _celebrate.value;
    if (!_confettiFired && t >= 0.09) {
      _confettiFired = true;
      if (!context.reduceMotion) _confetti.play();
    }
    if (_streakShown != _streakAfter && t >= 0.3) {
      // Changing the number makes FlipNumber flip up to the new streak.
      setState(() => _streakShown = _streakAfter);
    }
  }

  /// After the celebration: on to the reflection, unless this check-in was
  /// itself the last step of one.
  void _leave() {
    final entry = _saved;
    if (!mounted || _left || entry == null) return;
    _left = true;
    if (widget.launch.draftNote != null) {
      context.canPop() ? context.pop() : context.go(Routes.home);
    } else {
      context.pushReplacement(
        Routes.reflection(checkinPromptId, entryId: entry.id),
        extra: entry.mood,
      );
    }
  }

  // ── Build ───────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final size = media.size;
    final topInset = media.padding.top;
    final bottomInset = media.padding.bottom;

    final peek = CheckinSheet.peekHeight + bottomInset;
    final expanded = math.min(
      (size.height * 0.6).clamp(380.0, 560.0) + bottomInset,
      size.height - topInset - 150,
    );
    final travel = math.max(expanded - peek, 1.0);

    // The face lives in the band between the top bar and the question; when
    // the sheet opens it moves into the smaller band above the sheet.
    final faceTop = topInset + _topBarHeight;
    final bandClosed = size.height - peek - _questionHeight - faceTop;
    final bandOpen = size.height - expanded - faceTop;
    final faceSize = math
        .min(size.width * 0.64, bandClosed - _labelHeight - 8)
        .clamp(110.0, 300.0);
    final blockHeight = faceSize + _labelHeight;
    final openScale = ((bandOpen - 8) / blockHeight).clamp(0.3, 1.0);
    final saved = _saved != null;

    return PopScope(
      // Back closes an open sheet first.
      canPop: !_sheetOpen || saved,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _snapSheet(0);
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: Colors.transparent,
          // The dark sheet sits behind Android's navigation buttons until
          // the check-in is saved; after that it is the mood colour.
          systemNavigationBarContrastEnforced: false,
          systemNavigationBarIconBrightness: saved
              ? Brightness.dark
              : Brightness.light,
        ),
        child: Scaffold(
          resizeToAvoidBottomInset: false,
          body: Stack(
            children: [
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: _bg,
                  builder: (context, _) => ColoredBox(color: _background),
                ),
              ),

              // Face, mood name and swipe hints.
              Positioned(
                top: faceTop,
                left: 0,
                right: 0,
                height: bandClosed,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onHorizontalDragStart: saved ? null : _onFaceDragStart,
                  onHorizontalDragUpdate: saved ? null : _onFaceDragUpdate,
                  onHorizontalDragEnd: saved ? null : _onFaceDragEnd,
                  // The whole group moves up and shrinks as the sheet opens.
                  child: AnimatedBuilder(
                    animation: _sheet,
                    builder: (context, child) {
                      final t = _sheet.value.clamp(0.0, 1.0);
                      return Transform.translate(
                        offset: Offset(0, -(bandClosed - bandOpen) / 2 * t),
                        child: Transform.scale(
                          scale: lerpDouble(1, openScale, t),
                          child: child,
                        ),
                      );
                    },
                    child: Stack(
                      alignment: Alignment.center,
                      clipBehavior: Clip.none,
                      children: [
                        // Motion graphics behind the face, centred on it
                        // (the face sits above the middle of the block,
                        // because the mood name is underneath).
                        Transform.translate(
                          offset: const Offset(0, -_labelHeight / 2),
                          child: SizedBox(
                            width: double.infinity,
                            height: faceSize * 1.6,
                            child: Stack(
                              alignment: Alignment.center,
                              clipBehavior: Clip.none,
                              children: [
                                // Shapes for the current mood. They slide
                                // against the face while it is dragged.
                                Positioned.fill(
                                  child: MoodDoodles(
                                    mood: _mood,
                                    shift: _faceX,
                                    colors: [
                                      Colors.white.withValues(alpha: 0.62),
                                      AppColors.ink.withValues(alpha: 0.16),
                                      Colors.white.withValues(alpha: 0.36),
                                    ],
                                  ),
                                ),
                                // A ring ripples out on every mood change.
                                SizedBox.square(
                                  dimension: faceSize * 1.75,
                                  child: PulseRing(
                                    animation: _pulse,
                                    color: Colors.white.withValues(alpha: 0.7),
                                  ),
                                ),
                                // Lines shoot out as the face takes off.
                                if (saved && !context.reduceMotion)
                                  SizedBox.square(
                                    dimension: faceSize * 2,
                                    child: BurstLines(
                                      animation: _celebrate.drive(
                                        CurveTween(
                                          curve: const Interval(0.07, 0.24),
                                        ),
                                      ),
                                      colors: const [
                                        Colors.white,
                                        AppColors.ink,
                                      ],
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                        // The face itself follows the drag and does the
                        // save jump; the graphics behind it stay put.
                        AnimatedBuilder(
                          animation: Listenable.merge([_faceX, _celebrate]),
                          builder: (context, child) {
                            final jump = _Jump.at(
                              context.reduceMotion ? 0 : _celebrate.value,
                            );
                            return Transform.translate(
                              offset: Offset(_faceX.value, jump.dy),
                              child: Transform.scale(
                                scaleX: jump.scaleX,
                                scaleY: jump.scaleY,
                                alignment: const Alignment(0, 0.4),
                                child: child,
                              ),
                            );
                          },
                          child: SizedBox(
                            height: blockHeight,
                            child: Column(
                              children: [
                                MoodFace(
                                  mood: _mood,
                                  size: faceSize,
                                  tone: FaceTone.tint,
                                  onDark: false,
                                  look: _look,
                                  cheer: _cheer,
                                ),
                                SizedBox(
                                  height: _labelHeight,
                                  child: _fadeOutOnSave(
                                    _MoodLabel(mood: _mood),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ).entranceScale(context, from: 0.86, delay: Motion.micro),
              ),

              // Arrows at the sides: a hint that the face can be swiped,
              // and a way to change mood without swiping.
              for (final forward in const [false, true])
                Positioned(
                  top: faceTop + (bandClosed - _labelHeight) / 2 - 22,
                  left: forward ? null : AppSpace.sm,
                  right: forward ? AppSpace.sm : null,
                  child: AnimatedBuilder(
                    animation: _sheet,
                    builder: (context, child) => Opacity(
                      opacity: (1 - _sheet.value * 2.5).clamp(0.0, 1.0),
                      child: child,
                    ),
                    child: _fadeOutOnSave(
                      RoundIconButton(
                        icon: forward
                            ? Icons.chevron_right_rounded
                            : Icons.chevron_left_rounded,
                        label: forward ? 'Next mood' : 'Previous mood',
                        background: AppColors.ink.withValues(alpha: 0.08),
                        foreground: AppColors.ink,
                        onTap: saved || _sheetOpen
                            ? null
                            : () => _setMood(
                                forward ? _mood.next : _mood.previous,
                              ),
                      ),
                    ),
                  ),
                ),

              // "What are you feeling today?"
              Positioned(
                left: AppSpace.lg,
                right: AppSpace.lg,
                top: size.height - peek - _questionHeight,
                height: _questionHeight,
                child: IgnorePointer(
                  child: AnimatedBuilder(
                    animation: _sheet,
                    builder: (context, child) {
                      final t = _sheet.value.clamp(0.0, 1.0);
                      return Opacity(
                        opacity: (1 - t * 2.4).clamp(0.0, 1.0),
                        child: Transform.translate(
                          offset: Offset(0, -28 * t),
                          child: child,
                        ),
                      );
                    },
                    child: _fadeOutOnSave(
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'What are you\nfeeling today?',
                          style: jakarta(
                            size: 30,
                            weight: FontWeight.w800,
                            color: AppColors.ink,
                            height: 1.12,
                            letterSpacing: -0.5,
                          ),
                        ).entrance(context, delay: Motion.standard),
                      ),
                    ),
                  ),
                ),
              ),

              // Top bar.
              Positioned(
                top: topInset,
                left: AppSpace.md,
                right: AppSpace.md,
                height: _topBarHeight,
                child: Row(
                  children: [
                    RoundIconButton(
                      icon: Icons.close_rounded,
                      label: 'Close',
                      background: AppColors.ink.withValues(alpha: 0.1),
                      foreground: AppColors.ink,
                      onTap: () => context.canPop()
                          ? context.pop()
                          : context.go(Routes.home),
                    ),
                    Expanded(
                      child: Text(
                        formatDayShort(ref.watch(clockProvider)()),
                        textAlign: TextAlign.center,
                        style: jakarta(
                          size: 14,
                          weight: FontWeight.w700,
                          color: AppColors.ink.withValues(alpha: 0.7),
                        ),
                      ),
                    ),
                    const SizedBox(width: 44),
                  ],
                ),
              ),

              // The sheet. It is laid out once at its open position and
              // only translated while it moves, so dragging never triggers
              // layout.
              Positioned(
                left: 0,
                right: 0,
                bottom: -_sheetBleed,
                height: expanded + _sheetBleed,
                child:
                    AnimatedBuilder(
                      animation: _sheet,
                      builder: (context, child) => Transform.translate(
                        offset: Offset(0, (1 - _sheet.value) * travel),
                        child: child,
                      ),
                      child: GestureDetector(
                        onVerticalDragStart: _onSheetDragStart,
                        onVerticalDragUpdate: (d) =>
                            _onSheetDragUpdate(d, travel),
                        onVerticalDragEnd: (d) => _onSheetDragEnd(d, travel),
                        child: RepaintBoundary(
                          child: CheckinSheet(
                            progress: _sheet,
                            bottomInset: bottomInset,
                            bleed: _sheetBleed,
                            saving: _saving,
                            selection: CheckinSelection(
                              mood: _mood,
                              energy: _energy,
                              activities: _activities,
                              people: _people,
                            ),
                            onHeaderTap: () => _snapSheet(_sheetOpen ? 0 : 1),
                            onMood: _setMood,
                            onEnergy: (level) {
                              Haptics.selection();
                              setState(() => _energy = level);
                            },
                            onActivity: (label) {
                              Haptics.selection();
                              setState(() => _toggle(_activities, label));
                            },
                            onPerson: (label) {
                              Haptics.selection();
                              setState(() => _toggle(_people, label));
                            },
                            onSave: _save,
                          ),
                        ),
                      ),
                    ).entrance(
                      context,
                      from: const Offset(0, 120),
                      delay: Motion.micro,
                    ),
              ),

              if (saved) ...[
                Positioned(
                  left: AppSpace.lg,
                  right: AppSpace.lg,
                  bottom: bottomInset + AppSpace.lg,
                  child: _SavedPanel(
                    timeline: _celebrate,
                    mood: _mood,
                    streak: _streakShown,
                    onContinue: _leave,
                  ),
                ),
                Positioned(
                  top: faceTop + bandClosed * 0.42,
                  left: 0,
                  right: 0,
                  child: IgnorePointer(
                    child: Align(
                      child: ConfettiWidget(
                        confettiController: _confetti,
                        blastDirectionality: BlastDirectionality.explosive,
                        // The package skips emission on slow frames by
                        // default; a celebration with no confetti is worse
                        // than one dropped frame.
                        pauseEmissionOnLowFrameRate: false,
                        emissionFrequency: 0.5,
                        numberOfParticles: 12,
                        minBlastForce: 10,
                        maxBlastForce: 34,
                        gravity: 0.3,
                        minimumSize: const Size(8, 5),
                        maximumSize: const Size(15, 9),
                        colors: [
                          for (final mood in MoodType.values) mood.color,
                          AppColors.sun,
                          Colors.white,
                          AppColors.ink,
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  void _toggle(Set<String> set, String value) {
    if (!set.remove(value)) set.add(value);
  }

  /// Fades [child] out as the celebration starts.
  Widget _fadeOutOnSave(Widget child) {
    return FadeTransition(
      opacity: _celebrate.drive(
        Tween<double>(
          begin: 1,
          end: 0,
        ).chain(CurveTween(curve: const Interval(0, 0.06))),
      ),
      child: child,
    );
  }
}

/// The save jump: crouch, leap, land with a squash, one small hop.
class _Jump {
  const _Jump(this.dy, this.scaleX, this.scaleY);

  final double dy;
  final double scaleX;
  final double scaleY;

  static const _rest = _Jump(0, 1, 1);

  /// [timeline] is the whole celebration, 0..1; the jump uses its first
  /// part.
  static _Jump at(double timeline) {
    const start = 0.03;
    const end = 0.4;
    if (timeline <= start || timeline >= end) return _rest;
    final t = (timeline - start) / (end - start);

    // Crouch before take-off.
    if (t < 0.14) {
      final k = math.sin(t / 0.14 * math.pi);
      return _Jump(0, 1 + 0.10 * k, 1 - 0.14 * k);
    }
    // Big leap, stretched tall in the air.
    if (t < 0.6) {
      final k = (t - 0.14) / 0.46;
      final arc = 4 * k * (1 - k);
      return _Jump(-96 * arc, 1 - 0.05 * arc, 1 + 0.08 * arc);
    }
    // Landing squash.
    if (t < 0.72) {
      final k = math.sin((t - 0.6) / 0.12 * math.pi);
      return _Jump(0, 1 + 0.09 * k, 1 - 0.12 * k);
    }
    // A small second hop.
    final k = (t - 0.72) / 0.28;
    final arc = 4 * k * (1 - k);
    return _Jump(-26 * arc, 1, 1 + 0.03 * arc);
  }
}

class _MoodLabel extends StatelessWidget {
  const _MoodLabel({required this.mood});

  final MoodType mood;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        AnimatedSwitcher(
          duration: Motion.standard,
          switchInCurve: Motion.curve,
          switchOutCurve: Motion.curve,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween(
                begin: const Offset(0, 0.5),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          ),
          child: Text(
            mood.label,
            key: ValueKey(mood),
            style: jakarta(
              size: 22,
              weight: FontWeight.w800,
              color: AppColors.ink,
              letterSpacing: -0.2,
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final other in MoodType.values)
              AnimatedContainer(
                duration: Motion.standard,
                curve: Motion.curve,
                width: other == mood ? 18 : 6,
                height: 6,
                margin: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  color: AppColors.ink.withValues(
                    alpha: other == mood ? 1 : 0.22,
                  ),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// Shown after saving: the confirmation, the streak and a way onwards.
class _SavedPanel extends StatelessWidget {
  const _SavedPanel({
    required this.timeline,
    required this.mood,
    required this.streak,
    required this.onContinue,
  });

  final Animation<double> timeline;
  final MoodType mood;
  final int streak;
  final VoidCallback onContinue;

  Widget _reveal(double from, Widget child) {
    final interval = CurveTween(
      curve: Interval(from, from + 0.12, curve: Motion.curve),
    );
    return FadeTransition(
      opacity: timeline.drive(interval),
      child: SlideTransition(
        position: timeline.drive(
          Tween(begin: const Offset(0, 0.35), end: Offset.zero).chain(interval),
        ),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        _reveal(
          0.1,
          Text(
            'Check-in saved',
            style: jakarta(
              size: 30,
              weight: FontWeight.w800,
              color: AppColors.ink,
              letterSpacing: -0.5,
            ),
          ),
        ),
        const SizedBox(height: 6),
        _reveal(
          0.14,
          Text(
            'Feeling ${mood.label.toLowerCase()}. Thanks for showing up.',
            style: jakarta(
              size: 15,
              weight: FontWeight.w600,
              color: AppColors.ink.withValues(alpha: 0.72),
            ),
          ),
        ),
        const SizedBox(height: AppSpace.md),
        _reveal(
          0.18,
          Container(
            padding: const EdgeInsets.fromLTRB(14, 10, 18, 10),
            decoration: BoxDecoration(
              color: AppColors.ink,
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.local_fire_department_rounded,
                  color: AppColors.sun,
                  size: 22,
                ),
                const SizedBox(width: 8),
                FlipNumber(
                  value: streak,
                  style: jakarta(
                    size: 20,
                    weight: FontWeight.w800,
                    color: AppColors.sun,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  'day streak',
                  style: jakarta(
                    size: 14,
                    weight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: AppSpace.lg),
        _reveal(
          0.24,
          PillButton(
            label: 'Continue',
            icon: Icons.arrow_forward_rounded,
            background: AppColors.ink,
            onTap: onContinue,
          ),
        ),
      ],
    );
  }
}
