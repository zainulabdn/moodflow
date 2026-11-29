import 'package:flutter/material.dart';

import '../motion.dart';

/// Shrinks its child to 0.96 while pressed and springs back on release.
/// Wrap anything tappable in this: tiles, chips, buttons.
class PressableScale extends StatefulWidget {
  const PressableScale({
    super.key,
    required this.child,
    this.onTap,
    this.pressedScale = 0.96,
    this.semanticLabel,
  });

  final Widget child;
  final VoidCallback? onTap;
  final double pressedScale;
  final String? semanticLabel;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale>
    with SingleTickerProviderStateMixin {
  late final AnimationController _scale = AnimationController.unbounded(
    vsync: this,
    value: 1,
  );

  void _press(TapDownDetails details) {
    if (widget.onTap == null || context.reduceMotion) return;
    _scale.animateTo(
      widget.pressedScale,
      duration: Motion.micro,
      curve: Curves.easeOut,
    );
  }

  void _release() {
    if (context.reduceMotion) {
      _scale.value = 1;
    } else {
      _scale.springTo(1);
    }
  }

  @override
  void dispose() {
    _scale.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: widget.onTap != null,
      label: widget.semanticLabel,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _press,
        onTapUp: (_) => _release(),
        onTapCancel: _release,
        onTap: widget.onTap,
        child: ScaleTransition(scale: _scale, child: widget.child),
      ),
    );
  }
}
