import 'package:flutter/material.dart';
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
import '../../core/widgets/entrance.dart';
import '../../core/widgets/pressable_scale.dart';
import '../../data/models/mood_entry.dart';
import '../../data/models/mood_type.dart';
import '../../data/pattern_calculator.dart';
import '../../data/providers.dart';
import '../shell/app_shell.dart';

/// Hero tag shared by a calendar day and its detail page.
String dayHeroTag(String dayKey) => 'day-$dayKey';

/// A month calendar with a face on every day that has a check-in, followed
/// by that month's days as a list.
class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  /// First day of the month on show. Null until first build reads the clock.
  DateTime? _month;
  int _direction = 1;

  void _shift(int months, DateTime current) {
    final shown = _month!;
    final next = DateTime(shown.year, shown.month + months);
    // Nothing to see in the future.
    if (next.isAfter(current)) return;
    Haptics.selection();
    setState(() {
      _direction = months;
      _month = next;
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final now = ref.watch(clockProvider)();
    final thisMonth = DateTime(now.year, now.month);
    final month = _month ??= thisMonth;
    final byDay = ref.watch(entriesByDayProvider);
    final visit = BranchVisits.of(context);

    final daysWithEntries = [
      for (
        var day = DateTime(month.year, month.month + 1, 0).day;
        day >= 1;
        day--
      )
        if (byDay[dayKeyOf(DateTime(month.year, month.month, day))]
            case final entries?)
          (DateTime(month.year, month.month, day), entries),
    ];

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
              Text('History', style: AppText.title(context)).entrance(context),
              const SizedBox(height: AppSpace.md),
              Row(
                children: [
                  Expanded(
                    child: AnimatedSwitcher(
                      duration: Motion.standard,
                      layoutBuilder: (current, previous) => Stack(
                        alignment: Alignment.centerLeft,
                        children: [...previous, ?current],
                      ),
                      child: Text(
                        '${monthLong[month.month - 1]} ${month.year}',
                        key: ValueKey(month),
                        style: AppText.heading(context),
                      ),
                    ),
                  ),
                  RoundIconButton(
                    icon: Icons.chevron_left_rounded,
                    label: 'Previous month',
                    size: 40,
                    onTap: () => _shift(-1, thisMonth),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  AnimatedOpacity(
                    duration: Motion.micro,
                    opacity: month == thisMonth ? 0.35 : 1,
                    child: RoundIconButton(
                      icon: Icons.chevron_right_rounded,
                      label: 'Next month',
                      size: 40,
                      onTap: month == thisMonth
                          ? null
                          : () => _shift(1, thisMonth),
                    ),
                  ),
                ],
              ).entrance(context, index: 1),
              const SizedBox(height: AppSpace.md),
              GestureDetector(
                // Swipe sideways to change month.
                onHorizontalDragEnd: (details) {
                  final velocity = details.primaryVelocity ?? 0;
                  if (velocity.abs() < 250) return;
                  _shift(velocity < 0 ? 1 : -1, thisMonth);
                },
                child: Container(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpace.sm,
                    AppSpace.md,
                    AppSpace.sm,
                    AppSpace.sm,
                  ),
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: BorderRadius.circular(AppRadius.card),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          for (final name in weekdayShort)
                            Expanded(
                              child: Text(
                                name.substring(0, 1),
                                textAlign: TextAlign.center,
                                style: AppText.label(context),
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpace.sm),
                      AnimatedSwitcher(
                        duration: Motion.page,
                        switchInCurve: Motion.curve,
                        switchOutCurve: Motion.curve,
                        transitionBuilder: (child, animation) {
                          // The new month slides in from the side it lies on.
                          final incoming =
                              child.key == ValueKey((month, visit));
                          final from = Offset(
                            (incoming ? 0.25 : -0.25) * _direction,
                            0,
                          );
                          return FadeTransition(
                            opacity: animation,
                            child: SlideTransition(
                              position: Tween(
                                begin: from,
                                end: Offset.zero,
                              ).animate(animation),
                              child: child,
                            ),
                          );
                        },
                        layoutBuilder: (current, previous) => Stack(
                          alignment: Alignment.topCenter,
                          children: [...previous, ?current],
                        ),
                        child: _MonthGrid(
                          // A new key on every visit replays the entrance.
                          key: ValueKey((month, visit)),
                          month: month,
                          today: now,
                          byDay: byDay,
                        ),
                      ),
                    ],
                  ),
                ),
              ).entrance(context, index: 2),
              const SizedBox(height: 28),
              SectionLabel(
                'Entries',
                trailing: Text(
                  '${daysWithEntries.length} ${daysWithEntries.length == 1 ? 'day' : 'days'}',
                  style: AppText.label(context),
                ),
              ),
              const SizedBox(height: 12),
              if (daysWithEntries.isEmpty)
                _EmptyMonth(isCurrent: month == thisMonth)
              else
                for (final (index, (day, entries)) in daysWithEntries.indexed)
                  _DayRow(
                    day: day,
                    entries: entries,
                  ).entrance(context, index: index.clamp(0, 6) + 3),
            ],
          ),
        ),
      ),
    );
  }
}

