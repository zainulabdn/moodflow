import '../core/dates.dart';
import 'models/mood_entry.dart';
import 'models/mood_type.dart';

/// One day on the trend chart.
class DayPoint {
  const DayPoint({required this.day, this.score, this.mood, this.count = 0});

  final DateTime day;

  /// Average mood score for the day, or null when there was no check-in.
  final double? score;

  /// The day's dominant mood, or null when there was no check-in.
  final MoodType? mood;
  final int count;
}

/// "Your best day of the week".
class WeekdayInsight {
  const WeekdayInsight({
    required this.weekday,
    required this.average,
    required this.count,
  });

  /// 1 = Monday ... 7 = Sunday, like [DateTime.weekday].
  final int weekday;
  final double average;
  final int count;

  String get name => weekdayLong[weekday - 1];
}

/// "Your top mood-boosting activity".
class ActivityInsight {
  const ActivityInsight({
    required this.activity,
    required this.average,
    required this.lift,
    required this.count,
  });

  final String activity;

  /// Average score of entries that include the activity.
  final double average;

  /// How far [average] sits above the average of all the other entries.
  final double lift;
  final int count;
}

enum DayPart {
  morning('Morning', 5, 12),
  afternoon('Afternoon', 12, 17),
  evening('Evening', 17, 22),
  night('Night', 22, 5);

  const DayPart(this.label, this.startHour, this.endHour);

  final String label;
  final int startHour;
  final int endHour;

  static DayPart of(DateTime time) {
    final hour = time.hour;
    if (hour >= 5 && hour < 12) return morning;
    if (hour >= 12 && hour < 17) return afternoon;
    if (hour >= 17 && hour < 22) return evening;
    return night;
  }
}

/// "Mood by time of day".
class DayPartInsight {
  const DayPartInsight({required this.part, this.average, this.count = 0});

  final DayPart part;

  /// Null when there are no entries in this part of the day.
  final double? average;
  final int count;
}

/// Pure functions that turn entries into the numbers shown in the app.
/// Nothing here touches storage or the clock; "now" is always passed in.
abstract final class PatternCalculator {
  static Map<String, List<MoodEntry>> groupByDay(Iterable<MoodEntry> entries) {
    final days = <String, List<MoodEntry>>{};
    for (final entry in entries) {
      days.putIfAbsent(entry.dayKey, () => []).add(entry);
    }
    return days;
  }

  static double? averageScore(Iterable<MoodEntry> entries) {
    var total = 0.0;
    var count = 0;
    for (final entry in entries) {
      total += entry.mood.score;
      count++;
    }
    return count == 0 ? null : total / count;
  }

  /// The most frequent mood. A tie goes to the mood logged most recently.
  static MoodType? dominantMood(Iterable<MoodEntry> entries) {
    final counts = <MoodType, int>{};
    final latest = <MoodType, DateTime>{};
    for (final entry in entries) {
      counts[entry.mood] = (counts[entry.mood] ?? 0) + 1;
      final seen = latest[entry.mood];
      if (seen == null || entry.createdAt.isAfter(seen)) {
        latest[entry.mood] = entry.createdAt;
      }
    }
    MoodType? best;
    for (final mood in counts.keys) {
      if (best == null ||
          counts[mood]! > counts[best]! ||
          (counts[mood] == counts[best] &&
              latest[mood]!.isAfter(latest[best]!))) {
        best = mood;
      }
    }
    return best;
  }

  /// Entries from the last [days] calendar days, today included.
  static List<MoodEntry> lastDays(
    Iterable<MoodEntry> entries,
    DateTime now,
    int days,
  ) {
    final start = addDays(dayOnly(now), -(days - 1));
    final end = addDays(dayOnly(now), 1);
    return [
      for (final entry in entries)
        if (!entry.createdAt.isBefore(start) && entry.createdAt.isBefore(end))
          entry,
    ];
  }

  /// Consecutive days with a check-in, counting back from today. A streak
  /// stays alive through today: if today has no entry yet, counting starts
  /// from yesterday.
  static int streak(Iterable<MoodEntry> entries, DateTime now) {
    final days = {for (final entry in entries) entry.dayKey};
    var cursor = dayOnly(now);
    if (!days.contains(dayKeyOf(cursor))) cursor = addDays(cursor, -1);
    var count = 0;
    while (days.contains(dayKeyOf(cursor))) {
      count++;
      cursor = addDays(cursor, -1);
    }
    return count;
  }

