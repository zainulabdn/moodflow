import 'package:flutter_test/flutter_test.dart';
import 'package:moodflow/core/dates.dart';
import 'package:moodflow/data/models/mood_entry.dart';
import 'package:moodflow/data/models/mood_type.dart';
import 'package:moodflow/data/pattern_calculator.dart';
import 'package:moodflow/data/seed_data.dart';

/// Saturday 28 November 2026, 3 PM.
final now = DateTime(2026, 11, 28, 15);

var _id = 0;

/// An entry [daysAgo] days before [now], at [hour] o'clock.
MoodEntry entry(
  MoodType mood, {
  int daysAgo = 0,
  int hour = 10,
  List<String> activities = const [],
}) {
  final day = addDays(now, -daysAgo);
  return MoodEntry(
    id: 'e${_id++}',
    createdAt: DateTime(day.year, day.month, day.day, hour),
    mood: mood,
    energy: 3,
    activities: activities,
  );
}

void main() {
  group('streak', () {
    test('is zero without entries', () {
      expect(PatternCalculator.streak(const [], now), 0);
    });

    test('counts consecutive days ending today', () {
      final entries = [
        entry(MoodType.good),
        entry(MoodType.okay, daysAgo: 1),
        entry(MoodType.sad, daysAgo: 2),
      ];
      expect(PatternCalculator.streak(entries, now), 3);
    });

    test('stops at the first missing day', () {
      final entries = [
        entry(MoodType.good),
        entry(MoodType.okay, daysAgo: 1),
        // Day 2 is missing.
        entry(MoodType.sad, daysAgo: 3),
        entry(MoodType.sad, daysAgo: 4),
      ];
      expect(PatternCalculator.streak(entries, now), 2);
    });

    test('stays alive today when the last check-in was yesterday', () {
      final entries = [
        entry(MoodType.okay, daysAgo: 1),
        entry(MoodType.good, daysAgo: 2),
      ];
      expect(PatternCalculator.streak(entries, now), 2);
    });

    test('is broken once a full day was skipped', () {
      final entries = [entry(MoodType.okay, daysAgo: 2)];
      expect(PatternCalculator.streak(entries, now), 0);
    });

    test('counts a day once however many check-ins it has', () {
      final entries = [
        entry(MoodType.good, hour: 8),
        entry(MoodType.calm, hour: 13),
        entry(MoodType.great, hour: 21),
      ];
      expect(PatternCalculator.streak(entries, now), 1);
    });

    test('longestStreak finds the best run anywhere in the history', () {
      final entries = [
        entry(MoodType.good),
        // Gap at day 1.
        entry(MoodType.good, daysAgo: 2),
        entry(MoodType.good, daysAgo: 3),
        entry(MoodType.good, daysAgo: 4),
        // Gap at day 5.
        entry(MoodType.good, daysAgo: 6),
      ];
      expect(PatternCalculator.longestStreak(entries), 3);
      expect(PatternCalculator.longestStreak(const []), 0);
    });
  });

  group('lastDays', () {
    test('includes today and exactly the requested number of days', () {
      final entries = [
        entry(MoodType.good, hour: 23),
        entry(MoodType.good, daysAgo: 6, hour: 0),
        entry(MoodType.good, daysAgo: 7, hour: 23),
      ];
      final week = PatternCalculator.lastDays(entries, now, 7);
      expect(week, [entries[0], entries[1]]);
    });
  });

  group('trend', () {
    test('has one point per day, oldest first, with gaps left empty', () {
      final entries = [entry(MoodType.great), entry(MoodType.sad, daysAgo: 2)];
      final trend = PatternCalculator.trend(entries, now, 4);

      expect(trend, hasLength(4));
      expect(trend.first.day, DateTime(2026, 11, 25));
      expect(trend.last.day, DateTime(2026, 11, 28));
      expect(trend.map((p) => p.score), [
        null,
        MoodType.sad.score,
        null,
        MoodType.great.score,
      ]);
      expect(trend[0].mood, isNull);
      expect(trend[1].mood, MoodType.sad);
    });

    test('averages several check-ins on the same day', () {
      final entries = [
        entry(MoodType.great, hour: 9),
        entry(MoodType.okay, hour: 20),
      ];
      final today = PatternCalculator.trend(entries, now, 1).single;
      expect(today.score, closeTo(4.0, 1e-9));
      expect(today.count, 2);
    });
  });

  group('dominantMood', () {
    test('is the most frequent mood', () {
      final entries = [
        entry(MoodType.calm),
        entry(MoodType.sad),
        entry(MoodType.calm),
      ];
      expect(PatternCalculator.dominantMood(entries), MoodType.calm);
    });

    test('breaks a tie with the most recent mood', () {
      final entries = [
        entry(MoodType.sad, hour: 9),
        entry(MoodType.good, hour: 21),
      ];
      expect(PatternCalculator.dominantMood(entries), MoodType.good);
    });

    test('is null without entries', () {
      expect(PatternCalculator.dominantMood(const []), isNull);
    });
  });

  group('distribution', () {
    test('counts each mood and leaves out moods never logged', () {
      final entries = [
        entry(MoodType.sad),
        entry(MoodType.great),
        entry(MoodType.sad),
      ];
      final distribution = PatternCalculator.distribution(entries);
      expect(distribution, {MoodType.great: 1, MoodType.sad: 2});
      // In the app's fixed mood order, not in order of appearance.
      expect(distribution.keys, [MoodType.great, MoodType.sad]);
    });
  });

  group('bestWeekday', () {
    test('is the weekday with the highest average', () {
      // now is a Saturday: 0 days ago = Sat, 1 = Fri, 7 = previous Sat.
      final entries = [
        entry(MoodType.great),
        entry(MoodType.good, daysAgo: 7),
        entry(MoodType.sad, daysAgo: 1),
        entry(MoodType.okay, daysAgo: 5),
      ];
      final best = PatternCalculator.bestWeekday(entries)!;
      expect(best.weekday, DateTime.saturday);
      expect(best.name, 'Saturday');
      expect(best.count, 2);
      expect(best.average, closeTo((5.0 + 4.2) / 2, 1e-9));
    });

    test('is null without entries', () {
      expect(PatternCalculator.bestWeekday(const []), isNull);
    });
  });

  group('topActivity', () {
    test('picks the activity with the biggest lift over other entries', () {
      final entries = [
        entry(MoodType.great, activities: ['Exercise']),
        entry(MoodType.good, daysAgo: 1, activities: ['Exercise', 'Work']),
        entry(MoodType.sad, daysAgo: 2, activities: ['Work']),
        entry(MoodType.okay, daysAgo: 3, activities: ['Work']),
      ];
      final top = PatternCalculator.topActivity(entries)!;
      expect(top.activity, 'Exercise');
      expect(top.count, 2);
      // Exercise days average 4.6; the two days without it average 2.4.
      expect(top.average, closeTo(4.6, 1e-9));
      expect(top.lift, closeTo(2.2, 1e-9));
    });

    test('ignores activities logged fewer than minCount times', () {
      final entries = [
        entry(MoodType.great, activities: ['Travel']),
        entry(MoodType.sad, daysAgo: 1, activities: ['Work']),
        entry(MoodType.sad, daysAgo: 2, activities: ['Work']),
      ];
      // Travel has the best average but only one entry; Work drags mood
      // down, so nothing qualifies as a booster.
      expect(PatternCalculator.topActivity(entries), isNull);
    });

    test('is null when no activity beats the rest', () {
      final entries = [
        entry(MoodType.okay, activities: ['Work']),
        entry(MoodType.okay, daysAgo: 1, activities: ['Work']),
        entry(MoodType.okay, daysAgo: 2),
      ];
      expect(PatternCalculator.topActivity(entries), isNull);
    });
  });

  group('time of day', () {
    test('sorts hours into the right part of the day', () {
      DayPart at(int hour) => DayPart.of(DateTime(2026, 11, 28, hour));
      expect(at(4), DayPart.night);
      expect(at(5), DayPart.morning);
      expect(at(11), DayPart.morning);
      expect(at(12), DayPart.afternoon);
      expect(at(16), DayPart.afternoon);
      expect(at(17), DayPart.evening);
      expect(at(21), DayPart.evening);
      expect(at(22), DayPart.night);
      expect(at(0), DayPart.night);
    });

    test('averages per part and always returns all four parts in order', () {
      final entries = [
        entry(MoodType.sad, hour: 8),
        entry(MoodType.okay, hour: 9),
        entry(MoodType.great, hour: 19),
      ];
      final parts = PatternCalculator.byDayPart(entries);
      expect(parts.map((p) => p.part), DayPart.values);
      expect(parts[0].average, closeTo(2.4, 1e-9));
      expect(parts[0].count, 2);
      expect(parts[1].average, isNull);
      expect(parts[2].average, 5.0);
      expect(parts[3].count, 0);

      expect(PatternCalculator.bestDayPart(entries)!.part, DayPart.evening);
      expect(PatternCalculator.bestDayPart(const []), isNull);
    });
  });

  group('seed data', () {
    test('is the same every time for the same day', () {
      final first = SeedData.generate(now: now);
      final second = SeedData.generate(now: now);
      expect(first, second);
      expect(first, isNotEmpty);
    });

    test('covers the 30 days before today and leaves today free', () {
      final entries = SeedData.generate(now: now);
      final today = dayOnly(now);
      final oldest = addDays(today, -30);
      for (final seeded in entries) {
        expect(seeded.isSeed, isTrue);
        expect(seeded.createdAt.isBefore(today), isTrue);
        expect(seeded.createdAt.isBefore(oldest), isFalse);
        expect(seeded.energy, inInclusiveRange(1, 5));
      }
    });

    test('keeps the last week complete, so there is a streak to extend', () {
      final entries = SeedData.generate(now: now);
      expect(PatternCalculator.streak(entries, now), greaterThanOrEqualTo(7));
    });

    test('gives the pattern cards something to find', () {
      final entries = SeedData.generate(now: now);
      expect(PatternCalculator.bestWeekday(entries), isNotNull);
      expect(PatternCalculator.topActivity(entries), isNotNull);
      expect(PatternCalculator.distribution(entries).length, greaterThan(3));
    });
  });
}
