import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../core/dates.dart';
import '../../core/haptics.dart';
import '../../core/motion.dart';
import '../../core/widgets/entrance.dart';
import '../../core/widgets/pressable_scale.dart';
import '../../data/models/mood_type.dart';
import '../../data/providers.dart';
import 'onboarding_scenes.dart';

/// The welcome pages. They are shown at every launch, after the splash,
/// not only the first time: three pages that each act out one thing the
/// app does, and a last one holding the name and the daily reminder, filled
/// in with whatever was saved before. "Skip" goes straight to Home.
///
/// Everything moves: each page plays its scene and its text when it comes
/// into view, the layers slide at different speeds while swiping, the
/// background colour blends from page to page and a soft shape behind the
/// scene flows from one spot to the next.
class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key, this.active = true});

  /// False while something (the splash) still covers the screen. The
  /// entrances wait for it to turn true.
  final bool active;

  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen>
    with TickerProviderStateMixin {
  static const _pageCount = 4;
  static const _last = _pageCount - 1;

  final _pages = PageController();
  final _cycleMood = ValueNotifier(MoodType.great);
  final _look = ValueNotifier(Offset.zero);
  final _nameFocus = FocusNode();
  final _ctaKey = GlobalKey();
  final _skipKey = GlobalKey();

  /// One per page, on its scene, so the shape in the background can sit
  /// exactly behind it.
  final _sceneKeys = [for (var i = 0; i < _pageCount; i++) GlobalKey()];

  late final TextEditingController _name;

  /// One per page, played from the start each time the page comes into
  /// view. Its scene and text take their cues from it.
  late final List<AnimationController> _appear;

  /// Brings in the parts that stay put: dots, Skip, the button, the shape
  /// in the background.
  late final AnimationController _chrome;

  /// Blends page one's colour when its character changes mood.
  late final AnimationController _wash;

  /// Seconds, for the background shape's slow wobble.
  late final AnimationController _drift;
  late final AnimationController _cheer;

  /// The way out: Home's colour floods the screen from the button.
  late final AnimationController _leave;

  Color _washFrom = MoodType.great.wash;
  Color _washTo = MoodType.great.wash;
  Offset _leaveFrom = Offset.zero;
  int _page = 0;
  late bool _reminder;
  late int _minutes;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final settings = ref.read(settingsProvider);
    _name = TextEditingController(text: settings.name);
    _reminder = settings.reminderEnabled;
    _minutes = settings.reminderMinutes;

    _appear = [
      for (var i = 0; i < _pageCount; i++)
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 1100),
        ),
    ];
    _chrome = AnimationController(vsync: this, duration: Motion.hero);
    _wash = AnimationController(vsync: this, duration: Motion.page, value: 1);
    _drift = AnimationController(
      vsync: this,
      upperBound: 3600,
      duration: const Duration(hours: 1),
      animationBehavior: AnimationBehavior.preserve,
    );
    _cheer = AnimationController(
      vsync: this,
      duration: Motion.standard,
      reverseDuration: Motion.hero,
    );
    _leave = AnimationController(vsync: this, duration: Motion.page);

    _pages.addListener(_onScroll);
    _cycleMood.addListener(_onCycleMood);
    _nameFocus.addListener(_onFocus);
    if (widget.active) _enter();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncDrift();
  }

  @override
  void didUpdateWidget(OnboardingScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      _enter();
      _syncDrift();
    }
  }

  void _enter() {
    _chrome.forward();
    _appear[_page].forward();
  }

  void _syncDrift() {
    final run = widget.active && !context.reduceMotion;
    if (run && !_drift.isAnimating) {
      _drift.repeat();
    } else if (!run && _drift.isAnimating) {
      _drift.stop();
    }
  }

  /// Plays a page's entrance as soon as it starts to slide into view, and
  /// rewinds it once it is fully off screen so it plays again next time.
  void _onScroll() {
    if (!widget.active) return;
    final position = _position;
    for (var i = 0; i < _pageCount; i++) {
      final distance = (position - i).abs();
      final appear = _appear[i];
      if (distance >= 1) {
        if (appear.value != 0) appear.value = 0;
      } else if (distance < 0.98 && appear.isDismissed) {
        appear.forward();
      }
    }
  }

  void _onCycleMood() {
    _washFrom = _pageOneColor;
    _washTo = _cycleMood.value.wash;
    _wash.forward(from: 0);
  }

  void _onFocus() {
    // The character looks down at the name while it is being typed.
    _look.value = _nameFocus.hasFocus ? const Offset(0, 0.9) : Offset.zero;
  }

  @override
  void dispose() {
    _pages.dispose();
    _cycleMood.dispose();
    _look.dispose();
    _nameFocus.dispose();
    _name.dispose();
    for (final appear in _appear) {
      appear.dispose();
    }
    _chrome.dispose();
    _wash.dispose();
    _drift.dispose();
    _cheer.dispose();
    _leave.dispose();
    super.dispose();
  }

  double get _position => _pages.hasClients && _pages.position.haveDimensions
      ? (_pages.page ?? 0)
      : 0;

  Color get _pageOneColor =>
      Color.lerp(_washFrom, _washTo, Motion.curve.transform(_wash.value))!;

  /// The pages always sit on a pastel, so text is ink in both light and
  /// dark mode.
  Color get _background {
    final colors = [
      _pageOneColor,
      MoodType.calm.wash,
      MoodType.anxious.wash,
      SetupScene.mood.wash,
    ];
    final position = _position.clamp(0.0, _last.toDouble());
    final from = position.floor();
    final to = position.ceil();
    return Color.lerp(colors[from], colors[to], position - from)!;
  }

  void _goTo(int page) {
    FocusScope.of(context).unfocus();
    if (context.reduceMotion) {
      _pages.jumpToPage(page);
    } else {
      _pages.animateToPage(page, duration: Motion.page, curve: Motion.curve);
    }
  }

  void _next() {
    if (_busy) return;
    Haptics.selection();
    if (_page == _last) {
      // Straight into today's check-in, unless there already is one.
      _finish(from: _ctaKey, openCheckin: ref.read(todayEntryProvider) == null);
    } else {
      _goTo(_page + 1);
    }
  }

  void _skip() {
    if (_busy) return;
    Haptics.selection();
    _finish(from: _skipKey, openCheckin: false);
  }

  Future<void> _finish({
    required GlobalKey from,
    required bool openCheckin,
  }) async {
    FocusScope.of(context).unfocus();
    final router = GoRouter.of(context);
    setState(() {
      _busy = true;
      _leaveFrom = _centerOf(from);
    });
    // Only the settings write is awaited. Nothing here waits on the
    // notification system, so this can always finish.
    await ref
        .read(settingsProvider.notifier)
        .change(
          (s) => s.copyWith(name: _name.text.trim(), reminderMinutes: _minutes),
        );
    Haptics.medium();
    if (!mounted) return;
    await _leave.forward();
    if (!mounted) return;
    router.go(Routes.home);
    if (openCheckin) {
      // Home first, then the check-in on top of it, so closing the
      // check-in lands on Home.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        router.push(Routes.checkin);
      });
    }
  }

  /// Where a page's scene is on screen. Null while that page is not built.
  Rect? _sceneRect(int page) {
    final box = _sceneKeys[page].currentContext?.findRenderObject();
    final self = context.findRenderObject();
    if (box is! RenderBox || self is! RenderBox || !box.hasSize) return null;
    return box.localToGlobal(Offset.zero, ancestor: self) & box.size;
  }

  Offset _centerOf(GlobalKey key) {
    final box = key.currentContext?.findRenderObject();
    if (box is! RenderBox || !box.hasSize) {
      return MediaQuery.sizeOf(context).bottomCenter(Offset.zero);
    }
    return box.localToGlobal(box.size.center(Offset.zero));
  }

  void _setReminder(bool on) {
    Haptics.selection();
    setState(() => _reminder = on);
    final settings = ref.read(settingsProvider.notifier);
    if (!on) {
      unawaited(settings.disableReminder());
      return;
    }
    _cheer.forward().whenCompleteOrCancel(() {
      if (mounted) _cheer.reverse();
    });
    // The system prompt is asked for here, where the reason is on screen,
    // but nothing waits for the answer: it can take as long as the user
    // likes, and on some simulators it never comes. The switch falls back
    // to off only if the answer is no.
    unawaited(() async {
      await settings.change((s) => s.copyWith(reminderMinutes: _minutes));
      final granted = await settings.enableReminder();
      if (!granted && mounted) setState(() => _reminder = false);
    }());
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: _minutes ~/ 60, minute: _minutes % 60),
      helpText: 'Daily reminder',
    );
    if (picked == null || !mounted) return;
    final minutes = picked.hour * 60 + picked.minute;
    setState(() => _minutes = minutes);
    await ref
        .read(settingsProvider.notifier)
        .change((s) => s.copyWith(reminderMinutes: minutes));
    if (ref.read(settingsProvider).reminderEnabled) {
      unawaited(ref.read(notificationServiceProvider).scheduleDaily(minutes));
    }
  }

  @override
  Widget build(BuildContext context) {
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;
    final width = MediaQuery.sizeOf(context).width;
    final faceSize = (math.min(width, 520) * 0.52).clamp(150.0, 230.0);
    final sceneHeight = faceSize * 1.4;
    final name = _name.text.trim();
    final current = widget.active && !_busy;
    final checkedIn = ref.watch(todayEntryProvider) != null;

    return PopScope(
      // Back goes to the previous page before it leaves the app.
      canPop: _page == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goTo(_page - 1);
      },
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark.copyWith(
          statusBarColor: Colors.transparent,
        ),
        child: Scaffold(
          body: Stack(
            children: [
              Positioned.fill(
                child: AnimatedBuilder(
                  animation: Listenable.merge([_pages, _wash]),
                  builder: (context, _) => ColoredBox(color: _background),
                ),
              ),
              Positioned.fill(
                child: RepaintBoundary(
                  child: CustomPaint(
                    painter: _BackdropPainter(
                      position: () => _position,
                      scene: _sceneRect,
                      clock: _drift,
                      enter: _chrome,
                      repaint: Listenable.merge([_pages, _drift, _chrome]),
                    ),
                  ),
                ),
              ),
              SafeArea(
                child: Column(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpace.lg,
                        AppSpace.sm,
                        AppSpace.lg,
                        0,
                      ),
                      child: EnterOn(
                        animation: _chrome,
                        offset: const Offset(0, -16),
                        child: _topBar(),
                      ),
                    ),
                    Expanded(
                      child: PageView(
                        controller: _pages,
                        onPageChanged: (page) => setState(() => _page = page),
                        children: [
                          _Page(
                            index: 0,
                            sceneKey: _sceneKeys[0],
                            controller: _pages,
                            appear: _appear[0],
                            sceneHeight: sceneHeight,
                            sceneLabel: 'A character changing mood',
                            scene: MoodCycleScene(
                              mood: _cycleMood,
                              appear: _appear[0],
                              active: current && _page == 0,
                              faceSize: faceSize,
                            ),
                            title: 'Every feeling\ngets a face.',
                            subtitle:
                                'Seven moods, one swipe. Pick the one that '
                                'fits and you are done in ten seconds.',
                          ),
                          _Page(
                            index: 1,
                            sceneKey: _sceneKeys[1],
                            controller: _pages,
                            appear: _appear[1],
                            sceneHeight: sceneHeight,
                            sceneLabel: 'Reflection questions on cards',
                            scene: ReflectScene(
                              appear: _appear[1],
                              active: current && _page == 1,
                              faceSize: faceSize,
                            ),
                            title: 'A minute to\nthink it through.',
                            subtitle:
                                'Short guided questions help you notice '
                                'what is behind a feeling.',
                          ),
                          _Page(
                            index: 2,
                            sceneKey: _sceneKeys[2],
                            controller: _pages,
                            appear: _appear[2],
                            sceneHeight: sceneHeight,
                            sceneLabel: 'A week of moods as a chart',
                            scene: InsightsScene(
                              appear: _appear[2],
                              active: current && _page == 2,
                              faceSize: faceSize,
                            ),
                            title: 'See what moves\nyour mood.',
                            subtitle:
                                'Streaks, trends and patterns build up from '
                                'your check-ins. All of it stays on this '
                                'phone.',
                          ),
                          _Page(
                            index: 3,
                            sceneKey: _sceneKeys[3],
                            controller: _pages,
                            appear: _appear[3],
                            sceneHeight: keyboardOpen ? 96 : faceSize * 0.98,
                            sceneLabel: 'A happy character',
                            scene: SetupScene(
                              appear: _appear[3],
                              faceSize: keyboardOpen ? 72 : faceSize * 0.66,
                              look: _look,
                              cheer: _cheer,
                            ),
                            title: name.isEmpty
                                ? 'Make it yours.'
                                : 'Good to see you,\n$name.',
                            subtitle:
                                'A name and a daily nudge. Both are optional '
                                'and easy to change later.',
                            child: Column(
                              children: [
                                _NameField(
                                  controller: _name,
                                  focusNode: _nameFocus,
                                  onChanged: () => setState(() {}),
                                  onSubmitted: () =>
                                      FocusScope.of(context).unfocus(),
                                ),
                                const SizedBox(height: 12),
                                _ReminderCard(
                                  minutes: _minutes,
                                  enabled: _reminder,
                                  onToggle: _setReminder,
                                  onPickTime: _pickTime,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpace.lg,
                        AppSpace.sm,
                        AppSpace.lg,
                        AppSpace.md,
                      ),
                      child: EnterOn(
                        animation: _chrome,
                        from: 0.3,
                        offset: const Offset(0, 40),
                        child: _Cta(
                          key: _ctaKey,
                          label: _page < _last
                              ? 'Continue'
                              : checkedIn
                              ? 'Open my journal'
                              : "Start today's check-in",
                          onTap: _next,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _FloodPainter(
                      animation: _leave,
                      center: _leaveFrom,
                      color: context.palette.bg,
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

  Widget _topBar() {
    final onLast = _page == _last;
    return SizedBox(
      height: 40,
      child: Stack(
        alignment: Alignment.center,
        children: [
          _Dots(count: _pageCount, index: _page, controller: _pages),
          Align(
            alignment: Alignment.centerRight,
            // The last page's button already leads out.
            child: IgnorePointer(
              ignoring: onLast,
              child: AnimatedOpacity(
                duration: Motion.standard,
                opacity: onLast ? 0 : 1,
                child: PressableScale(
                  key: _skipKey,
                  onTap: _skip,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 8,
                    ),
                    child: Text(
                      'Skip',
                      style: jakarta(
                        size: 14,
                        weight: FontWeight.w700,
                        color: AppColors.ink.withValues(alpha: 0.6),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One page: a scene, a headline, a line of text and optionally a form.
/// While swiping, the layers move at different speeds for depth.
class _Page extends StatelessWidget {
  const _Page({
    required this.index,
    required this.sceneKey,
    required this.controller,
    required this.appear,
    required this.sceneHeight,
    required this.sceneLabel,
    required this.scene,
    required this.title,
    required this.subtitle,
    this.child,
  });

  final int index;
  final Key sceneKey;
  final PageController controller;
  final Animation<double> appear;
  final double sceneHeight;
  final String sceneLabel;
  final Widget scene;
  final String title;
  final String subtitle;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: constraints.maxHeight),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: AppSpace.md),
                  // The scene moves fastest and tips over as it goes.
                  SizedBox(
                    key: sceneKey,
                    width: double.infinity,
                    child: _layer(
                      context,
                      speed: 0.35,
                      tip: true,
                      child: Semantics(
                        label: sceneLabel,
                        image: true,
                        child: ExcludeSemantics(
                          child: MediaQuery.withNoTextScaling(
                            child: AnimatedContainer(
                              duration: Motion.standard,
                              curve: Motion.curve,
                              width: double.infinity,
                              height: sceneHeight,
                              child: scene,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpace.lg),
                  RiseText(
                    title,
                    animation: appear,
                    from: 0.12,
                    to: 0.75,
                    style: jakarta(
                      size: 28,
                      weight: FontWeight.w800,
                      color: AppColors.ink,
                      height: 1.15,
                      letterSpacing: -0.5,
                    ),
                  ),
                  const SizedBox(height: AppSpace.sm),
                  _layer(
                    context,
                    speed: 0.18,
                    child: EnterOn(
                      animation: appear,
                      from: 0.3,
                      to: 0.75,
                      child: Text(
                        subtitle,
                        style: jakarta(
                          size: 15,
                          weight: FontWeight.w500,
                          color: AppColors.ink.withValues(alpha: 0.66),
                          height: 1.4,
                        ),
                      ),
                    ),
                  ),
                  if (child case final child?) ...[
                    const SizedBox(height: AppSpace.lg),
                    EnterOn(
                      animation: appear,
                      from: 0.42,
                      to: 0.9,
                      offset: const Offset(0, 28),
                      child: child,
                    ),
                  ],
                  const SizedBox(height: AppSpace.md),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Slides [child] sideways by [speed] screen widths per page on top of
  /// the page's own movement.
  Widget _layer(
    BuildContext context, {
    required double speed,
    required Widget child,
    bool tip = false,
  }) {
    if (context.reduceMotion) return child;
    final width = MediaQuery.sizeOf(context).width;
    return AnimatedBuilder(
      animation: controller,
      builder: (context, child) {
        // 0 when this page is showing, -1 while it waits on the right.
        final delta = _delta();
        if (delta == 0) return child!;
        final moved = Transform.translate(
          offset: Offset(-delta * width * speed, 0),
          child: child,
        );
        if (!tip) return moved;
        return Transform.rotate(
          angle: -delta * 0.16,
          child: Transform.scale(
            scale: 1 - delta.abs().clamp(0.0, 1.0) * 0.14,
            child: moved,
          ),
        );
      },
      child: child,
    );
  }

  double _delta() {
    if (!controller.hasClients || !controller.position.haveDimensions) {
      return (controller.initialPage - index).toDouble();
    }
    return (controller.page ?? 0) - index;
  }
}

/// The large soft shape behind the scenes. It wobbles slowly, and while
/// swiping it stretches and flows to its place on the next page.
class _BackdropPainter extends CustomPainter {
  _BackdropPainter({
    required this.position,
    required this.scene,
    required this.clock,
    required this.enter,
    required Listenable repaint,
  }) : super(repaint: repaint);

  final double Function() position;

  /// Where a page's scene is, in this painter's coordinates.
  final Rect? Function(int page) scene;

  /// Seconds.
  final Animation<double> clock;
  final Animation<double> enter;

  /// The shape on each page: how far across the screen its centre is, and
  /// its radius as a fraction of the scene's height.
  static const _spots = [
    (x: 0.5, r: 0.5),
    (x: 0.6, r: 0.5),
    (x: 0.42, r: 0.5),
    (x: 0.5, r: 0.66),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final grown = Motion.springCurve.transform(enter.value);
    if (grown <= 0) return;
    final at = position().clamp(0.0, _spots.length - 1.0);
    final a = at.floor();
    final b = at.ceil();
    // A page that is off screen has no scene; borrow its neighbour's.
    final sceneA = scene(a) ?? scene(b);
    final sceneB = scene(b) ?? scene(a);
    if (sceneA == null || sceneB == null) return;
    final between = at - a;
    final eased = Curves.easeInOut.transform(between);
    final center = Offset(
      lerpDouble(_spots[a].x, _spots[b].x, eased)! * size.width,
      lerpDouble(sceneA.center.dy, sceneB.center.dy, eased)!,
    );
    final radius =
        math.min(
          lerpDouble(
            sceneA.height * _spots[a].r,
            sceneB.height * _spots[b].r,
            eased,
          )!,
          size.width * 0.46,
        ) *
        grown;
    // Widest half way between two pages, like something being pulled.
    final pull = math.sin(between * math.pi) * 0.16;
    final time = clock.value;

    const points = 72;
    final path = Path();
    for (var i = 0; i <= points; i++) {
      final angle = i / points * 2 * math.pi;
      final wobble =
          1 +
          0.045 * math.sin(angle * 3 + time * 0.6) +
          0.03 * math.sin(angle * 5 - time * 0.85);
      final point =
          center +
          Offset(
            math.cos(angle) * radius * wobble * (1 + pull),
            math.sin(angle) * radius * wobble * (1 - pull),
          );
      i == 0
          ? path.moveTo(point.dx, point.dy)
          : path.lineTo(point.dx, point.dy);
    }
    canvas.drawPath(
      path..close(),
      Paint()..color = Colors.white.withValues(alpha: 0.5),
    );
  }

  @override
  bool shouldRepaint(_BackdropPainter oldDelegate) => false;
}

/// A disc of [color] that grows from [center] until it covers everything.
class _FloodPainter extends CustomPainter {
  _FloodPainter({
    required this.animation,
    required this.center,
    required this.color,
  }) : super(repaint: animation);

  final Animation<double> animation;
  final Offset center;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final t = animation.value;
    if (t <= 0) return;
    final dx = math.max(center.dx, size.width - center.dx);
    final dy = math.max(center.dy, size.height - center.dy);
    final full = math.sqrt(dx * dx + dy * dy);
    canvas.drawCircle(
      center,
      full * Curves.easeInCubic.transform(t),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_FloodPainter oldDelegate) =>
      oldDelegate.center != center || oldDelegate.color != color;
}

/// Progress dots that follow the swipe: the nearer a dot's page, the wider
/// and darker it is.
class _Dots extends StatelessWidget {
  const _Dots({
    required this.count,
    required this.index,
    required this.controller,
  });

  final int count;
  final int index;
  final PageController controller;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Step ${index + 1} of $count',
      child: AnimatedBuilder(
        animation: controller,
        builder: (context, _) {
          final position =
              controller.hasClients && controller.position.haveDimensions
              ? (controller.page ?? 0)
              : index.toDouble();
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < count; i++) _dot((position - i).abs()),
            ],
          );
        },
      ),
    );
  }

  Widget _dot(double distance) {
    final near = 1 - distance.clamp(0.0, 1.0);
    return Container(
      width: 7 + 17 * near,
      height: 7,
      margin: const EdgeInsets.symmetric(horizontal: 3),
      decoration: BoxDecoration(
        color: AppColors.ink.withValues(alpha: 0.22 + 0.78 * near),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
    );
  }
}

/// The button at the bottom. Its label slides over when it changes, and
/// the arrow keeps nudging forwards.
class _Cta extends StatefulWidget {
  const _Cta({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  State<_Cta> createState() => _CtaState();
}

class _CtaState extends State<_Cta> with SingleTickerProviderStateMixin {
  late final AnimationController _nudge;

  @override
  void initState() {
    super.initState();
    _nudge = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
      animationBehavior: AnimationBehavior.preserve,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.reduceMotion) {
      _nudge.stop();
      _nudge.value = 0;
    } else if (!_nudge.isAnimating) {
      _nudge.repeat();
    }
  }

  @override
  void dispose() {
    _nudge.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PressableScale(
      onTap: widget.onTap,
      child: Container(
        height: 60,
        padding: const EdgeInsets.only(left: AppSpace.lg, right: 8),
        decoration: BoxDecoration(
          color: AppColors.ink,
          borderRadius: BorderRadius.circular(AppRadius.pill),
        ),
        child: Row(
          children: [
            Expanded(
              child: AnimatedSwitcher(
                duration: Motion.standard,
                switchInCurve: Motion.curve,
                switchOutCurve: Motion.curve,
                layoutBuilder: (current, previous) => Stack(
                  alignment: Alignment.centerLeft,
                  children: [...previous, ?current],
                ),
                transitionBuilder: (child, animation) => FadeTransition(
                  opacity: animation,
                  child: SlideTransition(
                    position: animation.drive(
                      Tween(begin: const Offset(0, 0.6), end: Offset.zero),
                    ),
                    child: child,
                  ),
                ),
                child: Text(
                  widget.label,
                  key: ValueKey(widget.label),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: jakarta(
                    size: 16,
                    weight: FontWeight.w700,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppSpace.sm),
            Container(
              width: 44,
              height: 44,
              decoration: const BoxDecoration(
                color: AppColors.sun,
                shape: BoxShape.circle,
              ),
              child: AnimatedBuilder(
                animation: _nudge,
                builder: (context, child) {
                  // Two quick pushes at the start of each loop, then rest.
                  final t = progressBetween(_nudge.value, 0, 0.4);
                  final push = math.sin(t * math.pi * 2).abs() * (1 - t);
                  return Transform.translate(
                    offset: Offset(5 * push, 0),
                    child: child,
                  );
                },
                child: const Icon(
                  Icons.arrow_forward_rounded,
                  color: AppColors.ink,
                  size: 22,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NameField extends StatelessWidget {
  const _NameField({
    required this.controller,
    required this.focusNode,
    required this.onChanged,
    required this.onSubmitted,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onChanged;
  final VoidCallback onSubmitted;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 60,
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        maxLength: 24,
        textCapitalization: TextCapitalization.words,
        textInputAction: TextInputAction.done,
        onChanged: (_) => onChanged(),
        onSubmitted: (_) => onSubmitted(),
        cursorColor: AppColors.primary,
        style: jakarta(size: 18, weight: FontWeight.w700, color: AppColors.ink),
        decoration: InputDecoration(
          isCollapsed: true,
          counterText: '',
          border: InputBorder.none,
          hintText: 'Your name',
          hintStyle: jakarta(
            size: 18,
            weight: FontWeight.w600,
            color: AppColors.muted,
          ),
        ),
      ),
    );
  }
}

/// The daily reminder: a bell that rings when it is switched on, the time
/// (tap to change it) and the switch.
class _ReminderCard extends StatelessWidget {
  const _ReminderCard({
    required this.minutes,
    required this.enabled,
    required this.onToggle,
    required this.onPickTime,
  });

  final int minutes;
  final bool enabled;
  final ValueChanged<bool> onToggle;
  final VoidCallback onPickTime;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Row(
        children: [
          _Bell(ringing: enabled),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Daily reminder',
                  style: jakarta(
                    size: 15,
                    weight: FontWeight.w700,
                    color: AppColors.ink,
                  ),
                ),
                const SizedBox(height: 2),
                PressableScale(
                  onTap: onPickTime,
                  semanticLabel: 'Change reminder time',
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        formatMinutes(minutes),
                        style: jakarta(
                          size: 14,
                          weight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.edit_rounded,
                        size: 13,
                        color: AppColors.primary,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          PressableScale(
            onTap: () => onToggle(!enabled),
            child: Semantics(
              toggled: enabled,
              label: 'Remind me every day',
              child: _Switch(on: enabled),
            ),
          ),
        ],
      ),
    );
  }
}

class _Switch extends StatelessWidget {
  const _Switch({required this.on});

  final bool on;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: Motion.standard,
      curve: Motion.curve,
      width: 54,
      height: 32,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: on ? AppColors.ink : AppColors.ink.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: AnimatedAlign(
        duration: Motion.page,
        curve: Motion.springCurve,
        alignment: on ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          width: 26,
          height: 26,
          decoration: BoxDecoration(
            color: on ? AppColors.sun : Colors.white,
            shape: BoxShape.circle,
          ),
        ),
      ),
    );
  }
}

/// A bell that swings a few times whenever [ringing] turns true.
class _Bell extends StatefulWidget {
  const _Bell({required this.ringing});

  final bool ringing;

  @override
  State<_Bell> createState() => _BellState();
}

class _BellState extends State<_Bell> with SingleTickerProviderStateMixin {
  late final AnimationController _swing;

  @override
  void initState() {
    super.initState();
    _swing = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
  }

  @override
  void didUpdateWidget(_Bell oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.ringing && !oldWidget.ringing) _swing.forward(from: 0);
  }

  @override
  void dispose() {
    _swing.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: Motion.standard,
      width: 44,
      height: 44,
      decoration: BoxDecoration(
        color: widget.ringing
            ? AppColors.primary
            : AppColors.primary.withValues(alpha: 0.12),
        shape: BoxShape.circle,
      ),
      child: AnimatedBuilder(
        animation: _swing,
        builder: (context, _) {
          final t = _swing.value;
          return Transform.rotate(
            // Swings from where it hangs, each swing smaller than the last.
            alignment: const Alignment(0, -0.7),
            angle: math.sin(t * math.pi * 6) * 0.45 * (1 - t),
            child: Icon(
              widget.ringing
                  ? Icons.notifications_active_rounded
                  : Icons.notifications_none_rounded,
              size: 22,
              color: widget.ringing ? Colors.white : AppColors.primary,
            ),
          );
        },
      ),
    );
  }
}
