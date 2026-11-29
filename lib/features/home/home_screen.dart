import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../core/motion.dart';
import '../../core/widgets/bits.dart';
import '../../core/widgets/entrance.dart';
import '../../data/catalog.dart';
import '../../data/providers.dart';
import '../checkin/checkin_launch.dart';
import 'hero_card.dart';
import 'prompt_tiles.dart';
import 'week_strip.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({super.key});

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  final _scroll = ScrollController();

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final name = ref.watch(settingsProvider.select((s) => s.displayName));
    final today = ref.watch(todayEntryProvider);
    final streak = ref.watch(streakProvider);
    final topInset = MediaQuery.paddingOf(context).top;

    return ColoredBox(
      color: palette.bg,
      child: SingleChildScrollView(
        controller: _scroll,
        padding: EdgeInsets.only(
          top: topInset + AppSpace.sm,
          bottom: kNavClearance,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top bar.
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'MOODFLOW',
                      style: jakarta(
                        size: 13,
                        weight: FontWeight.w800,
                        color: palette.text,
                        letterSpacing: 2.4,
                      ),
                    ),
                  ),
                  RoundIconButton(
                    icon: Icons.search_rounded,
                    label: 'Search',
                    onTap: () => context.push(Routes.search),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  RoundIconButton(
                    icon: Icons.settings_outlined,
                    label: 'Settings',
                    onTap: () =>
                        StatefulNavigationShell.of(context).goBranch(3),
                  ),
                ],
              ).entrance(context, from: const Offset(0, -12)),
            ),
            const SizedBox(height: AppSpace.lg),

            // Greeting: fades up.
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: 'Hey, ',
                          style: AppText.greeting(context),
                        ),
                        TextSpan(
                          text: name,
                          style: AppText.greeting(context, bold: true),
                        ),
                        const TextSpan(text: ' '),
                        WidgetSpan(
                          alignment: PlaceholderAlignment.middle,
                          child: _Wave(
                            child: Text('👋', style: AppText.greeting(context)),
                          ),
                        ),
                      ],
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    "How's your day going?",
                    style: AppText.muted(context, size: 15),
                  ),
                ],
              ).entrance(context, index: 1),
            ),
            const SizedBox(height: 40),

            // Hero card: scales in from 0.92, then shrinks and fades as it
            // scrolls away.
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: _ScrollAway(
                controller: _scroll,
                child: HeroCard(
                  todayMood: today?.mood,
                  onOpen: (rect) => context.push(
                    Routes.checkin,
                    extra: CheckinLaunch(originRect: rect),
                  ),
                ),
              ).entranceScale(context, from: 0.92, index: 2),
            ),
            const SizedBox(height: 28),

            const Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: SectionLabel('For you'),
            ),
            const SizedBox(height: 12),
            // Guided reflections: slide in from the right, 60ms apart.
            SizedBox(
              height: GuidedTile.height,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
                clipBehavior: Clip.none,
                itemCount: guidedPrompts.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (context, index) =>
                    GuidedTile(prompt: guidedPrompts[index]).entrance(
                      context,
                      index: index,
                      from: const Offset(72, 0),
                      delay: Motion.standard,
                    ),
              ),
            ),
            const SizedBox(height: 28),

            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: SectionLabel(
                'This week',
                trailing: _StreakChip(streak: streak),
              ),
            ),
            const SizedBox(height: 12),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: WeekStrip(),
            ).entrance(context, index: 5),
            const SizedBox(height: 28),

            const Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: SectionLabel('Popular now'),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg),
              child: Column(
                children: [
                  for (var row = 0; row * 2 < popularPrompts.length; row++)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Row(
                        children: [
                          for (var col = 0; col < 2; col++) ...[
                            if (col == 1) const SizedBox(width: 12),
                            Expanded(
                              child: row * 2 + col < popularPrompts.length
                                  ? PopularTile(
                                      prompt: popularPrompts[row * 2 + col],
                                    ).entrance(
                                      context,
                                      index: 6 + row * 2 + col,
                                    )
                                  : const SizedBox.shrink(),
                            ),
                          ],
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shrinks and fades its child as the page scrolls it away.
class _ScrollAway extends StatelessWidget {
  const _ScrollAway({required this.controller, required this.child});

  final ScrollController controller;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (context.reduceMotion) return child;
    return AnimatedBuilder(
      animation: controller,
      builder: (context, child) {
        final offset = controller.hasClients ? controller.offset : 0.0;
        final t = (offset / 240).clamp(0.0, 1.0);
        return Opacity(
          opacity: 1 - 0.75 * t,
          child: Transform.scale(
            scale: 1 - 0.1 * t,
            alignment: Alignment.bottomCenter,
            child: child,
          ),
        );
      },
      child: child,
    );
  }
}

class _StreakChip extends StatelessWidget {
  const _StreakChip({required this.streak});

  final int streak;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final style = jakarta(
      size: 12,
      weight: FontWeight.w800,
      color: palette.text,
    );
    return Semantics(
      label: '$streak day streak',
      excludeSemantics: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _Flicker(
            enabled: streak > 0,
            child: const Icon(
              Icons.local_fire_department_rounded,
              size: 16,
              color: AppColors.badge,
            ),
          ),
          const SizedBox(width: 4),
          CountUp(value: streak.toDouble(), style: style),
          Text(streak == 1 ? ' day' : ' days', style: style),
        ],
      ),
    );
  }
}

/// Waves its child like a hand: a few quick swings, then a rest, repeated.
class _Wave extends StatefulWidget {
  const _Wave({required this.child});

  final Widget child;

  @override
  State<_Wave> createState() => _WaveState();
}

class _WaveState extends State<_Wave> with SingleTickerProviderStateMixin {
  late final AnimationController _loop;

  @override
  void initState() {
    super.initState();
    _loop = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 5200),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.reduceMotion) {
      _loop.stop();
      _loop.value = 0;
    } else if (!_loop.isAnimating) {
      _loop.repeat();
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _loop,
      builder: (context, child) {
        // Three swings in the first quarter of the loop, dying down.
        const active = 0.26;
        final t = _loop.value;
        final angle = t < active
            ? math.sin(t / active * math.pi * 6) * 0.34 * (1 - t / active * 0.5)
            : 0.0;
        return Transform.rotate(
          angle: angle,
          // Swing from the wrist.
          alignment: const Alignment(0.6, 0.9),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}

/// Makes a flame icon flicker: it stretches and leans a little, unevenly.
class _Flicker extends StatefulWidget {
  const _Flicker({required this.child, required this.enabled});

  final Widget child;
  final bool enabled;

  @override
  State<_Flicker> createState() => _FlickerState();
}

class _FlickerState extends State<_Flicker>
    with SingleTickerProviderStateMixin {
  late final AnimationController _loop;

  @override
  void initState() {
    super.initState();
    _loop = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1700),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_Flicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final run = widget.enabled && !context.reduceMotion;
    if (run && !_loop.isAnimating) {
      _loop.repeat();
    } else if (!run && _loop.isAnimating) {
      _loop.stop();
      _loop.value = 0;
    }
  }

  @override
  void dispose() {
    _loop.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _loop,
      builder: (context, child) {
        final a = _loop.value * 2 * math.pi;
        // Two speeds mixed, so it never looks like a steady pulse.
        final stretch = 1 + 0.1 * math.sin(a * 2) + 0.06 * math.sin(a * 5);
        final lean = 0.07 * math.sin(a * 3);
        return Transform(
          alignment: Alignment.bottomCenter,
          transform: Matrix4.identity()
            ..rotateZ(lean)
            ..scaleByDouble(1, stretch, 1, 1),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}
