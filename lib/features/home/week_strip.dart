import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../core/dates.dart';
import '../../core/face/mood_face.dart';
import '../../core/motion.dart';
import '../../core/widgets/entrance.dart';
import '../../core/widgets/pressable_scale.dart';
import '../../data/models/mood_type.dart';
import '../../data/pattern_calculator.dart';
import '../../data/providers.dart';

/// Monday to Sunday of the current week: a mini face in the day's mood
/// colour for every day with a check-in.
class WeekStrip extends ConsumerWidget {
  const WeekStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final today = dayOnly(ref.watch(clockProvider)());
    final byDay = ref.watch(entriesByDayProvider);
    final monday = addDays(today, -(today.weekday - 1));

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.sm,
        vertical: AppSpace.md,
      ),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Row(
        children: [
          for (var i = 0; i < 7; i++)
            Expanded(
              child:
                  _Day(
                    day: addDays(monday, i),
                    today: today,
                    mood: PatternCalculator.dominantMood(
                      byDay[dayKeyOf(addDays(monday, i))] ?? const [],
                    ),
                  ).entranceScale(
                    context,
                    from: 0.5,
                    index: i,
                    delay: const Duration(milliseconds: 240),
                  ),
            ),
        ],
      ),
    );
  }
}

class _Day extends StatelessWidget {
  const _Day({required this.day, required this.today, required this.mood});

  final DateTime day;
  final DateTime today;

  /// The day's dominant mood, or null without a check-in.
  final MoodType? mood;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isToday = isSameDay(day, today);
    final isFuture = day.isAfter(today);
    final moodType = mood;

    final empty = Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        color: palette.muted.withValues(alpha: isFuture ? 0.1 : 0.22),
        shape: BoxShape.circle,
      ),
    );
    final Widget dot;
    if (moodType != null) {
      dot = StaticMoodFace(mood: moodType, size: 36, simple: true);
    } else if (isToday && !context.reduceMotion) {
      // Today is still open: the empty dot breathes to say so.
      dot = empty
          .animate(onPlay: (controller) => controller.repeat(reverse: true))
          .scaleXY(
            begin: 0.86,
            end: 1.12,
            duration: const Duration(milliseconds: 1100),
            curve: Curves.easeInOut,
          );
    } else {
      dot = empty;
    }

    return PressableScale(
      onTap: moodType == null
          ? null
          : () => context.push(Routes.day(dayKeyOf(day))),
      semanticLabel: weekdayLong[day.weekday - 1],
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            weekdayShort[day.weekday - 1].substring(0, 1),
            style: jakarta(
              size: 11,
              weight: FontWeight.w700,
              color: isToday ? AppColors.primary : palette.muted,
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(height: 36, child: Center(child: dot)),
          const SizedBox(height: 6),
          // A small dot marks today.
          Container(
            width: 5,
            height: 5,
            decoration: BoxDecoration(
              color: isToday ? AppColors.primary : Colors.transparent,
              shape: BoxShape.circle,
            ),
          ),
        ],
      ),
    );
  }
}
