import 'package:flutter/material.dart';

import 'models/mood_type.dart';

/// A selectable chip on the check-in sheet.
class ChipOption {
  const ChipOption(this.label, this.icon);

  final String label;
  final IconData icon;
}

const activityOptions = [
  ChipOption('Work', Icons.work_outline_rounded),
  ChipOption('Exercise', Icons.directions_run_rounded),
  ChipOption('Outdoors', Icons.park_outlined),
  ChipOption('Reading', Icons.menu_book_rounded),
  ChipOption('Music', Icons.headphones_rounded),
  ChipOption('Cooking', Icons.restaurant_rounded),
  ChipOption('Gaming', Icons.sports_esports_outlined),
  ChipOption('Study', Icons.school_outlined),
  ChipOption('Rest', Icons.bedtime_outlined),
  ChipOption('Travel', Icons.flight_takeoff_rounded),
  ChipOption('Chores', Icons.cleaning_services_outlined),
  ChipOption('Creative', Icons.brush_outlined),
];

const peopleOptions = [
  ChipOption('Alone', Icons.person_outline_rounded),
  ChipOption('Partner', Icons.favorite_border_rounded),
  ChipOption('Family', Icons.home_outlined),
  ChipOption('Friends', Icons.groups_2_outlined),
  ChipOption('Coworkers', Icons.badge_outlined),
  ChipOption('Pets', Icons.pets_rounded),
  ChipOption('Strangers', Icons.public_rounded),
];

const energyLabels = ['Drained', 'Low', 'Steady', 'Lively', 'Buzzing'];

IconData iconForActivity(String label) {
  for (final option in activityOptions) {
    if (option.label == label) return option.icon;
  }
  return Icons.star_border_rounded;
}

/// A guided reflection: a short list of questions answered one at a time.
class ReflectionPrompt {
  const ReflectionPrompt({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.tag,
    required this.mood,
    required this.questions,
    this.tags = const [],
    this.premium = false,
  });

  final String id;
  final String title;
  final String subtitle;

  /// Text of the small pill on the tile, e.g. `3 MIN`.
  final String tag;

  /// Which character and colour the tile uses.
  final MoodType mood;
  final List<String> questions;

  /// Suggested tags offered while answering.
  final List<String> tags;
  final bool premium;
}

const _commonTags = ['work', 'family', 'health', 'sleep', 'money', 'friends'];

/// "FOR YOU" tiles on Home.
const guidedPrompts = [
  ReflectionPrompt(
    id: 'gratitude',
    title: 'Gratitude',
    subtitle: 'Notice what went right',
    tag: '3 MIN',
    mood: MoodType.great,
    questions: [
      'What is one thing you are grateful for today?',
      'Who made your day a little easier?',
      'What small moment do you want to remember?',
    ],
    tags: ['people', 'home', 'health', 'nature', 'food', 'luck'],
  ),
  ReflectionPrompt(
    id: 'stress',
    title: 'Stress',
    subtitle: 'Untangle a busy mind',
    tag: '4 MIN',
    mood: MoodType.anxious,
    questions: [
      'What is weighing on you most right now?',
      'Which part of it can you actually control?',
      'What is the smallest next step you could take?',
    ],
    tags: _commonTags,
  ),
  ReflectionPrompt(
    id: 'sleep',
    title: 'Sleep',
    subtitle: 'Wind down for the night',
    tag: '5 MIN',
    mood: MoodType.calm,
    premium: true,
    questions: [
      'What is still on your mind from today?',
      'What can wait until tomorrow?',
      'What would help your body relax right now?',
    ],
    tags: ['screens', 'caffeine', 'worry', 'noise', 'routine'],
  ),
  ReflectionPrompt(
    id: 'focus',
    title: 'Focus',
    subtitle: 'Pick the one thing',
    tag: '2 MIN',
    mood: MoodType.okay,
    premium: true,
    questions: [
      'What is the one thing that matters most today?',
      'What usually pulls you away from it?',
      'How will you know you are done?',
    ],
    tags: ['deadline', 'phone', 'meetings', 'energy', 'clarity'],
  ),
];
