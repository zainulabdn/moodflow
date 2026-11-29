import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
import '../../core/widgets/pressable_scale.dart';
import '../../data/models/mood_entry.dart';
import '../../data/models/mood_type.dart';
import '../../data/pattern_calculator.dart';
import '../../data/providers.dart';
import '../../data/settings_repository.dart';
import 'paywall_sheet.dart';

/// Stats, reminder, theme, premium, export and demo data.
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});

  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  final _exportLock = GlobalKey<LockBadgeState>();

  SettingsNotifier get _settings => ref.read(settingsProvider.notifier);

  void _toast(String message) {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          backgroundColor: AppColors.ink,
          margin: const EdgeInsets.fromLTRB(
            AppSpace.md,
            0,
            AppSpace.md,
            kNavClearance - 16,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.tile),
          ),
          content: Text(
            message,
            style: jakarta(
              size: 13,
              weight: FontWeight.w600,
              color: Colors.white,
            ),
          ),
        ),
      );
  }

  Future<void> _editName() async {
    final current = ref.read(settingsProvider).name;
    final controller = TextEditingController(text: current);
    final name = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Your name', style: AppText.heading(context)),
        content: TextField(
          controller: controller,
          autofocus: true,
          maxLength: 24,
          textCapitalization: TextCapitalization.words,
          style: AppText.body(context).copyWith(fontSize: 16),
          decoration: const InputDecoration(
            hintText: 'What should we call you?',
          ),
          onSubmitted: (value) => Navigator.of(context).pop(value),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(
              'Cancel',
              style: jakarta(
                weight: FontWeight.w700,
                color: context.palette.muted,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(controller.text),
            child: Text(
              'Save',
              style: jakarta(weight: FontWeight.w700, color: AppColors.primary),
            ),
          ),
        ],
      ),
    );
    if (name == null) return;
    await _settings.change((s) => s.copyWith(name: name.trim()));
  }

  Future<void> _setReminder(bool enabled) async {
    Haptics.selection();
    if (!enabled) {
      await _settings.disableReminder();
      return;
    }
    final granted = await _settings.enableReminder();
    if (!granted && mounted) {
      _toast('Notifications are turned off for MoodFlow in system settings.');
    }
  }

  Future<void> _pickReminderTime() async {
    final settings = ref.read(settingsProvider);
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: settings.reminderMinutes ~/ 60,
        minute: settings.reminderMinutes % 60,
      ),
      helpText: 'Daily reminder',
    );
    if (picked == null) return;
    final minutes = picked.hour * 60 + picked.minute;
    await _settings.change((s) => s.copyWith(reminderMinutes: minutes));
    if (ref.read(settingsProvider).reminderEnabled) {
      await ref.read(notificationServiceProvider).scheduleDaily(minutes);
    }
  }

  Future<void> _setSeedData(bool enabled) async {
    Haptics.selection();
    await ref.read(entriesProvider.notifier).setSeedData(enabled);
    await _settings.change((s) => s.copyWith(seedData: enabled));
    if (mounted) {
      _toast(
        enabled
            ? '30 days of demo check-ins added. Have a look at Insights.'
            : 'Demo check-ins removed. Your own entries were not touched.',
      );
    }
  }

  Future<void> _export() async {
    if (!ref.read(settingsProvider).premium) {
      final upgraded = await showPaywallForLock(context, lock: _exportLock);
      if (!upgraded || !mounted) return;
    }
    final entries = ref.read(entriesProvider);
    await Clipboard.setData(ClipboardData(text: entriesToCsv(entries)));
    if (mounted) {
      _toast(
        '${entries.length} ${entries.length == 1 ? 'entry' : 'entries'} copied as CSV. '
        'Paste into Notes, Mail or a spreadsheet.',
      );
    }
  }

  Future<void> _reset() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Erase everything?', style: AppText.heading(context)),
        content: Text(
          'All check-ins, reflections and settings on this device will be '
          'deleted and the app will start over. This cannot be undone.',
          style: AppText.body(context),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(
              'Cancel',
              style: jakarta(
                weight: FontWeight.w700,
                color: context.palette.muted,
              ),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(
              'Erase',
              style: jakarta(
                weight: FontWeight.w700,
                color: MoodType.angry.color,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await ref.read(notificationServiceProvider).cancel();
    await ref.read(entriesProvider.notifier).clear();
    // Back to defaults, and start over from the splash.
    await _settings.change((_) => const AppSettings());
    if (mounted) context.go(Routes.welcome);
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final settings = ref.watch(settingsProvider);
    final entries = ref.watch(entriesProvider);
    final streak = ref.watch(streakProvider);
    final recentMood = entries.isEmpty ? MoodType.good : entries.first.mood;

    return ColoredBox(
      color: palette.bg,
      child: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpace.lg,
            AppSpace.md,
            AppSpace.lg,
            kNavClearance,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Profile', style: AppText.title(context)).entrance(context),
              const SizedBox(height: AppSpace.md),

              // Who you are.
              PressableScale(
                onTap: _editName,
                semanticLabel: 'Edit name',
                child: Container(
                  padding: const EdgeInsets.all(AppSpace.md),
                  decoration: BoxDecoration(
                    color: palette.card,
                    borderRadius: BorderRadius.circular(AppRadius.card),
                    boxShadow: palette.softShadow,
                  ),
                  child: Row(
                    children: [
                      MoodFace(mood: recentMood, size: 72, onDark: true),
                      const SizedBox(width: AppSpace.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              settings.name.trim().isEmpty
                                  ? 'Add your name'
                                  : settings.name.trim(),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: jakarta(
                                size: 20,
                                weight: FontWeight.w800,
                                color: palette.onCard,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              settings.premium ? 'Premium member' : 'Free plan',
                              style: jakarta(
                                size: 13,
                                weight: FontWeight.w600,
                                color: settings.premium
                                    ? AppColors.sun
                                    : palette.onCard.withValues(alpha: 0.6),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Icon(
                        Icons.edit_outlined,
                        size: 20,
                        color: palette.onCard.withValues(alpha: 0.6),
                      ),
                    ],
                  ),
                ),
              ).entranceScale(context, index: 1),
              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(
                    child: _StatTile(
                      label: 'Streak',
                      value: streak,
                      icon: Icons.local_fire_department_rounded,
                      iconColor: AppColors.badge,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _StatTile(
                      label: 'Entries',
                      value: entries.length,
                      icon: Icons.edit_note_rounded,
                      iconColor: AppColors.primary,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _StatTile(
                      label: 'Best run',
                      value: PatternCalculator.longestStreak(entries),
                      icon: Icons.emoji_events_outlined,
                      iconColor: MoodType.good.color,
                    ),
                  ),
                ],
              ).entrance(context, index: 2),

              if (!settings.premium) ...[
                const SizedBox(height: 12),
                PressableScale(
                  onTap: () => showPaywall(context),
                  child: Container(
                    padding: const EdgeInsets.all(AppSpace.md),
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(AppRadius.card),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.auto_awesome_rounded,
                          color: AppColors.sun,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Go Premium',
                                style: jakarta(
                                  size: 16,
                                  weight: FontWeight.w800,
                                  color: Colors.white,
                                ),
                              ),
                              Text(
                                'Full insights, all reflections, year view, export',
                                style: jakarta(
                                  size: 12,
                                  weight: FontWeight.w500,
                                  color: Colors.white.withValues(alpha: 0.8),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.arrow_forward_rounded,
                          color: Colors.white,
                        ),
                      ],
                    ),
                  ),
                ).entrance(context, index: 3),
              ],

              const SizedBox(height: 28),
              const SectionLabel('Reminder'),
              const SizedBox(height: 12),
              _Group(
                children: [
                  _Row(
                    icon: Icons.notifications_none_rounded,
                    title: 'Daily reminder',
                    subtitle: 'A gentle nudge to check in',
                    trailing: _Toggle(
                      value: settings.reminderEnabled,
                      onChanged: _setReminder,
                    ),
                  ),
                  _Row(
                    icon: Icons.schedule_rounded,
                    title: 'Reminder time',
                    onTap: _pickReminderTime,
                    trailing: Text(
                      formatMinutes(settings.reminderMinutes),
                      style: jakarta(
                        size: 14,
                        weight: FontWeight.w700,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ).entrance(context, index: 4),

              const SizedBox(height: 28),
              const SectionLabel('Appearance'),
              const SizedBox(height: 12),
              _Group(
                children: [
                  Padding(
                    padding: const EdgeInsets.all(AppSpace.sm),
                    child: _ThemePicker(
                      mode: settings.themeMode,
                      onChanged: (mode) {
                        Haptics.selection();
                        _settings.change((s) => s.copyWith(themeMode: mode));
                      },
                    ),
                  ),
                  _Row(
                    icon: Icons.vibration_rounded,
                    title: 'Haptics',
                    subtitle: 'Small taps as you interact',
                    trailing: _Toggle(
                      value: settings.haptics,
                      onChanged: (value) {
                        _settings.change((s) => s.copyWith(haptics: value));
                      },
                    ),
                  ),
                ],
              ).entrance(context, index: 5),

              const SizedBox(height: 28),
              const SectionLabel('Your data'),
              const SizedBox(height: 12),
              _Group(
                children: [
                  _Row(
                    icon: Icons.ios_share_rounded,
                    title: 'Export entries',
                    subtitle: 'Copy everything as CSV',
                    onTap: _export,
                    trailing: settings.premium
                        ? Icon(
                            Icons.chevron_right_rounded,
                            color: palette.muted,
                          )
                        : LockBadge(key: _exportLock, size: 24),
                  ),
                  _Row(
                    icon: Icons.science_outlined,
                    title: 'Demo data',
                    subtitle: '30 days of sample check-ins',
                    trailing: _Toggle(
                      value: settings.seedData,
                      onChanged: _setSeedData,
                    ),
                  ),
                  _Row(
                    icon: Icons.face_retouching_natural_rounded,
                    title: 'Face lab',
                    subtitle: 'Preview every mood',
                    onTap: () => context.push(Routes.faces),
                    trailing: Icon(
                      Icons.chevron_right_rounded,
                      color: palette.muted,
                    ),
                  ),
                  _Row(
                    icon: Icons.delete_outline_rounded,
                    title: 'Erase all data',
                    danger: true,
                    onTap: _reset,
                  ),
                ],
              ).entrance(context, index: 6),
              const SizedBox(height: AppSpace.lg),
              Center(
                child: Text(
                  'MoodFlow 1.0 · everything stays on this device',
                  style: AppText.muted(context, size: 11),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Entries as CSV, newest first, with a header row.
String entriesToCsv(List<MoodEntry> entries) {
  String cell(String value) => '"${value.replaceAll('"', '""')}"';
  final rows = [
    'date,time,mood,energy,activities,people,tags,note',
    for (final entry in entries)
      [
        dayKeyOf(entry.createdAt),
        cell(formatTime(entry.createdAt)),
        entry.mood.name,
        '${entry.energy}',
        cell(entry.activities.join('; ')),
        cell(entry.people.join('; ')),
        cell(entry.tags.join('; ')),
        cell(entry.note ?? ''),
      ].join(','),
  ];
  return rows.join('\n');
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.icon,
    required this.iconColor,
  });

  final String label;
  final int value;
  final IconData icon;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(AppRadius.tile),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: iconColor),
          const SizedBox(height: 8),
          // Flips up when the number changes, e.g. after a new check-in.
          FlipNumber(
            value: value,
            style: jakarta(
              size: 24,
              weight: FontWeight.w800,
              color: palette.text,
              height: 1,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            label.toUpperCase(),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppText.label(
              context,
            ).copyWith(fontSize: 9.5, letterSpacing: 0.8),
          ),
        ],
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        color: context.palette.surface,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(children: children),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.icon,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.danger = false,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final color = danger ? MoodType.angry.color : palette.text;
    final row = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpace.md,
        vertical: 10,
      ),
      child: Row(
        children: [
          Icon(icon, size: 22, color: color),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: jakarta(
                    size: 15,
                    weight: FontWeight.w700,
                    color: color,
                  ),
                ),
                if (subtitle != null)
                  Text(subtitle!, style: AppText.muted(context, size: 12)),
              ],
            ),
          ),
          if (trailing != null) ...[
            const SizedBox(width: AppSpace.sm),
            trailing!,
          ],
        ],
      ),
    );
    if (onTap == null) return row;
    return PressableScale(onTap: onTap, pressedScale: 0.98, child: row);
  }
}

/// An on/off switch in the app's own style, with a springy thumb.
class _Toggle extends StatelessWidget {
  const _Toggle({required this.value, required this.onChanged});

  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Semantics(
      toggled: value,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(!value),
        child: AnimatedContainer(
          duration: Motion.standard,
          curve: Motion.curve,
          width: 52,
          height: 32,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: value
                ? AppColors.primary
                : palette.muted.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(AppRadius.pill),
          ),
          child: AnimatedAlign(
            duration: Motion.page,
            curve: Motion.springCurve,
            alignment: value ? Alignment.centerRight : Alignment.centerLeft,
            child: Container(
              width: 26,
              height: 26,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ThemePicker extends StatelessWidget {
  const _ThemePicker({required this.mode, required this.onChanged});

  final ThemeMode mode;
  final ValueChanged<ThemeMode> onChanged;

  static const _options = [
    (ThemeMode.system, 'System', Icons.brightness_auto_outlined),
    (ThemeMode.light, 'Light', Icons.light_mode_outlined),
    (ThemeMode.dark, 'Dark', Icons.dark_mode_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final index = _options.indexWhere((option) => option.$1 == mode);
    return SizedBox(
      height: 44,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth / _options.length;
          return Stack(
            // Stretch the labels to the full height so they sit centred in
            // the sliding pill.
            fit: StackFit.expand,
            children: [
              AnimatedPositioned(
                duration: Motion.page,
                curve: Motion.springCurve,
                left: width * index,
                top: 0,
                bottom: 0,
                width: width,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: palette.text,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                  ),
                ),
              ),
              Row(
                children: [
                  for (final (i, (value, label, icon)) in _options.indexed)
                    Expanded(
                      child: Semantics(
                        button: true,
                        selected: i == index,
                        child: GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => onChanged(value),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                icon,
                                size: 16,
                                color: i == index ? palette.bg : palette.muted,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                label,
                                style: jakarta(
                                  size: 13,
                                  weight: FontWeight.w700,
                                  color: i == index
                                      ? palette.bg
                                      : palette.muted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
