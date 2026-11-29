import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../core/face/mood_face.dart';
import '../../core/haptics.dart';
import '../../core/motion.dart';
import '../../core/widgets/bits.dart';
import '../../core/widgets/pressable_scale.dart';
import '../../data/catalog.dart';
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

/// The bottom sheet of the check-in screen: a dark header that peeks from
/// the bottom ("Choose your mood") with a white panel underneath, holding
/// the Mood / Energy / Activities / People tabs and the Save button.
class CheckinSheet extends StatefulWidget {
  const CheckinSheet({
    super.key,
    required this.progress,
    required this.bottomInset,
    required this.bleed,
    required this.selection,
    required this.saving,
    required this.onHeaderTap,
    required this.onMood,
    required this.onEnergy,
    required this.onActivity,
    required this.onPerson,
    required this.onSave,
  });

  /// 0 = collapsed (only the header peeks), 1 = fully open.
  final Animation<double> progress;

  /// System inset at the bottom of the screen.
  final double bottomInset;

  /// Extra height hanging below the screen edge; keeps the sheet solid when
  /// it overshoots upwards.
  final double bleed;
  final CheckinSelection selection;
  final bool saving;
  final VoidCallback onHeaderTap;
  final ValueChanged<MoodType> onMood;
  final ValueChanged<int> onEnergy;
  final ValueChanged<String> onActivity;
  final ValueChanged<String> onPerson;
  final VoidCallback onSave;

  /// Height of the dark header strip.
  static const headerHeight = 80.0;

  /// How much of the sheet shows while collapsed, above the system inset.
  static const peekHeight = 88.0;

  @override
  State<CheckinSheet> createState() => _CheckinSheetState();
}

class _CheckinSheetState extends State<CheckinSheet> {
  static const _tabs = ['Mood', 'Energy', 'Activities', 'People'];
  static const _titles = [
    'Choose your mood',
    'How is your energy?',
    'What have you been up to?',
    'Who are you with?',
  ];
  int _tab = 0;

