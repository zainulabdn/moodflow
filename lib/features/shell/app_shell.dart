import 'package:flutter/material.dart';

import '../../core/motion.dart';

/// Keeps every tab alive, shows only the current one, and fades it in when
/// it is switched to.
class BranchStack extends StatelessWidget {
  const BranchStack({super.key, required this.index, required this.children});

  final int index;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        for (var i = 0; i < children.length; i++)
          _Branch(active: i == index, child: children[i]),
      ],
    );
  }
}

class _Branch extends StatefulWidget {
  const _Branch({required this.active, required this.child});

  final bool active;
  final Widget child;

  @override
  State<_Branch> createState() => _BranchState();
}

class _BranchState extends State<_Branch> with SingleTickerProviderStateMixin {
  late final AnimationController _enter = AnimationController(
    vsync: this,
    duration: Motion.standard,
    value: 1,
  );
  final _visits = ValueNotifier<int>(0);

  static final _slide = Tween(
    begin: const Offset(0, 0.02),
    end: Offset.zero,
  ).chain(CurveTween(curve: Motion.curve));

  @override
  void didUpdateWidget(_Branch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      _enter.forward(from: 0);
      _visits.value++;
    }
  }

  @override
  void dispose() {
    _enter.dispose();
    _visits.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Offstage(
      offstage: !widget.active,
      child: TickerMode(
        enabled: widget.active,
        child: BranchVisits(
          notifier: _visits,
          child: FadeTransition(
            opacity: _enter.drive(CurveTween(curve: Motion.curve)),
            child: SlideTransition(
              position: _enter.drive(_slide),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

/// How many times the surrounding tab has been switched to. Screens use it
/// as a key to replay their entrance animations on every visit.
class BranchVisits extends InheritedNotifier<ValueNotifier<int>> {
  const BranchVisits({
    super.key,
    required ValueNotifier<int> super.notifier,
    required super.child,
  });

  static int of(BuildContext context) {
    return context
            .dependOnInheritedWidgetOfExactType<BranchVisits>()
            ?.notifier
            ?.value ??
        0;
  }
}
