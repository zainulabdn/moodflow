import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../motion.dart';
import 'pressable_scale.dart';

/// Small black pill with white uppercase text, for the top-left of a tile.
class TagPill extends StatelessWidget {
  const TagPill(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        text.toUpperCase(),
        style: jakarta(
          size: 9,
          weight: FontWeight.w800,
          color: Colors.white,
          letterSpacing: 0.8,
        ),
      ),
    );
  }
}

/// Small purple lock for premium items. Call [LockBadgeState.shake] through
/// a [GlobalKey] to rattle it before opening the paywall.
class LockBadge extends StatefulWidget {
  const LockBadge({super.key, this.size = 26});

  final double size;

  @override
  State<LockBadge> createState() => LockBadgeState();
}

class LockBadgeState extends State<LockBadge>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 380),
  );

  /// Rattles the lock. Completes when the shake is over.
  Future<void> shake() async {
    if (context.reduceMotion) return;
    await _shake.forward(from: 0).orCancel.catchError((Object _) {});
  }

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _shake,
      builder: (context, child) {
        // A decaying wiggle: three swings that die out.
        final t = _shake.value;
        final angle = math.sin(t * math.pi * 6) * 0.38 * (1 - t);
        return Transform.rotate(angle: angle, child: child);
      },
      child: Container(
        width: widget.size,
        height: widget.size,
        decoration: const BoxDecoration(
          color: AppColors.primary,
          shape: BoxShape.circle,
        ),
        child: Icon(
          Icons.lock_rounded,
          size: widget.size * 0.54,
          color: Colors.white,
        ),
      ),
    );
  }
}

/// A slow highlight band that sweeps across locked tiles.
///
/// This is a flat, hard-edged stripe rather than a gradient shimmer, to stay
/// with the app's flat-colour look.
class ShimmerSweep extends StatefulWidget {
  const ShimmerSweep({
    super.key,
    required this.child,
    this.enabled = true,
    this.borderRadius = AppRadius.tile,
  });

  final Widget child;
  final bool enabled;
  final double borderRadius;

  @override
  State<ShimmerSweep> createState() => _ShimmerSweepState();
}

class _ShimmerSweepState extends State<ShimmerSweep>
    with SingleTickerProviderStateMixin {
  late final AnimationController _sweep = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3600),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(ShimmerSweep oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  void _sync() {
    final run = widget.enabled && !context.reduceMotion;
    if (run && !_sweep.isAnimating) {
      _sweep.repeat();
    } else if (!run && _sweep.isAnimating) {
      _sweep.stop();
    }
  }

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    return Stack(
      children: [
        widget.child,
        Positioned.fill(
          child: IgnorePointer(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(widget.borderRadius),
              child: RepaintBoundary(
                child: CustomPaint(painter: _SweepPainter(_sweep)),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _SweepPainter extends CustomPainter {
  _SweepPainter(this.progress) : super(repaint: progress);

  final Animation<double> progress;

  @override
  void paint(Canvas canvas, Size size) {
    // The band crosses during the first 45% of the loop and rests for the
    // remainder, which is what makes the sweep feel slow and occasional.
    final t = (progress.value / 0.45).clamp(0.0, 1.0);
    if (t <= 0 || t >= 1) return;
    final eased = Curves.easeInOut.transform(t);
    final band = size.width * 0.34;
    final lean = size.height * 0.5;
    final x = -band - lean + (size.width + band + lean * 2) * eased;
    final paint = Paint()..color = Colors.white.withValues(alpha: 0.26);
    canvas.drawPath(
      Path()
        ..moveTo(x + lean, 0)
        ..lineTo(x + lean + band, 0)
        ..lineTo(x + band, size.height)
        ..lineTo(x, size.height)
        ..close(),
      paint,
    );
  }

  @override
  bool shouldRepaint(_SweepPainter oldDelegate) => false;
}

/// A number that counts up from zero when it first appears and whenever
/// [value] changes.
class CountUp extends StatelessWidget {
  const CountUp({
    super.key,
    required this.value,
    required this.style,
    this.decimals = 0,
    this.suffix = '',
    this.duration = const Duration(milliseconds: 800),
  });

  final double value;
  final TextStyle style;
  final int decimals;
  final String suffix;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    if (context.reduceMotion) {
      return Text('${value.toStringAsFixed(decimals)}$suffix', style: style);
    }
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: duration,
      curve: Motion.curve,
      builder: (context, shown, _) =>
          Text('${shown.toStringAsFixed(decimals)}$suffix', style: style),
    );
  }
}

/// A number that flips up to its new value, like a split-flap board.
class FlipNumber extends StatelessWidget {
  const FlipNumber({super.key, required this.value, required this.style});

  final int value;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final text = Text('$value', key: ValueKey(value), style: style);
    if (context.reduceMotion) return text;
    return AnimatedSwitcher(
      duration: Motion.page,
      switchInCurve: Motion.curve,
      switchOutCurve: Motion.curve,
      transitionBuilder: (child, animation) {
        final incoming = child.key == ValueKey(value);
        return AnimatedBuilder(
          animation: animation,
          builder: (context, child) {
            final t = animation.value;
            // New number rises from below; old one leaves upwards.
            final shift = (1 - t) * (incoming ? 18 : -18);
            final angle = (1 - t) * (incoming ? -1.2 : 1.2);
            return Opacity(
              opacity: t.clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(0, shift),
                child: Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.identity()
                    ..setEntry(3, 2, 0.003)
                    ..rotateX(angle),
                  child: child,
                ),
              ),
            );
          },
          child: child,
        );
      },
      child: text,
    );
  }
}

/// Round icon button on a soft surface.
class RoundIconButton extends StatelessWidget {
  const RoundIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    required this.label,
    this.background,
    this.foreground,
    this.size = 44,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final String label;
  final Color? background;
  final Color? foreground;
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return PressableScale(
      semanticLabel: label,
      pressedScale: 0.9,
      onTap: onTap,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          color: background ?? palette.surface,
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: size * 0.5, color: foreground ?? palette.text),
      ),
    );
  }
}

