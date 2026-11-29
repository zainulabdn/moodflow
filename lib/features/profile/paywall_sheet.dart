import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../core/face/mood_face.dart';
import '../../core/haptics.dart';
import '../../core/motion.dart';
import '../../core/widgets/bits.dart';
import '../../core/widgets/entrance.dart';
import '../../core/widgets/pressable_scale.dart';
import '../../core/widgets/spring_sheet.dart';
import '../../data/models/mood_type.dart';
import '../../data/providers.dart';

/// Opens the paywall. Completes with true if the user upgraded.
Future<bool> showPaywall(BuildContext context) async {
  final upgraded = await showSpringSheet<bool>(
    context,
    builder: (context) => const _PaywallSheet(),
  );
  return upgraded ?? false;
}

/// Shakes [lock] (if given), then opens the paywall. Use for taps on locked
/// items.
Future<bool> showPaywallForLock(
  BuildContext context, {
  GlobalKey<LockBadgeState>? lock,
}) async {
  Haptics.light();
  await lock?.currentState?.shake();
  if (!context.mounted) return false;
  return showPaywall(context);
}

enum _Plan {
  yearly('Yearly', r'$24.99', 'per year · 7 days free', 'SAVE 48%'),
  monthly('Monthly', r'$3.99', 'per month', null);

  const _Plan(this.title, this.price, this.detail, this.badge);

  final String title;
  final String price;
  final String detail;
  final String? badge;
}

class _PaywallSheet extends ConsumerStatefulWidget {
  const _PaywallSheet();

  @override
  ConsumerState<_PaywallSheet> createState() => _PaywallSheetState();
}

class _PaywallSheetState extends ConsumerState<_PaywallSheet>
    with SingleTickerProviderStateMixin {
  _Plan _plan = _Plan.yearly;
  bool _buying = false;
  bool _bought = false;
  late final AnimationController _cheer = AnimationController(
    vsync: this,
    duration: Motion.page,
  );

  static const _features = [
    (
      Icons.insights_rounded,
      'Full insights',
      'Month trends and all-time patterns',
    ),
    (
      Icons.auto_awesome_rounded,
      'All reflections',
      'Every guided prompt unlocked',
    ),
    (Icons.grid_view_rounded, 'Year in pixels', 'Your whole year at a glance'),
    (Icons.ios_share_rounded, 'Export', 'Take your journal with you'),
  ];

  /// Mock purchase: no store, no billing. Waits a moment as a real purchase
  /// would, then turns premium on.
  Future<void> _buy() async {
    if (_buying || _bought) return;
    setState(() => _buying = true);
    await Future<void>.delayed(const Duration(milliseconds: 900));
    if (!mounted) return;
    await ref
        .read(settingsProvider.notifier)
        .change((s) => s.copyWith(premium: true));
    if (!mounted) return;
    Haptics.medium();
    setState(() {
      _buying = false;
      _bought = true;
    });
    _cheer.forward();
    await Future<void>.delayed(const Duration(milliseconds: 1300));
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  void dispose() {
    _cheer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return SingleChildScrollView(
      physics: const ClampingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpace.lg,
        AppSpace.sm,
        AppSpace.lg,
        AppSpace.md,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: MoodFace(
              mood: MoodType.great,
              size: 92,
              cheer: _cheer,
            ).entranceScale(context, from: 0.7, delay: Motion.micro),
          ),
          const SizedBox(height: AppSpace.sm),
          AnimatedSwitcher(
            duration: Motion.standard,
            child: Text(
              _bought ? 'Welcome to Premium' : 'MoodFlow Premium',
              key: ValueKey(_bought),
              textAlign: TextAlign.center,
              style: jakarta(
                size: 24,
                weight: FontWeight.w800,
                color: palette.text,
                letterSpacing: -0.3,
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            _bought
                ? 'Everything is unlocked. Enjoy.'
                : 'Check-ins and 7-day insights stay free, always.',
            textAlign: TextAlign.center,
            style: AppText.muted(context, size: 13),
          ),
          const SizedBox(height: AppSpace.md),
          for (final (index, (icon, title, detail)) in _features.indexed)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.14),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(icon, size: 18, color: AppColors.primary),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: jakarta(
                            size: 14,
                            weight: FontWeight.w700,
                            color: palette.text,
                          ),
                        ),
                        Text(detail, style: AppText.muted(context, size: 12)),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.check_circle_rounded,
                    size: 20,
                    color: AppColors.primary,
                  ),
                ],
              ).entrance(context, index: index + 1, from: const Offset(24, 0)),
            ),
          const SizedBox(height: AppSpace.md),
          Row(
            children: [
              for (final plan in _Plan.values) ...[
                if (plan != _Plan.values.first) const SizedBox(width: 12),
                Expanded(
                  child: _PlanCard(
                    plan: plan,
                    selected: plan == _plan,
                    onTap: () {
                      Haptics.selection();
                      setState(() => _plan = plan);
                    },
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpace.md),
          PillButton(
            label: _bought
                ? 'Unlocked'
                : _plan == _Plan.yearly
                ? 'Start free trial'
                : 'Subscribe',
            icon: _bought ? Icons.check_rounded : Icons.arrow_forward_rounded,
            background: AppColors.primary,
            foreground: Colors.white,
            busy: _buying,
            onTap: _bought ? null : _buy,
          ),
          const SizedBox(height: AppSpace.sm),
          Text(
            'Demo purchase. Nothing is charged in this version.',
            textAlign: TextAlign.center,
            style: AppText.muted(context, size: 11),
          ),
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.plan,
    required this.selected,
    required this.onTap,
  });

  final _Plan plan;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final foreground = selected ? palette.bg : palette.text;
    return PressableScale(
      onTap: onTap,
      child: Semantics(
        selected: selected,
        child: AnimatedContainer(
          duration: Motion.standard,
          curve: Motion.curve,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: selected ? palette.text : palette.surface,
            borderRadius: BorderRadius.circular(AppRadius.tile),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      plan.title,
                      style: jakarta(
                        size: 13,
                        weight: FontWeight.w700,
                        color: foreground.withValues(alpha: 0.75),
                      ),
                    ),
                  ),
                  if (plan.badge case final badge?)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.sun,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Text(
                        badge,
                        style: jakarta(
                          size: 8,
                          weight: FontWeight.w800,
                          color: AppColors.ink,
                          letterSpacing: 0.4,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              Text(
                plan.price,
                style: jakarta(
                  size: 22,
                  weight: FontWeight.w800,
                  color: foreground,
                ),
              ),
              Text(
                plan.detail,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: jakarta(
                  size: 11,
                  weight: FontWeight.w500,
                  color: foreground.withValues(alpha: 0.7),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
