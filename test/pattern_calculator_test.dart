import 'package:flutter_test/flutter_test.dart';
import 'package:moodflow/core/dates.dart';
import 'package:moodflow/data/models/mood_entry.dart';
import 'package:moodflow/data/models/mood_type.dart';
import 'package:moodflow/data/pattern_calculator.dart';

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
}
