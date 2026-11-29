import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../core/face/mood_face.dart';
import '../../core/haptics.dart';
import '../../core/motion.dart';
import '../../core/widgets/bits.dart';
import '../../core/widgets/entrance.dart';
import '../../core/widgets/pressable_scale.dart';
import '../../data/models/mood_type.dart';

/// Debug screen ("Face lab"): every mood side by side, plus one large face
/// to try the morph, the eye tracking and the celebration on.
class FacePreviewScreen extends StatefulWidget {
  const FacePreviewScreen({super.key});

  @override
  State<FacePreviewScreen> createState() => _FacePreviewScreenState();
}

class _FacePreviewScreenState extends State<FacePreviewScreen>
    with SingleTickerProviderStateMixin {
  MoodType _mood = MoodType.okay;
  final _look = ValueNotifier(Offset.zero);
  late final AnimationController _cheer = AnimationController(
    vsync: this,
    duration: Motion.page,
  );

  void _select(MoodType mood) {
    if (mood == _mood) return;
    Haptics.selection();
    setState(() => _mood = mood);
  }

  void _follow(Offset local, Size size) {
    final center = size.center(Offset.zero);
    _look.value = Offset(
      ((local.dx - center.dx) / (size.width / 2)).clamp(-1.0, 1.0),
      ((local.dy - center.dy) / (size.height / 2)).clamp(-1.0, 1.0),
    );
  }

  @override
  void dispose() {
    _look.dispose();
    _cheer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Scaffold(
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.lg,
            AppSpace.md,
            AppSpace.lg,
            40,
          ),
          children: [
            Row(
              children: [
                RoundIconButton(
                  icon: Icons.arrow_back_rounded,
                  label: 'Back',
                  onTap: () => context.pop(),
                ),
                const SizedBox(width: AppSpace.md),
                Text('Face lab', style: AppText.title(context)),
              ],
            ),
            const SizedBox(height: AppSpace.lg),
            // Stage: the big face on its mood colour. Drag across it and the
            // eyes follow.
            LayoutBuilder(
              builder: (context, constraints) {
                final size = Size(constraints.maxWidth, 300);
                return GestureDetector(
                  onPanDown: (d) => _follow(d.localPosition, size),
                  onPanUpdate: (d) => _follow(d.localPosition, size),
                  onPanEnd: (_) => _look.value = Offset.zero,
                  onPanCancel: () => _look.value = Offset.zero,
                  child: AnimatedContainer(
                    duration: Motion.page,
                    curve: Motion.curve,
                    height: size.height,
                    decoration: BoxDecoration(
                      color: _mood.color,
                      borderRadius: BorderRadius.circular(AppRadius.card),
                    ),
                    alignment: Alignment.center,
                    child: MoodFace(
                      mood: _mood,
                      size: 220,
                      tone: FaceTone.tint,
                      onDark: false,
                      look: _look,
                      cheer: _cheer,
                    ),
                  ),
                );
              },
            ).entranceScale(context),
            const SizedBox(height: AppSpace.md),
            Wrap(
              spacing: AppSpace.sm,
              runSpacing: AppSpace.sm,
              children: [
                for (final mood in MoodType.values)
                  PressableScale(
                    onTap: () => _select(mood),
                    child: AnimatedContainer(
                      duration: Motion.micro,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: mood == _mood ? palette.card : palette.surface,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      child: Text(
                        mood.label,
                        style: jakarta(
                          size: 13,
                          weight: FontWeight.w700,
                          color: mood == _mood ? palette.onCard : palette.text,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: AppSpace.md),
            Row(
              children: [
                Expanded(
                  child: PillButton(
                    label: 'Cheer',
                    icon: Icons.celebration_outlined,
                    onTap: () async {
                      Haptics.medium();
                      await _cheer.forward(from: 0);
                      await Future<void>.delayed(
                        const Duration(milliseconds: 900),
                      );
                      if (mounted) _cheer.reverse();
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpace.lg),
            Text('ALL MOODS', style: AppText.label(context)),
            const SizedBox(height: AppSpace.md),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: AppSpace.md,
              crossAxisSpacing: AppSpace.md,
              childAspectRatio: 0.95,
              children: [
                for (final (index, mood) in MoodType.values.indexed)
                  PressableScale(
                    onTap: () => _select(mood),
                    child: Container(
                      decoration: BoxDecoration(
                        color: palette.surface,
                        borderRadius: BorderRadius.circular(AppRadius.tile),
                      ),
                      padding: const EdgeInsets.all(AppSpace.md),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Expanded(
                            child: FittedBox(
                              child: MoodFace(mood: mood, size: 110),
                            ),
                          ),
                          const SizedBox(height: AppSpace.sm),
                          Text(mood.label, style: AppText.heading(context)),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              StaticMoodFace(mood: mood, size: 40),
                              const SizedBox(width: 8),
                              StaticMoodFace(
                                mood: mood,
                                size: 24,
                                simple: true,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ).entrance(context, index: index),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
