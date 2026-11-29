import 'package:flutter/material.dart';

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
