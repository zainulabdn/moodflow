import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../motion.dart';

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
