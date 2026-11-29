import 'package:flutter/material.dart';

import '../../app/tokens.dart';
import '../haptics.dart';
import '../motion.dart';
import 'doodles.dart';
import 'pressable_scale.dart';

/// The floating dark pill at the bottom: Home, History, a raised purple "+",
/// Insights and Profile.
class FloatingNav extends StatelessWidget {
  const FloatingNav({
    super.key,
    required this.currentIndex,
    required this.onSelect,
    required this.onAdd,
    this.showInsightsBadge = false,
    this.addOpen = false,
    this.invite = false,
  });

  /// 0 Home, 1 History, 2 Insights, 3 Profile.
  final int currentIndex;
  final ValueChanged<int> onSelect;

  /// Called with the centre of the "+" button in global coordinates, so the
  /// check-in screen can open with a circular reveal from that point.
  final ValueChanged<Offset> onAdd;
  final bool showInsightsBadge;

  /// Whether the check-in opened by "+" is showing. Turns the "+" into an x.
  final bool addOpen;

  /// Whether to draw attention to "+", e.g. while today has no check-in yet.
  /// A ring ripples out from the button every couple of seconds.
  final bool invite;

  static const barHeight = 68.0;
  static const _fabSize = 60.0;
  static const _fabRise = 14.0;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpace.md,
        0,
        AppSpace.md,
        AppSpace.md,
      ),
      child: SizedBox(
        height: barHeight + _fabRise,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final slot = constraints.maxWidth / 5;
            // Tabs 2 and 3 sit to the right of the "+" slot.
            final activeSlot = currentIndex < 2
                ? currentIndex
                : currentIndex + 1;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: barHeight,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: palette.card,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      boxShadow: palette.softShadow,
                    ),
                    child: Row(
                      children: [
                        _item(0, Icons.home_rounded, 'Home'),
                        _item(1, Icons.calendar_month_rounded, 'History'),
                        SizedBox(width: slot),
                        _item(
                          2,
                          Icons.insights_rounded,
                          'Insights',
                          badge: showInsightsBadge,
                        ),
                        _item(3, Icons.person_rounded, 'Profile'),
                      ],
                    ),
                  ),
                ),
                // The dot that slides under the active icon.
                AnimatedPositioned(
                  duration: Motion.page,
                  curve: Motion.springCurve,
                  left: slot * activeSlot + slot / 2 - 2.5,
                  bottom: 11,
                  child: const IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppColors.sun,
                        shape: BoxShape.circle,
                      ),
                      child: SizedBox.square(dimension: 5),
                    ),
                  ),
                ),
                Positioned(
                  left: slot * 2 + (slot - _fabSize) / 2,
                  bottom: (barHeight - _fabSize) / 2 + _fabRise,
                  child: _AddButton(
                    open: addOpen,
                    invite: invite,
                    onAdd: onAdd,
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _item(int index, IconData icon, String label, {bool badge = false}) {
    return Expanded(
      child: _NavItem(
        icon: icon,
        label: label,
        active: currentIndex == index,
        badge: badge,
        onTap: () => onSelect(index),
      ),
    );
  }
}

class _NavItem extends StatefulWidget {
  const _NavItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.badge,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final bool badge;
  final VoidCallback onTap;

  @override
  State<_NavItem> createState() => _NavItemState();
}

class _NavItemState extends State<_NavItem>
    with SingleTickerProviderStateMixin {
  late final AnimationController _bounce = AnimationController(
    vsync: this,
    duration: Motion.standard,
  );

  // 1 -> 1.25 -> 1
  static final _scale = TweenSequence<double>([
    TweenSequenceItem(
      tween: Tween(
        begin: 1.0,
        end: 1.25,
      ).chain(CurveTween(curve: Curves.easeOut)),
      weight: 40,
    ),
    TweenSequenceItem(
      tween: Tween(
        begin: 1.25,
        end: 1.0,
      ).chain(CurveTween(curve: Curves.easeInOut)),
      weight: 60,
    ),
  ]);

  @override
  void didUpdateWidget(_NavItem oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) _bounce.forward(from: 0);
  }

  @override
  void dispose() {
    _bounce.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Semantics(
      button: true,
      selected: widget.active,
      label: widget.label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {
          Haptics.selection();
          widget.onTap();
        },
        child: Center(
          child: ScaleTransition(
            scale: _scale.animate(_bounce),
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                TweenAnimationBuilder<Color?>(
                  duration: Motion.standard,
                  tween: ColorTween(
                    end: widget.active ? AppColors.primary : AppColors.muted,
                  ),
                  builder: (context, color, _) =>
                      Icon(widget.icon, size: 26, color: color),
                ),
                Positioned(
                  right: -3,
                  top: -2,
                  child: AnimatedScale(
                    scale: widget.badge ? 1 : 0,
                    duration: Motion.standard,
                    curve: Motion.springCurve,
                    child: Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        color: AppColors.badge,
                        shape: BoxShape.circle,
                        // A ring in the bar colour separates the dot from
                        // the icon it overlaps.
                        border: Border.all(color: palette.card, width: 2),
                      ),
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

class _AddButton extends StatefulWidget {
  const _AddButton({
    required this.open,
    required this.invite,
    required this.onAdd,
  });

  final bool open;
  final bool invite;
  final ValueChanged<Offset> onAdd;

  @override
  State<_AddButton> createState() => _AddButtonState();
}

class _AddButtonState extends State<_AddButton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ripple;

  @override
  void initState() {
    super.initState();
    _ripple = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(_AddButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final run = widget.invite && !widget.open && !context.reduceMotion;
    if (run && !_ripple.isAnimating) {
      _ripple.repeat();
    } else if (!run && _ripple.isAnimating) {
      _ripple.stop();
      _ripple.value = 0;
    }
  }

  @override
  void dispose() {
    _ripple.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final open = widget.open;
    final onAdd = widget.onAdd;
    return Stack(
      alignment: Alignment.center,
      clipBehavior: Clip.none,
      children: [
        // Sits behind the button and ripples outwards. The ripple takes the
        // first 60% of each cycle and rests for the remainder.
        Positioned(
          left: -FloatingNav._fabSize * 0.45,
          right: -FloatingNav._fabSize * 0.45,
          top: -FloatingNav._fabSize * 0.45,
          bottom: -FloatingNav._fabSize * 0.45,
          child: PulseRing(
            animation: _ripple.drive(CurveTween(curve: const Interval(0, 0.6))),
            color: AppColors.primary.withValues(alpha: 0.75),
            from: 0.5,
            to: 0.98,
          ),
        ),
        _button(context, open, onAdd),
      ],
    );
  }

  Widget _button(BuildContext context, bool open, ValueChanged<Offset> onAdd) {
    final palette = context.palette;
    return PressableScale(
      semanticLabel: 'New check-in',
      pressedScale: 0.9,
      onTap: () {
        Haptics.light();
        final box = context.findRenderObject()! as RenderBox;
        onAdd(box.localToGlobal(box.size.center(Offset.zero)));
      },
      child: Container(
        width: FloatingNav._fabSize,
        height: FloatingNav._fabSize,
        decoration: BoxDecoration(
          color: AppColors.primary,
          shape: BoxShape.circle,
          boxShadow: palette.softShadow,
        ),
        child: AnimatedRotation(
          // An eighth of a turn is 45 degrees: "+" becomes "x".
          turns: open ? 0.125 : 0,
          duration: Motion.page,
          curve: Motion.springCurve,
          child: const Icon(Icons.add_rounded, color: Colors.white, size: 32),
        ),
      ),
    );
  }
}