  void _selectTab(int index) {
    if (index == _tab) return;
    Haptics.selection();
    setState(() => _tab = index);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.card,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(AppRadius.sheet),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _Header(
            title: _titles[_tab],
            progress: widget.progress,
            onTap: widget.onHeaderTap,
          ),
          Expanded(
            // While collapsed the white panel hides just below the screen
            // edge, so only the dark header peeks.
            child: AnimatedBuilder(
              animation: widget.progress,
              builder: (context, child) {
                final hidden = (1 - widget.progress.value).clamp(0.0, 1.0);
                return Transform.translate(
                  offset: Offset(0, hidden * (widget.bottomInset + 24)),
                  child: child,
                );
              },
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.sheet,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(AppRadius.sheet),
                  ),
                ),
                child: Padding(
                  padding: EdgeInsets.only(
                    bottom: widget.bleed + widget.bottomInset + AppSpace.md,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSpace.md,
                          AppSpace.md,
                          AppSpace.md,
                          AppSpace.sm,
                        ),
                        child: _TabBar(
                          tabs: _tabs,
                          index: _tab,
                          onSelect: _selectTab,
                        ),
                      ),
                      Expanded(
                        child: AnimatedSwitcher(
                          duration: Motion.standard,
                          switchInCurve: Motion.curve,
                          switchOutCurve: Motion.curve,
                          // Fill the panel so chips start at the top-left
                          // instead of floating in the middle.
                          layoutBuilder: (current, previous) => Stack(
                            fit: StackFit.expand,
                            children: [...previous, ?current],
                          ),
                          transitionBuilder: (child, animation) =>
                              FadeTransition(
                                opacity: animation,
                                child: SlideTransition(
                                  position: Tween(
                                    begin: const Offset(0.04, 0),
                                    end: Offset.zero,
                                  ).animate(animation),
                                  child: child,
                                ),
                              ),
                          child: SingleChildScrollView(
                            key: ValueKey(_tab),
                            padding: const EdgeInsets.fromLTRB(
                              AppSpace.lg,
                              AppSpace.sm,
                              AppSpace.lg,
                              AppSpace.md,
                            ),
                            child: Align(
                              alignment: Alignment.topLeft,
                              child: _chips(context),
                            ),
                          ),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpace.lg,
                        ),
                        child: PillButton(
                          label: 'Save check-in',
                          icon: Icons.check_rounded,
                          busy: widget.saving,
                          onTap: widget.onSave,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _chips(BuildContext context) {
    final selection = widget.selection;
    final children = switch (_tab) {
      0 => [
        for (final mood in MoodType.values)
          SelectChip(
            label: mood.label,
            selected: mood == selection.mood,
            onTap: () => widget.onMood(mood),
            leadingBuilder: (_) =>
                StaticMoodFace(mood: mood, size: 28, simple: true),
            leadingInset: 6,
          ),
      ],
      1 => [
        for (var level = 1; level <= 5; level++)
          SelectChip(
            label: energyLabels[level - 1],
            selected: level == selection.energy,
            onTap: () => widget.onEnergy(level),
            leadingBuilder: (color) => EnergyBars(level: level, color: color),
          ),
      ],
      2 => [
        for (final option in activityOptions)
          SelectChip(
            label: option.label,
            selected: selection.activities.contains(option.label),
            onTap: () => widget.onActivity(option.label),
            leadingBuilder: (color) =>
                Icon(option.icon, size: 18, color: color),
          ),
      ],
      _ => [
        for (final option in peopleOptions)
          SelectChip(
            label: option.label,
            selected: selection.people.contains(option.label),
            onTap: () => widget.onPerson(option.label),
            leadingBuilder: (color) =>
                Icon(option.icon, size: 18, color: color),
          ),
      ],
    };
    return Wrap(
      spacing: AppSpace.sm,
      runSpacing: AppSpace.sm,
      children: children,
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.title,
    required this.progress,
    required this.onTap,
  });

  final String title;
  final Animation<double> progress;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          height: CheckinSheet.headerHeight,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(28, 4, AppSpace.md, 0),
            child: Row(
              children: [
                Expanded(
                  child: AnimatedSwitcher(
                    duration: Motion.standard,
                    switchInCurve: Motion.curve,
                    switchOutCurve: Motion.curve,
                    layoutBuilder: (current, previous) => Stack(
                      alignment: Alignment.centerLeft,
                      children: [...previous, ?current],
                    ),
                    child: Text(
                      title,
                      key: ValueKey(title),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: jakarta(
                        size: 18,
                        weight: FontWeight.w700,
                        color: palette.onCard,
                      ),
                    ),
                  ),
                ),
                Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(
                    color: AppColors.sun,
                    shape: BoxShape.circle,
                  ),
                  // The arrow points right while collapsed and turns to
                  // point down once the sheet is open.
                  child: AnimatedBuilder(
                    animation: progress,
                    builder: (context, child) => Transform.rotate(
                      angle: progress.value.clamp(-0.2, 1.2) * 1.5708,
                      child: child,
                    ),
                    child: const Icon(
                      Icons.arrow_forward_rounded,
                      color: AppColors.ink,
                      size: 22,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TabBar extends StatelessWidget {
  const _TabBar({
    required this.tabs,
    required this.index,
    required this.onSelect,
  });

  final List<String> tabs;
  final int index;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SizedBox(
      height: 42,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth / tabs.length;
          return Stack(
            children: [
              // The pill that slides behind the selected tab.
              AnimatedPositioned(
                duration: Motion.page,
                curve: Motion.springCurve,
                left: width * index,
                top: 0,
                bottom: 0,
                width: width,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                ),
              ),
              Row(
                children: [
                  for (final (i, tab) in tabs.indexed)
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: i == index,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => onSelect(i),
                          child: Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: AnimatedDefaultTextStyle(
                                duration: Motion.micro,
                                style: jakarta(
                                  size: 13,
                                  weight: FontWeight.w700,
                                  color: i == index
                                      ? palette.text
                                      : palette.muted,
                                ),
                                child: Text(tab),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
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
