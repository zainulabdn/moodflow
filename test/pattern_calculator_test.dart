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
}
