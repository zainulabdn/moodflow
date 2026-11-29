import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../core/face/mood_face.dart';
import '../../core/haptics.dart';
import '../../core/motion.dart';
import '../../core/widgets/bits.dart';
import '../../core/widgets/entrance.dart';
import '../../core/widgets/pressable_scale.dart';
import '../../data/catalog.dart';
import '../../data/models/mood_entry.dart';
import '../../data/models/mood_type.dart';
import '../../data/pattern_calculator.dart';
import '../../data/providers.dart';
import '../profile/paywall_sheet.dart';
import '../shell/app_shell.dart';
import 'charts.dart';

/// Trends and patterns, all computed on the device from the user's entries.
///
/// Free users get the last 7 days. Premium adds the month view, patterns
/// over all entries and the year in pixels.
class InsightsScreen extends ConsumerStatefulWidget {
  const InsightsScreen({super.key});

  @override
  ConsumerState<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends ConsumerState<InsightsScreen> {
  bool _monthSelected = false;
  final _monthLock = GlobalKey<LockBadgeState>();
  final _yearLock = GlobalKey<LockBadgeState>();

  Future<void> _selectRange({
    required bool month,
    required bool premium,
  }) async {
    if (month && !premium) {
      final upgraded = await showPaywallForLock(context, lock: _monthLock);
      if (!upgraded || !mounted) return;
    }
    Haptics.selection();
    setState(() => _monthSelected = month);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final entries = ref.watch(entriesProvider);
    final byDay = ref.watch(entriesByDayProvider);
    final now = ref.watch(clockProvider)();
    final premium = ref.watch(settingsProvider.select((s) => s.premium));
    final streak = ref.watch(streakProvider);
    // Changes every time this tab is opened, which replays the chart
    // animations.
    final visit = BranchVisits.of(context);

    final month = _monthSelected && premium;
    final days = month ? 30 : 7;
    final inRange = PatternCalculator.lastDays(entries, now, days);
    final forPatterns = premium
        ? entries
        : PatternCalculator.lastDays(entries, now, 7);
    final average = PatternCalculator.averageScore(inRange);
    final replay = (days, visit, entries.length);

    return ColoredBox(
      color: palette.bg,
      child: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.lg,
            AppSpace.md,
            AppSpace.lg,
            kNavClearance,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('Insights', style: AppText.title(context)),
                  ),
                  _RangeToggle(
                    month: month,
                    locked: !premium,
                    lockKey: _monthLock,
                    onSelect: (month) =>
                        _selectRange(month: month, premium: premium),
                  ),
                ],
              ).entrance(context),
              const SizedBox(height: AppSpace.lg),
              if (entries.isEmpty)
                const _EmptyInsights()
              else ...[
                Row(
                  key: ValueKey(('stats', replay)),
                  children: [
                    Expanded(
                      child: _Stat(
                        label: 'Average',
                        value: average ?? 0,
                        decimals: 1,
                        leading: average == null
                            ? null
                            : StaticMoodFace(
                                mood: MoodType.nearestTo(average),
                                size: 22,
                                simple: true,
                              ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _Stat(
                        label: 'Check-ins',
                        value: inRange.length.toDouble(),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _Stat(
                        label: 'Streak',
                        value: streak.toDouble(),
                        leading: const Icon(
                          Icons.local_fire_department_rounded,
                          size: 20,
                          color: AppColors.badge,
                        ),
                      ),
                    ),
                  ],
                ).entrance(context, index: 1),
                const SizedBox(height: AppSpace.md),
                _Card(
                  title: 'Mood trend',
                  caption: month ? 'Last 30 days' : 'Last 7 days',
                  child: TrendChart(
                    key: ValueKey(('trend', replay)),
                    points: PatternCalculator.trend(entries, now, days),
                  ),
                ).entrance(context, index: 2),
                const SizedBox(height: AppSpace.md),
                _Card(
                  title: 'Mood mix',
                  caption: month ? 'Last 30 days' : 'Last 7 days',
                  child: DonutChart(
                    key: ValueKey(('donut', replay)),
                    distribution: PatternCalculator.distribution(inRange),
                  ),
                ).entrance(context, index: 3),
                const SizedBox(height: 28),
                SectionLabel(
                  'Patterns',
                  trailing: Text(
                    premium ? 'ALL TIME' : 'LAST 7 DAYS',
                    style: AppText.label(context),
                  ),
                ),
                const SizedBox(height: 12),
                ..._patterns(context, forPatterns, replay),
                const SizedBox(height: 28),
                SectionLabel(
                  'Year in pixels',
                  trailing: Text('${now.year}', style: AppText.label(context)),
                ),
                const SizedBox(height: 12),
                _YearCard(
                  premium: premium,
                  lockKey: _yearLock,
                  child: YearPixels(
                    key: ValueKey(('year', visit, premium)),
                    year: now.year,
                    byDay: byDay,
                    dimmed: !premium,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  /// The three pattern cards, computed from [source].
  List<Widget> _patterns(
    BuildContext context,
    List<MoodEntry> source,
    Object replay,
  ) {
    final weekday = PatternCalculator.bestWeekday(source);
    final activity = PatternCalculator.topActivity(source);
    final parts = PatternCalculator.byDayPart(source);
    final bestPart = PatternCalculator.bestDayPart(source);

    return [
      _PatternCard(
        label: 'Best day of the week',
        title: weekday?.name ?? 'Not enough data yet',
        detail: weekday == null
            ? 'Check in on a few different days to find out.'
            : 'Average mood ${weekday.average.toStringAsFixed(1)} of 5 '
                  'across ${weekday.count} ${weekday.count == 1 ? 'check-in' : 'check-ins'}.',
        leading: weekday == null
            ? const _IconDisc(Icons.calendar_today_rounded)
            : StaticMoodFace(
                mood: MoodType.nearestTo(weekday.average),
                size: 48,
              ),
      ).entrance(context, index: 4),
      _PatternCard(
        label: 'Top mood booster',
        title: activity?.activity ?? 'Not enough data yet',
        detail: activity == null
            ? 'Tag activities in your check-ins to see what lifts you.'
            : '+${activity.lift.toStringAsFixed(1)} above your other days, '
                  'logged ${activity.count} times.',
        leading: _IconDisc(
          activity == null
              ? Icons.bolt_rounded
              : iconForActivity(activity.activity),
        ),
      ).entrance(context, index: 5),
      _Card(
        title: bestPart == null
            ? 'Mood by time of day'
            : 'Best in the ${bestPart.part.label.toLowerCase()}',
        caption: 'Mood by time of day',
        child: DayPartBars(key: ValueKey(('parts', replay)), parts: parts),
      ).entrance(context, index: 6),
    ];
  }
}

class _RangeToggle extends StatelessWidget {
  const _RangeToggle({
    required this.month,
    required this.locked,
    required this.lockKey,
    required this.onSelect,
  });

  final bool month;
  final bool locked;
  final GlobalKey<LockBadgeState> lockKey;
  final ValueChanged<bool> onSelect;

  static const _segment = 78.0;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    Widget segment(String label, bool isMonth) {
      final selected = month == isMonth;
      return Semantics(
        button: true,
        selected: selected,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onSelect(isMonth),
          child: SizedBox(
            width: _segment,
            height: 40,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                AnimatedDefaultTextStyle(
                  duration: Motion.micro,
                  style: jakarta(
                    size: 13,
                    weight: FontWeight.w700,
                    color: selected ? palette.bg : palette.muted,
                  ),
                  child: Text(label),
                ),
                if (isMonth && locked) ...[
                  const SizedBox(width: 5),
                  LockBadge(key: lockKey, size: 16),
                ],
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Stack(
        children: [
          AnimatedPositioned(
            duration: Motion.page,
            curve: Motion.springCurve,
            left: month ? _segment : 0,
            top: 0,
            bottom: 0,
            width: _segment,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: palette.text,
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
            ),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [segment('Week', false), segment('Month', true)],
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({
    required this.label,
    required this.value,
    this.decimals = 0,
    this.leading,
  });

  final String label;
  final double value;
  final int decimals;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppRadius.tile),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.label(
              context,
            ).copyWith(fontSize: 9.5, letterSpacing: 0.8),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: CountUp(
                    value: value,
                    decimals: decimals,
                    style: jakarta(
                      size: 24,
                      weight: FontWeight.w800,
                      color: palette.text,
                      height: 1,
                    ),
                  ),
                ),
              ),
              if (leading != null) ...[const SizedBox(width: 6), leading!],
            ],
          ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card({
    required this.title,
    required this.caption,
    required this.child,
  });

  final String title;
  final String caption;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(caption.toUpperCase(), style: AppText.label(context)),
          const SizedBox(height: 4),
          Text(title, style: AppText.heading(context)),
          const SizedBox(height: AppSpace.md),
          child,
        ],
      ),
    );
  }
}

class _PatternCard extends StatelessWidget {
  const _PatternCard({
    required this.label,
    required this.title,
    required this.detail,
    required this.leading,
  });

  final String label;
  final String title;
  final String detail;
  final Widget leading;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Row(
        children: [
          leading,
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label.toUpperCase(), style: AppText.label(context)),
                const SizedBox(height: 3),
                Text(title, style: AppText.heading(context)),
                const SizedBox(height: 2),
                Text(detail, style: AppText.muted(context, size: 12.5)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _IconDisc extends StatelessWidget {
  const _IconDisc(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        color: AppColors.primary.withValues(alpha: 0.14),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, color: AppColors.primary, size: 24),
    );
  }
}

/// The year grid. Behind the premium lock it shows faintly, with an unlock
/// button on top.
class _YearCard extends StatelessWidget {
  const _YearCard({
    required this.premium,
    required this.lockKey,
    required this.child,
  });

  final bool premium;
  final GlobalKey<LockBadgeState> lockKey;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final card = Container(
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: child,
    );
    if (premium) return card;

    return PressableScale(
      pressedScale: 0.98,
      semanticLabel: 'Year in pixels, premium',
      onTap: () => showPaywallForLock(context, lock: lockKey),
      child: ShimmerSweep(
        borderRadius: AppRadius.card,
        child: Stack(
          alignment: Alignment.center,
          children: [
            card,
            Container(
              padding: const EdgeInsets.fromLTRB(8, 8, 18, 8),
              decoration: BoxDecoration(
                color: palette.card,
                borderRadius: BorderRadius.circular(AppRadius.pill),
                boxShadow: palette.softShadow,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  LockBadge(key: lockKey, size: 30),
                  const SizedBox(width: 10),
                  Text(
                    'Unlock your year',
                    style: jakarta(
                      size: 14,
                      weight: FontWeight.w700,
                      color: AppColors.sun,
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

class _EmptyInsights extends StatelessWidget {
  const _EmptyInsights();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AppSpace.lg),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        children: [
          const MoodFace(mood: MoodType.calm, size: 120),
          const SizedBox(height: AppSpace.md),
          Text('Nothing to chart yet', style: AppText.heading(context)),
          const SizedBox(height: 4),
          Text(
            'Check in for a few days and your patterns show up here. '
            'To see it filled in right away, switch on demo data in Profile.',
            textAlign: TextAlign.center,
            style: AppText.muted(context, size: 13),
          ),
          const SizedBox(height: AppSpace.md),
          PillButton(
            label: 'Check in now',
            icon: Icons.arrow_forward_rounded,
            onTap: () => context.push(Routes.checkin),
          ),
        ],
      ),
    ).entrance(context, index: 1);
  }
}