class _MonthGrid extends StatelessWidget {
  const _MonthGrid({
    super.key,
    required this.month,
    required this.today,
    required this.byDay,
  });

  final DateTime month;
  final DateTime today;
  final Map<String, List<MoodEntry>> byDay;

  @override
  Widget build(BuildContext context) {
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    // Monday-first: blank cells before the 1st.
    final lead = month.weekday - 1;
    final rows = ((lead + daysInMonth) / 7).ceil();

    return Column(
      children: [
        for (var row = 0; row < rows; row++)
          Row(
            children: [
              for (var col = 0; col < 7; col++)
                Expanded(
                  child: _cell(context, row * 7 + col - lead + 1, daysInMonth),
                ),
            ],
          ),
      ],
    );
  }

  Widget _cell(BuildContext context, int dayNumber, int daysInMonth) {
    if (dayNumber < 1 || dayNumber > daysInMonth) {
      return const SizedBox(height: _DayCell.height);
    }
    final day = DateTime(month.year, month.month, dayNumber);
    final entries = byDay[dayKeyOf(day)];
    return _DayCell(
      day: day,
      mood: entries == null ? null : PatternCalculator.dominantMood(entries),
      isToday: isSameDay(day, today),
      isFuture: day.isAfter(today),
    ).entranceScale(
      context,
      from: 0.6,
      delay: Duration(milliseconds: 12 * dayNumber),
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.mood,
    required this.isToday,
    required this.isFuture,
  });

  final DateTime day;
  final MoodType? mood;
  final bool isToday;
  final bool isFuture;

  static const height = 58.0;
  static const _faceSize = 34.0;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final dayKey = dayKeyOf(day);
    final mood = this.mood;

    final face = mood == null
        ? Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: palette.muted.withValues(alpha: isFuture ? 0.08 : 0.2),
              shape: BoxShape.circle,
            ),
          )
        : Hero(
            tag: dayHeroTag(dayKey),
            child: StaticMoodFace(mood: mood, size: _faceSize, simple: true),
          );

    return PressableScale(
      onTap: mood == null ? null : () => context.push(Routes.day(dayKey)),
      semanticLabel: mood == null
          ? formatDayLong(day)
          : '${formatDayLong(day)}, ${mood.label}',
      child: SizedBox(
        height: height,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              height: _faceSize,
              child: Center(child: face),
            ),
            const SizedBox(height: 3),
            Text(
              '${day.day}',
              style: jakarta(
                size: 10,
                weight: isToday ? FontWeight.w800 : FontWeight.w600,
                color: isToday ? AppColors.primary : palette.muted,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DayRow extends StatelessWidget {
  const _DayRow({required this.day, required this.entries});

  final DateTime day;
  final List<MoodEntry> entries;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final mood = PatternCalculator.dominantMood(entries)!;
    final note = entries
        .map((entry) => entry.note)
        .whereType<String>()
        .map((note) => note.replaceAll(RegExp(r'Q: [^\n]*\n'), ''))
        .firstOrNull;
    final detail =
        note?.replaceAll('\n', ' ') ??
        {for (final entry in entries) ...entry.activities}.take(3).join(', ');

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: PressableScale(
        onTap: () => context.push(Routes.day(dayKeyOf(day))),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(AppRadius.tile),
          ),
          child: Row(
            children: [
              StaticMoodFace(mood: mood, size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${mood.label} · ${formatDayShort(day)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: jakarta(
                        size: 15,
                        weight: FontWeight.w700,
                        color: palette.text,
                      ),
                    ),
                    if (detail.isNotEmpty)
                      Text(
                        detail,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.muted(context, size: 12),
                      ),
                  ],
                ),
              ),
              if (entries.length > 1) ...[
                const SizedBox(width: AppSpace.sm),
                TagPill('${entries.length}×'),
              ],
              const SizedBox(width: 4),
              Icon(Icons.chevron_right_rounded, color: palette.muted, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyMonth extends StatelessWidget {
  const _EmptyMonth({required this.isCurrent});

  final bool isCurrent;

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
          const StaticMoodFace(mood: MoodType.calm, size: 72),
          const SizedBox(height: 12),
          Text('No check-ins this month', style: AppText.heading(context)),
          const SizedBox(height: 4),
          Text(
            isCurrent
                ? 'Tap + to add your first one.'
                : 'Swipe the calendar to look at another month.',
            textAlign: TextAlign.center,
            style: AppText.muted(context, size: 13),
          ),
        ],
      ),
    ).entrance(context, index: 3);
  }
}
