import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../core/dates.dart';
import '../../core/face/mood_face.dart';
import '../../core/widgets/bits.dart';
import '../../core/widgets/entrance.dart';
import '../../core/widgets/pressable_scale.dart';
import '../../data/catalog.dart';
import '../../data/models/mood_entry.dart';
import '../../data/providers.dart';
import 'prompt_tiles.dart';

/// Search across reflections and past check-ins.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _controller = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool _matchesEntry(MoodEntry entry, String query) {
    return entry.mood.label.toLowerCase().contains(query) ||
        (entry.note?.toLowerCase().contains(query) ?? false) ||
        entry.activities.any((a) => a.toLowerCase().contains(query)) ||
        entry.people.any((p) => p.toLowerCase().contains(query)) ||
        entry.tags.any((t) => t.toLowerCase().contains(query));
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final query = _query.trim().toLowerCase();
    final allPrompts = [...guidedPrompts, ...popularPrompts];
    final prompts = [
      for (final prompt in allPrompts)
        if (query.isEmpty ||
            prompt.title.toLowerCase().contains(query) ||
            prompt.subtitle.toLowerCase().contains(query))
          prompt,
    ];
    final entries = query.isEmpty
        ? const <MoodEntry>[]
        : [
            for (final entry in ref.watch(entriesProvider))
              if (_matchesEntry(entry, query)) entry,
          ].take(30).toList();
    final nothing = prompts.isEmpty && entries.isEmpty;

    return Scaffold(
      backgroundColor: palette.bg,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpace.md,
                AppSpace.sm,
                AppSpace.md,
                AppSpace.sm,
              ),
              child: Row(
                children: [
                  RoundIconButton(
                    icon: Icons.arrow_back_rounded,
                    label: 'Back',
                    onTap: () => context.pop(),
                  ),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: Container(
                      height: 48,
                      decoration: BoxDecoration(
                        color: palette.surface,
                        borderRadius: BorderRadius.circular(AppRadius.pill),
                      ),
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.md,
                      ),
                      alignment: Alignment.center,
                      child: TextField(
                        controller: _controller,
                        autofocus: true,
                        textInputAction: TextInputAction.search,
                        onChanged: (value) => setState(() => _query = value),
                        style: AppText.body(context).copyWith(fontSize: 15),
                        decoration: InputDecoration(
                          isCollapsed: true,
                          border: InputBorder.none,
                          hintText: 'Search reflections and entries',
                          hintStyle: AppText.muted(context, size: 15),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: nothing
                  ? Center(
                      child: Text(
                        'Nothing found for "$_query"',
                        style: AppText.muted(context),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(
                        AppSpace.lg,
                        AppSpace.sm,
                        AppSpace.lg,
                        AppSpace.lg,
                      ),
                      children: [
                        if (prompts.isNotEmpty) ...[
                          Text('REFLECTIONS', style: AppText.label(context)),
                          const SizedBox(height: AppSpace.sm),
                          for (final (index, prompt) in prompts.indexed)
                            _Result(
                              face: StaticMoodFace(mood: prompt.mood, size: 40),
                              title: prompt.title,
                              subtitle: prompt.subtitle,
                              locked:
                                  prompt.premium &&
                                  !ref.watch(
                                    settingsProvider.select((s) => s.premium),
                                  ),
                              onTap: () => openPrompt(context, ref, prompt),
                            ).entrance(context, index: index.clamp(0, 8)),
                        ],
                        if (entries.isNotEmpty) ...[
                          const SizedBox(height: AppSpace.md),
                          Text('CHECK-INS', style: AppText.label(context)),
                          const SizedBox(height: AppSpace.sm),
                          for (final entry in entries)
                            _Result(
                              face: StaticMoodFace(mood: entry.mood, size: 40),
                              title:
                                  '${entry.mood.label} · ${formatDayShort(entry.createdAt)}',
                              subtitle:
                                  entry.note?.replaceAll('\n', ' ') ??
                                  [
                                    ...entry.activities,
                                    ...entry.people,
                                  ].join(', '),
                              onTap: () =>
                                  context.push(Routes.day(entry.dayKey)),
                            ),
                        ],
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Result extends StatelessWidget {
  const _Result({
    required this.face,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.locked = false,
  });

  final Widget face;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final bool locked;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpace.sm),
      child: PressableScale(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(AppRadius.tile),
          ),
          child: Row(
            children: [
              face,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: jakarta(
                        size: 15,
                        weight: FontWeight.w700,
                        color: palette.text,
                      ),
                    ),
                    if (subtitle.isNotEmpty)
                      Text(
                        subtitle,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppText.muted(context, size: 12),
                      ),
                  ],
                ),
              ),
              if (locked) const LockBadge(size: 22),
            ],
          ),
        ),
      ),
    );
  }
}