  static int longestStreak(Iterable<MoodEntry> entries) {
    final days = {
      for (final entry in entries) dayOnly(entry.createdAt),
    }.toList()..sort();
    var best = 0;
    var run = 0;
    DateTime? previous;
    for (final day in days) {
      run = previous != null && isSameDay(addDays(previous, 1), day)
          ? run + 1
          : 1;
      if (run > best) best = run;
      previous = day;
    }
    return best;
  }

  /// One point per day for the last [days] days, oldest first. Days without
  /// a check-in have a null score.
  static List<DayPoint> trend(
    Iterable<MoodEntry> entries,
    DateTime now,
    int days,
  ) {
    final byDay = groupByDay(entries);
    final today = dayOnly(now);
    return [
      for (var i = days - 1; i >= 0; i--) _pointFor(addDays(today, -i), byDay),
    ];
  }

  static DayPoint _pointFor(DateTime day, Map<String, List<MoodEntry>> byDay) {
    final entries = byDay[dayKeyOf(day)];
    if (entries == null || entries.isEmpty) return DayPoint(day: day);
    return DayPoint(
      day: day,
      score: averageScore(entries),
      mood: dominantMood(entries),
      count: entries.length,
    );
  }

  /// How many entries each mood has. Moods with no entries are left out.
  static Map<MoodType, int> distribution(Iterable<MoodEntry> entries) {
    final counts = <MoodType, int>{};
    for (final entry in entries) {
      counts[entry.mood] = (counts[entry.mood] ?? 0) + 1;
    }
    return {
      for (final mood in MoodType.values)
        if (counts.containsKey(mood)) mood: counts[mood]!,
    };
  }

  /// The weekday with the highest average mood. Null without entries.
  static WeekdayInsight? bestWeekday(Iterable<MoodEntry> entries) {
    final totals = <int, double>{};
    final counts = <int, int>{};
    for (final entry in entries) {
      final weekday = entry.createdAt.weekday;
      totals[weekday] = (totals[weekday] ?? 0) + entry.mood.score;
      counts[weekday] = (counts[weekday] ?? 0) + 1;
    }
    WeekdayInsight? best;
    for (var weekday = 1; weekday <= 7; weekday++) {
      final count = counts[weekday];
      if (count == null) continue;
      final average = totals[weekday]! / count;
      if (best == null || average > best.average) {
        best = WeekdayInsight(weekday: weekday, average: average, count: count);
      }
    }
    return best;
  }

  /// The activity whose entries beat the rest by the widest margin. Only
  /// activities logged at least [minCount] times and with a positive lift
  /// count. Null when nothing qualifies.
  static ActivityInsight? topActivity(
    Iterable<MoodEntry> entries, {
    int minCount = 2,
  }) {
    final all = entries.toList();
    if (all.isEmpty) return null;

    final totals = <String, double>{};
    final counts = <String, int>{};
    var overall = 0.0;
    for (final entry in all) {
      overall += entry.mood.score;
      for (final activity in entry.activities.toSet()) {
        totals[activity] = (totals[activity] ?? 0) + entry.mood.score;
        counts[activity] = (counts[activity] ?? 0) + 1;
      }
    }

    ActivityInsight? best;
    for (final activity in counts.keys) {
      final count = counts[activity]!;
      if (count < minCount) continue;
      final average = totals[activity]! / count;
      final others = all.length - count;
      // Compare with entries that do not include the activity. If every
      // entry includes it there is nothing to compare against.
      final baseline = others == 0
          ? average
          : (overall - totals[activity]!) / others;
      final lift = average - baseline;
      if (lift <= 0) continue;
      if (best == null || lift > best.lift) {
        best = ActivityInsight(
          activity: activity,
          average: average,
          lift: lift,
          count: count,
        );
      }
    }
    return best;
  }

  /// Average mood for each part of the day, always in morning-to-night order.
  static List<DayPartInsight> byDayPart(Iterable<MoodEntry> entries) {
    final totals = <DayPart, double>{};
    final counts = <DayPart, int>{};
    for (final entry in entries) {
      final part = DayPart.of(entry.createdAt);
      totals[part] = (totals[part] ?? 0) + entry.mood.score;
      counts[part] = (counts[part] ?? 0) + 1;
    }
    return [
      for (final part in DayPart.values)
        if (counts[part] case final count?)
          DayPartInsight(
            part: part,
            average: totals[part]! / count,
            count: count,
          )
        else
          DayPartInsight(part: part),
    ];
  }

  static DayPartInsight? bestDayPart(Iterable<MoodEntry> entries) {
    DayPartInsight? best;
    for (final insight in byDayPart(entries)) {
      final average = insight.average;
      if (average == null) continue;
      if (best == null || average > best.average!) best = insight;
    }
    return best;
  }
}
