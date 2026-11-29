import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../core/dates.dart';
import '../../core/face/mood_face.dart';
import '../../core/haptics.dart';
import '../../core/motion.dart';
import '../../core/widgets/bits.dart';
import '../../core/widgets/entrance.dart';
import '../../data/catalog.dart';
import '../../data/models/mood_entry.dart';
import '../../data/models/mood_type.dart';
import '../../data/pattern_calculator.dart';
import '../../data/providers.dart';
import '../checkin/checkin_sheet.dart';
import 'history_screen.dart';

/// Everything logged on one day. The big face at the top flies in from the
/// calendar cell that was tapped (Hero).
class DayDetailScreen extends ConsumerWidget {
  const DayDetailScreen({super.key, required this.dayKey});

  /// `2026-11-28`
  final String dayKey;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final entries = ref.watch(entriesByDayProvider)[dayKey] ?? const [];
    final day = parseDayKey(dayKey);
    final mood = PatternCalculator.dominantMood(entries);

    void close() =>
        context.canPop() ? context.pop() : context.go(Routes.history);

    return Scaffold(
      backgroundColor: palette.bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.lg,
            AppSpace.sm,
            AppSpace.lg,
            AppSpace.lg,
          ),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: RoundIconButton(
                icon: Icons.arrow_back_rounded,
                label: 'Back',
                onTap: close,
              ),
            ),
            const SizedBox(height: AppSpace.sm),
            Center(
              child: mood == null
                  ? const StaticMoodFace(mood: MoodType.calm, size: 150)
                  : Hero(
                      tag: dayHeroTag(dayKey),
                      child: StaticMoodFace(mood: mood, size: 150),
                    ),
            ),
            const SizedBox(height: AppSpace.md),
            Text(
              day == null ? dayKey : formatDayLong(day),
              textAlign: TextAlign.center,
              style: AppText.title(context).copyWith(fontSize: 24),
            ).entrance(context, delay: Motion.standard),
            const SizedBox(height: 4),
            Text(
              entries.isEmpty
                  ? 'No check-ins on this day'
                  : '${entries.length} ${entries.length == 1 ? 'check-in' : 'check-ins'}'
                        ' · mostly ${mood!.label.toLowerCase()}',
              textAlign: TextAlign.center,
              style: AppText.muted(context),
            ).entrance(context, index: 1, delay: Motion.standard),
            const SizedBox(height: AppSpace.lg),
            for (final (index, entry) in entries.indexed)
              _EntryCard(
                key: ValueKey(entry.id),
                entry: entry,
                onDelete: () async {
                  final confirmed = await _confirmDelete(context);
                  if (!confirmed) return;
                  Haptics.medium();
                  await ref.read(entriesProvider.notifier).remove(entry.id);
                  // Deleting the last one leaves nothing to show here.
                  if (entries.length == 1 && context.mounted) close();
                },
              ).entrance(context, index: index + 2, delay: Motion.standard),
          ],
        ),
      ),
    );
  }

  Future<bool> _confirmDelete(BuildContext context) async {
    final palette = context.palette;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete this check-in?', style: AppText.heading(context)),
        content: Text(
          'It will be removed from your history and insights. This cannot be undone.',
          style: AppText.body(context),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(
              'Keep',
              style: jakarta(weight: FontWeight.w700, color: palette.muted),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(
              'Delete',
              style: jakarta(
                weight: FontWeight.w700,
                color: MoodType.angry.color,
              ),
            ),
          ),
        ],
      ),
    );
    return confirmed ?? false;
  }
}

class _EntryCard extends StatelessWidget {
  const _EntryCard({super.key, required this.entry, required this.onDelete});

  final MoodEntry entry;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final note = entry.note?.trim() ?? '';

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpace.md),
      padding: const EdgeInsets.all(AppSpace.md),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              StaticMoodFace(mood: entry.mood, size: 44),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(entry.mood.label, style: AppText.heading(context)),
                    Row(
                      children: [
                        Text(
                          formatTime(entry.createdAt),
                          style: AppText.muted(context, size: 12),
                        ),
                        const SizedBox(width: 10),
                        EnergyBars(
                          level: entry.energy,
                          color: palette.text,
                          height: 12,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            energyLabels[entry.energy - 1],
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.muted(context, size: 12),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              RoundIconButton(
                icon: Icons.delete_outline_rounded,
                label: 'Delete check-in',
                size: 38,
                background: palette.bg,
                foreground: palette.muted,
                onTap: onDelete,
              ),
            ],
          ),
          if (entry.activities.isNotEmpty ||
              entry.people.isNotEmpty ||
              entry.tags.isNotEmpty) ...[
            const SizedBox(height: 14),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final activity in entry.activities)
                  _Pill(text: activity, icon: iconForActivity(activity)),
                for (final person in entry.people)
                  _Pill(text: person, icon: Icons.person_outline_rounded),
                for (final tag in entry.tags) _Pill(text: '#$tag'),
              ],
            ),
          ],
          if (note.isNotEmpty) ...[
            const SizedBox(height: 14),
            _Note(note: note),
          ],
        ],
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({required this.text, this.icon});

  final String text;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: palette.bg,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: palette.text),
            const SizedBox(width: 5),
          ],
          Text(
            text,
            style: jakarta(
              size: 12,
              weight: FontWeight.w600,
              color: palette.text,
            ),
          ),
        ],
      ),
    );
  }
}

/// A note. Reflection answers are stored as `Q: question` lines followed by
/// the answer; questions are shown as small labels above their answers.
class _Note extends StatelessWidget {
  const _Note({required this.note});

  final String note;

  @override
  Widget build(BuildContext context) {
    final blocks = <Widget>[];
    for (final line in note.split('\n')) {
      final text = line.trim();
      if (text.isEmpty) continue;
      if (text.startsWith('Q: ')) {
        if (blocks.isNotEmpty) blocks.add(const SizedBox(height: 12));
        blocks.add(
          Text(text.substring(3), style: AppText.muted(context, size: 12)),
        );
        blocks.add(const SizedBox(height: 2));
      } else {
        blocks.add(Text(text, style: AppText.body(context)));
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: blocks,
    );
  }
}
