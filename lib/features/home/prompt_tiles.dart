import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../core/face/mood_face.dart';
import '../../core/widgets/bits.dart';
import '../../core/widgets/pressable_scale.dart';
import '../../data/catalog.dart';
import '../../data/providers.dart';
import '../profile/paywall_sheet.dart';

/// Opens [prompt], or the paywall if it is premium and the user is not.
/// [lock] is the tile's lock badge; it gets a shake first.
Future<void> openPrompt(
  BuildContext context,
  WidgetRef ref,
  ReflectionPrompt prompt, {
  GlobalKey<LockBadgeState>? lock,
}) async {
  final locked = prompt.premium && !ref.read(settingsProvider).premium;
  if (locked) {
    final upgraded = await showPaywallForLock(context, lock: lock);
    if (!upgraded || !context.mounted) return;
  }
  context.push(Routes.reflection(prompt.id));
}

/// Tall tile for the "FOR YOU" row: a character on a wash of its colour.
class GuidedTile extends ConsumerStatefulWidget {
  const GuidedTile({super.key, required this.prompt});

  final ReflectionPrompt prompt;

  static const width = 152.0;
  static const height = 196.0;

  @override
  ConsumerState<GuidedTile> createState() => _GuidedTileState();
}

class _GuidedTileState extends ConsumerState<GuidedTile> {
  final _lock = GlobalKey<LockBadgeState>();

  @override
  Widget build(BuildContext context) {
    final prompt = widget.prompt;
    final locked =
        prompt.premium && !ref.watch(settingsProvider.select((s) => s.premium));
    return PressableScale(
      onTap: () => openPrompt(context, ref, prompt, lock: _lock),
      semanticLabel: locked ? '${prompt.title}, premium' : prompt.title,
      child: ShimmerSweep(
        enabled: locked,
        child: Container(
          width: GuidedTile.width,
          height: GuidedTile.height,
          decoration: BoxDecoration(
            // The pastel keeps its colour in dark mode, so the text on it
            // stays ink in both themes.
            color: prompt.mood.wash,
            borderRadius: BorderRadius.circular(AppRadius.tile),
          ),
          child: Stack(
            children: [
              Positioned(top: 12, left: 12, child: TagPill(prompt.tag)),
              if (locked)
                Positioned(top: 10, right: 10, child: LockBadge(key: _lock)),
              Positioned(
                top: 40,
                left: 0,
                right: 0,
                child: Center(
                  child: MoodFace(mood: prompt.mood, size: 92, onDark: false),
                ),
              ),
              Positioned(
                left: 14,
                right: 14,
                bottom: 14,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      prompt.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: jakarta(
                        size: 16,
                        weight: FontWeight.w800,
                        color: AppColors.ink,
                      ),
                    ),
                    Text(
                      prompt.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: jakarta(
                        size: 11,
                        weight: FontWeight.w500,
                        color: AppColors.ink.withValues(alpha: 0.62),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Compact tile for the "POPULAR NOW" grid.
class PopularTile extends ConsumerStatefulWidget {
  const PopularTile({super.key, required this.prompt});

  final ReflectionPrompt prompt;

  static const height = 132.0;

  @override
  ConsumerState<PopularTile> createState() => _PopularTileState();
}

class _PopularTileState extends ConsumerState<PopularTile> {
  final _lock = GlobalKey<LockBadgeState>();

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final prompt = widget.prompt;
    final locked =
        prompt.premium && !ref.watch(settingsProvider.select((s) => s.premium));
    return PressableScale(
      onTap: () => openPrompt(context, ref, prompt, lock: _lock),
      semanticLabel: locked ? '${prompt.title}, premium' : prompt.title,
      child: ShimmerSweep(
        enabled: locked,
        child: Container(
          height: PopularTile.height,
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(AppRadius.tile),
          ),
          child: Stack(
            children: [
              Positioned(top: 12, left: 12, child: TagPill(prompt.tag)),
              if (locked)
                Positioned(top: 10, right: 10, child: LockBadge(key: _lock)),
              Positioned(
                right: 10,
                bottom: 10,
                child: StaticMoodFace(mood: prompt.mood, size: 46),
              ),
              Positioned(
                left: 14,
                right: 60,
                bottom: 14,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      prompt.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: jakarta(
                        size: 15,
                        weight: FontWeight.w800,
                        color: palette.text,
                        height: 1.15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      prompt.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.muted(context, size: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