/// The main call-to-action: a full-width pill.
class PillButton extends StatelessWidget {
  const PillButton({
    super.key,
    required this.label,
    required this.onTap,
    this.background,
    this.foreground,
    this.icon,
    this.busy = false,
  });

  final String label;
  final VoidCallback? onTap;
  final Color? background;
  final Color? foreground;
  final IconData? icon;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final fg = foreground ?? AppColors.sun;
    return PressableScale(
      onTap: busy ? null : onTap,
      semanticLabel: label,
      child: AnimatedOpacity(
        duration: Motion.micro,
        opacity: onTap == null && !busy ? 0.5 : 1,
        child: Container(
          height: 56,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: background ?? palette.card,
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          child: busy
              ? SizedBox.square(
                  dimension: 22,
                  child: CircularProgressIndicator(strokeWidth: 2.6, color: fg),
                )
              : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: jakarta(
                          size: 16,
                          weight: FontWeight.w700,
                          color: fg,
                        ),
                      ),
                    ),
                    if (icon != null) ...[
                      const SizedBox(width: 8),
                      Icon(icon, size: 20, color: fg),
                    ],
                  ],
                ),
        ),
      ),
    );
  }
}

/// Section label ("FOR YOU") that drifts slightly against the scroll, for a
/// touch of parallax.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing});

  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      children: [
        Expanded(
          child: Text(text.toUpperCase(), style: AppText.label(context)),
        ),
        ?trailing,
      ],
    );
    final position = Scrollable.maybeOf(context)?.position;
    if (position == null || context.reduceMotion) return row;
    return _Parallax(position: position, child: row);
  }
}

class _Parallax extends StatelessWidget {
  const _Parallax({required this.position, required this.child});

  final ScrollPosition position;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: position,
      builder: (context, child) {
        // Where this label sits in the viewport, measured from the last
        // layout: 0 at the top edge, 1 at the bottom.
        var shift = 0.0;
        final box = context.findRenderObject();
        if (box is RenderBox && box.hasSize && position.hasViewportDimension) {
          final y = box.localToGlobal(Offset.zero).dy;
          final fraction = (y / position.viewportDimension).clamp(0.0, 1.2);
          shift = (fraction - 0.5) * 14;
        }
        return Transform.translate(offset: Offset(0, shift), child: child);
      },
      child: child,
    );
  }
}
