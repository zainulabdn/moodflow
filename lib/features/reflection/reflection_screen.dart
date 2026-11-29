import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/router.dart';
import '../../app/theme.dart';
import '../../app/tokens.dart';
import '../../core/face/mood_face.dart';
import '../../core/haptics.dart';
import '../../core/motion.dart';
import '../../core/widgets/bits.dart';
import '../../core/widgets/doodles.dart';
import '../../core/widgets/entrance.dart';
import '../../core/widgets/pressable_scale.dart';
import '../../data/catalog.dart';
import '../../data/models/mood_entry.dart';
import '../../data/models/mood_type.dart';
import '../../data/providers.dart';
import '../checkin/checkin_launch.dart';
import '../checkin/checkin_sheet.dart';

/// A guided reflection: one question at a time, a text field, optional
/// tags, progress dots. Every question can be skipped.
///
/// Answers are attached to a check-in. If [entryId] is given they go to that
/// entry; otherwise to today's latest check-in; and if there is none yet,
/// the user is taken to the check-in screen and the answers are saved with
/// the new entry.
class ReflectionScreen extends ConsumerStatefulWidget {
  const ReflectionScreen({
    super.key,
    required this.promptId,
    this.entryId,
    this.mood,
  });

  final String promptId;
  final String? entryId;

  /// Mood of the check-in this follows, used to pick fitting questions.
  final MoodType? mood;

  @override
  ConsumerState<ReflectionScreen> createState() => _ReflectionScreenState();
}

