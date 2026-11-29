import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'entry_repository.dart';
import 'models/mood_entry.dart';
import 'seed_data.dart';

/// Overridden in `main()` with the Hive-backed stores, and in tests with the
/// in-memory ones.
final entryRepositoryProvider = Provider<EntryRepository>(
  (ref) => throw UnimplementedError('entryRepositoryProvider not overridden'),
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
