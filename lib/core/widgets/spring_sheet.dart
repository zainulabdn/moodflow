import 'package:flutter/material.dart';

import '../../app/tokens.dart';
import '../motion.dart';

/// Shows [builder] in a bottom sheet with the app's sheet physics: it follows
/// the finger, rubber-bands when pulled up past its resting place, and snaps
/// open or shut depending on how fast and how far it was dragged.
Future<T?> showSpringSheet<T>(
  BuildContext context, {
  required WidgetBuilder builder,
}) {
  return Navigator.of(
    context,
    rootNavigator: true,
  ).push<T>(_SpringSheetRoute<T>(builder: builder));
}

class _SpringSheetRoute<T> extends PopupRoute<T> {
  _SpringSheetRoute({required this.builder});

  final WidgetBuilder builder;

  @override
  Color? get barrierColor => AppColors.ink.withValues(alpha: 0.5);

  @override
  bool get barrierDismissible => true;

  @override
  String? get barrierLabel => 'Close';

  @override
  Duration get transitionDuration => Motion.page;

  @override
  Duration get reverseTransitionDuration => Motion.standard;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    return _SpringSheet(
      animation: animation,
      controller: controller!,
      child: Builder(builder: builder),
    );
  }
}

class _SpringSheet extends StatefulWidget {
  const _SpringSheet({
    required this.animation,
    required this.controller,
    required this.child,
  });

  final Animation<double> animation;

  /// The route's own controller: 0 is off screen, 1 is fully open.
  final AnimationController controller;
  final Widget child;

  @override
  State<_SpringSheet> createState() => _SpringSheetState();
}

class _SpringSheetState extends State<_SpringSheet>
    with SingleTickerProviderStateMixin {
  /// How far the sheet is stretched above its resting place, in pixels.
  late final AnimationController _stretch = AnimationController.unbounded(
    vsync: this,
  );
  final _sheetKey = GlobalKey();

  /// Once the user has dragged, the sheet tracks the controller 1:1 instead
  /// of through the entrance curve, so it stays under the finger.
  bool _dragged = false;
  double _rawStretch = 0;

  double get _height => _sheetKey.currentContext?.size?.height ?? 1;

  /// 0 = hidden below the screen, 1 = resting, above 1 = entrance overshoot.
  double get _position {
    final value = widget.animation.value;
    if (_dragged || context.reduceMotion) return value;
    return widget.animation.status == AnimationStatus.reverse
        ? Curves.easeOutCubic.transform(value)
        : Motion.springCurve.transform(value);
  }

  void _onDragStart(DragStartDetails details) {
    _dragged = true;
    _stretch.stop();
    _rawStretch = _stretch.value;
  }

  void _onDragUpdate(DragUpdateDetails details) {
    final dy = details.primaryDelta ?? 0;
    final controller = widget.controller;
    if (controller.value >= 1 && (dy < 0 || _rawStretch > 0)) {
      // Pulling up past the top: follow with growing resistance.
      _rawStretch = (_rawStretch - dy).clamp(0.0, double.infinity);
      _stretch.value = rubberBand(_rawStretch, _height);
    } else {
      controller.value -= dy / _height;
    }
  }

  void _onDragEnd(DragEndDetails details) {
    final velocity = details.primaryVelocity ?? 0;
    if (_stretch.value > 0) {
      _rawStretch = 0;
      _stretch.springTo(0, velocity: -velocity);
    }
    final controller = widget.controller;
    if (controller.value >= 1) return;
    // A quick flick down closes it; otherwise the halfway point decides.
    final close =
        velocity > 700 || (velocity > -700 && controller.value < 0.55);
    if (close) {
      Navigator.of(context).pop();
    } else {
      controller.animateTo(1, duration: Motion.standard, curve: Motion.curve);
    }
  }

  @override
  void dispose() {
    _stretch.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final media = MediaQuery.of(context);
    final maxHeight = media.size.height - media.padding.top - AppSpace.lg;

    return Align(
      alignment: Alignment.bottomCenter,
      child: AnimatedBuilder(
        animation: Listenable.merge([widget.animation, _stretch]),
        builder: (context, child) {
          return FractionalTranslation(
            translation: Offset(0, 1 - _position),
            child: Transform.translate(
              offset: Offset(0, -_stretch.value),
              child: child,
            ),
          );
        },
        child: GestureDetector(
          onVerticalDragStart: _onDragStart,
          onVerticalDragUpdate: _onDragUpdate,
          onVerticalDragEnd: _onDragEnd,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              // Extra sheet colour below the bottom edge, so stretching or
              // overshooting upwards never opens a gap.
              Positioned(
                left: 0,
                right: 0,
                bottom: -200,
                height: 201,
                child: ColoredBox(color: palette.sheet),
              ),
              Material(
                key: _sheetKey,
                color: palette.sheet,
                clipBehavior: Clip.antiAlias,
                shape: const RoundedRectangleBorder(
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(AppRadius.sheet),
                  ),
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight: maxHeight,
                    minWidth: double.infinity,
                  ),
                  child: SafeArea(
                    top: false,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const SizedBox(height: 12),
                        Container(
                          width: 44,
                          height: 5,
                          decoration: BoxDecoration(
                            color: palette.muted.withValues(alpha: 0.4),
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                        ),
                        Flexible(child: widget.child),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
