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

/// "POPULAR NOW" grid on Home.
const popularPrompts = [
  ReflectionPrompt(
    id: 'small-win',
    title: 'A small win',
    subtitle: 'Celebrate something tiny',
    tag: 'QUICK',
    mood: MoodType.good,
    questions: [
      'What is one small thing you did well today?',
      'How did it feel when you finished it?',
    ],
    tags: _commonTags,
  ),
  ReflectionPrompt(
    id: 'letting-go',
    title: 'Letting go',
    subtitle: 'Put one worry down',
    tag: 'CALM',
    mood: MoodType.calm,
    questions: [
      'What are you holding on to that you could put down?',
      'What would change if you let it go?',
    ],
    tags: _commonTags,
  ),
  ReflectionPrompt(
    id: 'future-me',
    title: 'Dear future me',
    subtitle: 'A note for next month',
    tag: 'DEEP',
    mood: MoodType.sad,
    premium: true,
    questions: [
      'What do you hope is different a month from now?',
      'What would you like your future self to remember about today?',
      'What promise can you make to yourself?',
    ],
    tags: ['goals', 'habits', 'health', 'love', 'career'],
  ),
  ReflectionPrompt(
    id: 'body-check',
    title: 'Body check',
    subtitle: 'Listen to how you feel',
    tag: 'QUICK',
    mood: MoodType.okay,
    questions: [
      'Where in your body do you feel today the most?',
      'What does that part of you need?',
    ],
    tags: ['tired', 'tense', 'rested', 'hungry', 'restless'],
  ),
  ReflectionPrompt(
    id: 'boundaries',
    title: 'Saying no',
    subtitle: 'Protect your energy',
    tag: 'DEEP',
    mood: MoodType.angry,
    premium: true,
    questions: [
      'What did you say yes to that you wanted to refuse?',
      'What stopped you from saying no?',
      'How could you say it kindly next time?',
    ],
    tags: _commonTags,
  ),
  ReflectionPrompt(
    id: 'bright-side',
    title: 'Bright side',
    subtitle: 'Find the good in today',
    tag: 'UPLIFT',
    mood: MoodType.great,
    questions: [
      'What was the best part of your day?',
      'What are you looking forward to tomorrow?',
    ],
    tags: ['people', 'weather', 'food', 'progress', 'rest'],
  ),
];

/// The follow-up shown right after a check-in. Questions depend on the mood.
ReflectionPrompt checkinPrompt(MoodType mood) {
  final second = switch (mood) {
    MoodType.great ||
    MoodType.good => 'How can you get more of this into your week?',
    MoodType.calm => 'What helped you feel settled today?',
    MoodType.okay => 'What would make tomorrow a little better?',
    MoodType.sad => 'What is one kind thing you can do for yourself today?',
    MoodType.anxious => 'What would help you feel a bit safer right now?',
    MoodType.angry => 'What do you need that you are not getting?',
  };
  return ReflectionPrompt(
    id: checkinPromptId,
    title: 'Daily check-in',
    subtitle: 'A moment to reflect',
    tag: 'TODAY',
    mood: mood,
    questions: ['What made you feel this way?', second],
    tags: _commonTags,
  );
}

const checkinPromptId = 'checkin';

ReflectionPrompt? promptById(String id) {
  for (final prompt in [...guidedPrompts, ...popularPrompts]) {
    if (prompt.id == id) return prompt;
  }
  return null;
}
