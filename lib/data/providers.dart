import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/dates.dart';
import '../core/haptics.dart';
import 'entry_repository.dart';
import 'models/mood_entry.dart';
import 'notification_service.dart';
import 'pattern_calculator.dart';
import 'seed_data.dart';
import 'settings_repository.dart';

/// Overridden in `main()` with the Hive-backed stores, and in tests with the
/// in-memory ones.
final entryRepositoryProvider = Provider<EntryRepository>(
  (ref) => throw UnimplementedError('entryRepositoryProvider not overridden'),
);

final settingsRepositoryProvider = Provider<SettingsRepository>(
  (ref) =>
      throw UnimplementedError('settingsRepositoryProvider not overridden'),
);

final notificationServiceProvider = Provider<NotificationService>(
  (ref) => LocalNotificationService(),
);

/// The clock. Tests override it to pin "today".
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// All check-ins, newest first.
class EntriesNotifier extends Notifier<List<MoodEntry>> {
  EntryRepository get _repo => ref.read(entryRepositoryProvider);

  @override
  List<MoodEntry> build() => ref.watch(entryRepositoryProvider).all();

  Future<void> save(MoodEntry entry) async {
    await _repo.save(entry);
    state = _repo.all();
  }

  Future<void> remove(String id) async {
    await _repo.delete(id);
    state = _repo.all();
  }

  /// Adds or removes the 30 days of demo entries. Real entries are never
  /// touched.
  Future<void> setSeedData(bool enabled) async {
    await _repo.deleteWhere((entry) => entry.isSeed);
    if (enabled) {
      await _repo.saveAll(SeedData.generate(now: ref.read(clockProvider)()));
    }
    state = _repo.all();
  }

  Future<void> clear() async {
    await _repo.clear();
    state = _repo.all();
  }
}

final entriesProvider = NotifierProvider<EntriesNotifier, List<MoodEntry>>(
  EntriesNotifier.new,
);

class SettingsNotifier extends Notifier<AppSettings> {
  @override
  AppSettings build() {
    final settings = ref.watch(settingsRepositoryProvider).load();
    Haptics.enabled = settings.haptics;
    return settings;
  }

  /// Applies [change] to the current settings and saves the result.
  Future<void> change(AppSettings Function(AppSettings current) change) async {
    final next = change(state);
    Haptics.enabled = next.haptics;
    state = next;
    await ref.read(settingsRepositoryProvider).save(next);
  }

  /// Asks the system for notification permission and, if it says yes,
  /// schedules the daily reminder and switches it on. Returns the answer.
  ///
  /// The system prompt can take as long as the user likes, and on some
  /// simulators it never answers at all. Screens must therefore not hold up
  /// their own flow on this future: call it without awaiting, or await it
  /// only where waiting is harmless. The result lands in the settings
  /// whenever it arrives.
  Future<bool> enableReminder() async {
    final notifications = ref.read(notificationServiceProvider);
    final granted = await notifications.requestPermission();
    if (granted) {
      // Uses the time stored right now, which may be newer than the one on
      // screen when the prompt was shown.
      await notifications.scheduleDaily(state.reminderMinutes);
    }
    await change((s) => s.copyWith(reminderEnabled: granted));
    return granted;
  }

  Future<void> disableReminder() async {
    await change((s) => s.copyWith(reminderEnabled: false));
    await ref.read(notificationServiceProvider).cancel();
  }
}

final settingsProvider = NotifierProvider<SettingsNotifier, AppSettings>(
  SettingsNotifier.new,
);

/// Current streak in days.
final streakProvider = Provider<int>((ref) {
  return PatternCalculator.streak(
    ref.watch(entriesProvider),
    ref.watch(clockProvider)(),
  );
});

/// Today's most recent check-in, if there is one.
final todayEntryProvider = Provider<MoodEntry?>((ref) {
  final today = ref.watch(clockProvider)();
  for (final entry in ref.watch(entriesProvider)) {
    if (isSameDay(entry.createdAt, today)) return entry;
  }
  return null;
});

/// Entries grouped by day key (`2026-11-28`), each list newest first.
final entriesByDayProvider = Provider<Map<String, List<MoodEntry>>>((ref) {
  return PatternCalculator.groupByDay(ref.watch(entriesProvider));
});
