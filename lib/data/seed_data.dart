import 'dart:math';

import '../core/dates.dart';
import 'models/mood_entry.dart';
import 'models/mood_type.dart';

/// Fake check-ins for demos, so Insights and History have something to show.
abstract final class SeedData {
  /// Entries for the [days] days before today. Today is left empty on
  /// purpose so the demo can still do a real check-in.
  ///
  /// The same [seed] always gives the same entries. Weekends lean happier
  /// and exercise, friends and time outdoors lift the mood, so the pattern
  /// cards have real patterns to find.
  static List<MoodEntry> generate({
    required DateTime now,
    int days = 30,
    int seed = 7,
  }) {
    final random = Random(seed);
    final today = dayOnly(now);
    final entries = <MoodEntry>[];
    var counter = 0;

    for (var back = days; back >= 1; back--) {
      final day = addDays(today, -back);
      // A few missed days keep the calendar from looking suspiciously
      // perfect. The most recent eleven days are complete, so there is a
      // believable streak for today's check-in to extend.
      if (_missedDays.contains(back)) continue;

      final count = random.nextDouble() < 0.35 ? 2 : 1;
      final hours = count == 2
          ? [8 + random.nextInt(3), 18 + random.nextInt(4)]
          : [
              random.nextBool()
                  ? 8 + random.nextInt(3)
                  : 18 + random.nextInt(4),
            ];

      for (final hour in hours) {
        final activities = _pick(random, _activities, 1 + random.nextInt(3));
        var people = _pick(random, _people, 1 + random.nextInt(2));
        // Nobody is alone and with company at the same time.
        if (people.contains('Alone')) people = const ['Alone'];

        var valence = 3.1 + (random.nextDouble() - 0.5) * 2.8;
        if (day.weekday >= DateTime.saturday) valence += 0.7;
        if (day.weekday == DateTime.monday) valence -= 0.6;
        if (hour >= 17) valence += 0.25;
        if (activities.contains('Exercise')) valence += 0.9;
        if (activities.contains('Outdoors')) valence += 0.5;
        if (activities.contains('Work')) valence -= 0.35;
        if (activities.contains('Chores')) valence -= 0.2;
        if (people.contains('Friends')) valence += 0.5;

        final mood = _moodFor(valence, random);
        entries.add(
          MoodEntry(
            id: '${MoodEntry.seedPrefix}${counter++}',
            createdAt: DateTime(
              day.year,
              day.month,
              day.day,
              hour,
              random.nextInt(60),
            ),
            mood: mood,
            energy: (valence.round() + random.nextInt(2) - 1).clamp(1, 5),
            activities: activities,
            people: people,
            note: random.nextDouble() < 0.4 ? _noteFor(mood, random) : null,
          ),
        );
      }
    }
    return entries;
  }

  /// Days (counted back from today) without any check-in.
  static const _missedDays = {12, 19, 20, 27};

  static const _activities = [
    'Work',
    'Work',
    'Exercise',
    'Outdoors',
    'Reading',
    'Music',
    'Cooking',
    'Rest',
    'Chores',
    'Study',
  ];

  static const _people = [
    'Alone',
    'Partner',
    'Family',
    'Friends',
    'Coworkers',
    'Pets',
  ];

  static List<String> _pick(Random random, List<String> from, int count) {
    final picked = <String>{};
    while (picked.length < count) {
      picked.add(from[random.nextInt(from.length)]);
    }
    return picked.toList()..sort();
  }

  static MoodType _moodFor(double valence, Random random) {
    if (valence >= 4.5) return MoodType.great;
    if (valence >= 3.9) return MoodType.good;
    if (valence >= 3.4) return MoodType.calm;
    if (valence >= 2.6) return MoodType.okay;
    if (valence >= 1.7) {
      return random.nextBool() ? MoodType.sad : MoodType.anxious;
    }
    return MoodType.angry;
  }

  static String _noteFor(MoodType mood, Random random) {
    final notes = switch (mood) {
      MoodType.great => [
        'Everything clicked today. Want to remember this one.',
        'Long walk, good talk, great food.',
      ],
      MoodType.good => [
        'Got through my list and still had energy left.',
        'A slow morning made the whole day better.',
      ],
      MoodType.calm => [
        'Quiet day. Nothing to fix, nothing to chase.',
        'Tea, a book and an early night.',
      ],
      MoodType.okay => [
        'Nothing special, nothing wrong.',
        'A bit flat, but fine.',
      ],
      MoodType.sad => ['Missing people today.', 'Low energy and not sure why.'],
      MoodType.anxious => [
        'Too many open loops. Wrote them all down.',
        'Could not switch off after work.',
      ],
      MoodType.angry => [
        'Plans changed last minute again.',
        'Felt unheard in that meeting.',
      ],
    };
    return notes[random.nextInt(notes.length)];
  }
}
