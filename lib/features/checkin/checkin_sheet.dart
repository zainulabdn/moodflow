import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../core/motion.dart';
import '../../core/widgets/pressable_scale.dart';
import '../../data/models/mood_type.dart';

/// What the check-in sheet shows and reports back. The screen owns the
/// state; the sheet only draws it.
class CheckinSelection {
  const CheckinSelection({
    required this.mood,
    required this.energy,
    required this.activities,
    required this.people,
  });

  final MoodType mood;
  final int energy;
  final Set<String> activities;
  final Set<String> people;
}

/// A selectable pill. Selected chips invert: dark on light in light mode,
/// light on dark in dark mode.
class SelectChip extends StatelessWidget {
  const SelectChip({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.leadingBuilder,
    this.leadingInset = 14,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// Builds the icon in front of the label, given the current text colour.
  final Widget Function(Color color)? leadingBuilder;

  /// Left padding. Smaller when the leading widget is a round face that
  /// should hug the edge of the pill.
  final double leadingInset;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final foreground = selected ? palette.bg : palette.text;
    return PressableScale(
      onTap: onTap,
      child: Semantics(
        selected: selected,
        child: AnimatedContainer(
          duration: Motion.micro,
          curve: Motion.curve,
          height: 40,
          padding: EdgeInsets.only(left: leadingInset, right: 16),
          decoration: BoxDecoration(
            color: selected ? palette.text : palette.surface,
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (leadingBuilder != null) ...[
                leadingBuilder!(foreground),
                const SizedBox(width: 8),
              ],
              Text(
                label,
                style: jakarta(
                  size: 13,
                  weight: FontWeight.w700,
                  color: foreground,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Five little bars, [level] of them filled. The energy icon.
class EnergyBars extends StatelessWidget {
  const EnergyBars({
    super.key,
    required this.level,
    required this.color,
    this.height = 16,
  });

  final int level;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 1; i <= 5; i++)
          Container(
            width: 3,
            height: height * (0.2 + 0.16 * i),
            margin: EdgeInsets.only(right: i == 5 ? 0 : 2),
            decoration: BoxDecoration(
              color: color.withValues(alpha: i <= level ? 1 : 0.25),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
      ],
    );
  }
}