class _ReflectionScreenState extends ConsumerState<ReflectionScreen>
    with SingleTickerProviderStateMixin {
  late final ReflectionPrompt _prompt;
  late final List<String> _answers;
  final _text = TextEditingController();
  final _focus = FocusNode();
  final _tags = <String>{};
  late final AnimationController _cheer;

  int _index = 0;
  bool _saving = false;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _prompt = _resolvePrompt();
    _answers = List.filled(_prompt.questions.length, '');
    // Created here rather than lazily: it is only used on the final page,
    // and dispose() must not be the first thing to touch it.
    _cheer = AnimationController(vsync: this, duration: Motion.page);
  }

  ReflectionPrompt _resolvePrompt() {
    if (widget.promptId != checkinPromptId) {
      final prompt = promptById(widget.promptId);
      if (prompt != null) return prompt;
    }
    return checkinPrompt(widget.mood ?? _targetEntry()?.mood ?? MoodType.okay);
  }

  MoodEntry? _targetEntry() {
    final id = widget.entryId;
    if (id == null) return ref.read(todayEntryProvider);
    for (final entry in ref.read(entriesProvider)) {
      if (entry.id == id) return entry;
    }
    return null;
  }

  bool get _isLast => _index == _prompt.questions.length - 1;

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    _cheer.dispose();
    super.dispose();
  }

  void _close() => context.canPop() ? context.pop() : context.go(Routes.home);

  void _advance({required bool keepAnswer}) {
    _answers[_index] = keepAnswer ? _text.text.trim() : '';
    if (_isLast) {
      _finish();
      return;
    }
    Haptics.selection();
    setState(() {
      _index++;
      _text.text = _answers[_index];
    });
  }

  void _back() {
    if (_index == 0) return;
    _answers[_index] = _text.text.trim();
    setState(() {
      _index--;
      _text.text = _answers[_index];
    });
  }

  /// Answers as one note: each question on its own line marked `Q: `,
  /// followed by the answer. Skipped questions are left out.
  String _composeNote() {
    final parts = <String>[
      for (final (i, answer) in _answers.indexed)
        if (answer.isNotEmpty) 'Q: ${_prompt.questions[i]}\n$answer',
    ];
    return parts.join('\n\n');
  }

  Future<void> _finish() async {
    if (_saving) return;
    final note = _composeNote();
    final tags = _tags.toList()..sort();
    if (note.isEmpty && tags.isEmpty) {
      // Everything was skipped: nothing to save.
      _close();
      return;
    }

    final target = _targetEntry();
    if (target == null) {
      // No check-in to attach to yet. Ask for the mood now and save the
      // answers together with it.
      context.pushReplacement(
        Routes.checkin,
        extra: CheckinLaunch(
          draftNote: note.isEmpty ? null : note,
          draftTags: tags,
          promptId: _prompt.id,
        ),
      );
      return;
    }

    setState(() => _saving = true);
    final earlier = target.note?.trim() ?? '';
    await ref
        .read(entriesProvider.notifier)
        .save(
          target.copyWith(
            note: [earlier, note].where((part) => part.isNotEmpty).join('\n\n'),
            tags: ({...target.tags, ...tags}.toList()..sort()),
            reflectionPromptId: _prompt.id,
          ),
        );
    if (!mounted) return;
    Haptics.medium();
    _focus.unfocus();
    setState(() {
      _saving = false;
      _done = true;
    });
    _cheer.forward();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return PopScope(
      // Back steps to the previous question before it leaves the screen.
      canPop: _index == 0 || _done,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        backgroundColor: palette.bg,
        body: SafeArea(
          child: AnimatedSwitcher(
            duration: Motion.page,
            switchInCurve: Motion.curve,
            child: _done ? _buildDone(context) : _buildQuestions(context),
          ),
        ),
      ),
    );
  }

  Widget _buildQuestions(BuildContext context) {
    final palette = context.palette;
    final questions = _prompt.questions;
    return Column(
      key: const ValueKey('questions'),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.md,
            AppSpace.sm,
            AppSpace.md,
            0,
          ),
          child: Row(
            children: [
              RoundIconButton(
                icon: _index == 0
                    ? Icons.close_rounded
                    : Icons.arrow_back_rounded,
                label: _index == 0 ? 'Close' : 'Previous question',
                onTap: _index == 0 ? _close : _back,
              ),
              Expanded(
                child: Center(
                  child: _ProgressDots(count: questions.length, index: _index),
                ),
              ),
              PressableScale(
                onTap: () => _advance(keepAnswer: false),
                semanticLabel: 'Skip this question',
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 12,
                  ),
                  child: Text(
                    'Skip',
                    style: jakarta(
                      size: 14,
                      weight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpace.lg,
              AppSpace.md,
              AppSpace.lg,
              AppSpace.md,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    MoodFace(mood: _prompt.mood, size: 64),
                    const SizedBox(width: AppSpace.md),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TagPill(_prompt.tag),
                          const SizedBox(height: 6),
                          Text(
                            _prompt.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppText.heading(context),
                          ),
                        ],
                      ),
                    ),
                  ],
                ).entrance(context),
                const SizedBox(height: AppSpace.lg),
                AnimatedSwitcher(
                  duration: Motion.page,
                  switchInCurve: Motion.curve,
                  switchOutCurve: Motion.curve,
                  layoutBuilder: (current, previous) => Stack(
                    alignment: Alignment.topLeft,
                    children: [...previous, ?current],
                  ),
                  transitionBuilder: (child, animation) => FadeTransition(
                    opacity: animation,
                    child: SlideTransition(
                      position: Tween(
                        begin: const Offset(0.12, 0),
                        end: Offset.zero,
                      ).animate(animation),
                      child: child,
                    ),
                  ),
                  child: Align(
                    key: ValueKey(_index),
                    alignment: Alignment.topLeft,
                    child: Text(
                      questions[_index],
                      style: jakarta(
                        size: 26,
                        weight: FontWeight.w800,
                        color: palette.text,
                        height: 1.2,
                        letterSpacing: -0.4,
                      ),
                    ),
                  ),
                ).entrance(context, index: 1),
                const SizedBox(height: AppSpace.lg),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: palette.surface,
                    borderRadius: BorderRadius.circular(AppRadius.tile),
                  ),
                  child: TextField(
                    controller: _text,
                    focusNode: _focus,
                    minLines: 4,
                    maxLines: 8,
                    textCapitalization: TextCapitalization.sentences,
                    style: AppText.body(context).copyWith(fontSize: 16),
                    decoration: InputDecoration(
                      hintText: 'Write as much or as little as you like',
                      hintStyle: AppText.muted(context, size: 16),
                      border: InputBorder.none,
                      contentPadding: const EdgeInsets.all(AppSpace.md),
                    ),
                  ),
                ).entrance(context, index: 2),
                if (_prompt.tags.isNotEmpty) ...[
                  const SizedBox(height: AppSpace.lg),
                  Text('TAGS (OPTIONAL)', style: AppText.label(context)),
                  const SizedBox(height: AppSpace.sm),
                  Wrap(
                    spacing: AppSpace.sm,
                    runSpacing: AppSpace.sm,
                    children: [
                      for (final tag in _prompt.tags)
                        SelectChip(
                          label: '#$tag',
                          selected: _tags.contains(tag),
                          leadingInset: 16,
                          onTap: () {
                            Haptics.selection();
                            setState(() {
                              if (!_tags.remove(tag)) _tags.add(tag);
                            });
                          },
                        ),
                    ],
                  ).entrance(context, index: 3),
                ],
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.lg,
            AppSpace.sm,
            AppSpace.lg,
            AppSpace.md,
          ),
          child: PillButton(
            label: _isLast ? 'Done' : 'Next',
            icon: _isLast ? Icons.check_rounded : Icons.arrow_forward_rounded,
            busy: _saving,
            onTap: () => _advance(keepAnswer: true),
          ),
        ),
      ],
    );
  }

  Widget _buildDone(BuildContext context) {
    return Padding(
      key: const ValueKey('done'),
      padding: const EdgeInsets.all(AppSpace.lg),
      child: Column(
        children: [
          const Spacer(),
          SizedBox(
            width: double.infinity,
            height: 260,
            child: Stack(
              alignment: Alignment.center,
              children: [
                Positioned.fill(
                  child: MoodDoodles(
                    mood: MoodType.great,
                    colors: [
                      _prompt.mood.color,
                      AppColors.sun,
                      AppColors.primary.withValues(alpha: 0.7),
                    ],
                  ).entrance(context, delay: Motion.standard),
                ),
                MoodFace(
                  mood: _prompt.mood,
                  size: 180,
                  cheer: _cheer,
                ).entranceScale(context, from: 0.8),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.lg),
          Text(
            'Reflection saved',
            textAlign: TextAlign.center,
            style: AppText.title(context),
          ).entrance(context, index: 1),
          const SizedBox(height: AppSpace.sm),
          Text(
            'It is kept with your check-in, ready to look back on in History.',
            textAlign: TextAlign.center,
            style: AppText.muted(context, size: 15),
          ).entrance(context, index: 2),
          const Spacer(),
          PillButton(
            label: 'Done',
            icon: Icons.check_rounded,
            onTap: _close,
          ).entrance(context, index: 3),
        ],
      ),
    );
  }
}

class _ProgressDots extends StatelessWidget {
  const _ProgressDots({required this.count, required this.index});

  final int count;
  final int index;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Semantics(
      label: 'Question ${index + 1} of $count',
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < count; i++)
            AnimatedContainer(
              duration: Motion.standard,
              curve: Motion.curve,
              width: i == index ? 22 : 7,
              height: 7,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              decoration: BoxDecoration(
                color: i <= index
                    ? AppColors.primary
                    : palette.muted.withValues(alpha: 0.3),
                borderRadius: BorderRadius.circular(AppRadius.pill),
              ),
            ),
        ],
      ),
    );
  }
}
