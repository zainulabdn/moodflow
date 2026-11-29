import 'package:hive/hive.dart';

import 'models/mood_entry.dart';

/// Where check-ins are stored. Offline only in v1.
abstract interface class EntryRepository {
  /// Every entry, newest first.
  List<MoodEntry> all();

  /// Inserts or replaces the entry with the same id.
  Future<void> save(MoodEntry entry);

  Future<void> saveAll(Iterable<MoodEntry> entries);

  Future<void> delete(String id);

  Future<void> deleteWhere(bool Function(MoodEntry entry) test);

  Future<void> clear();
}

List<MoodEntry> _newestFirst(Iterable<MoodEntry> entries) =>
    entries.toList()..sort((a, b) => b.createdAt.compareTo(a.createdAt));

/// Entries in a Hive box, one map per entry, keyed by entry id.
class HiveEntryRepository implements EntryRepository {
  HiveEntryRepository(this._box);

  static const boxName = 'entries';

  final Box<Map<dynamic, dynamic>> _box;

  static Future<HiveEntryRepository> open() async {
    return HiveEntryRepository(
      await Hive.openBox<Map<dynamic, dynamic>>(boxName),
    );
  }

  @override
  List<MoodEntry> all() => _newestFirst(_box.values.map(MoodEntry.fromMap));

  @override
  Future<void> save(MoodEntry entry) => _box.put(entry.id, entry.toMap());

  @override
  Future<void> saveAll(Iterable<MoodEntry> entries) =>
      _box.putAll({for (final entry in entries) entry.id: entry.toMap()});

  @override
  Future<void> delete(String id) => _box.delete(id);

  @override
  Future<void> deleteWhere(bool Function(MoodEntry entry) test) {
    final ids = [
      for (final entry in _box.values.map(MoodEntry.fromMap))
        if (test(entry)) entry.id,
    ];
    return _box.deleteAll(ids);
  }

  @override
  Future<void> clear() => _box.clear();
}

/// In-memory store for tests and previews.
class MemoryEntryRepository implements EntryRepository {
  MemoryEntryRepository([Iterable<MoodEntry> initial = const []]) {
    for (final entry in initial) {
      _entries[entry.id] = entry;
    }
  }

  final Map<String, MoodEntry> _entries = {};

  @override
  List<MoodEntry> all() => _newestFirst(_entries.values);

  @override
  Future<void> save(MoodEntry entry) async => _entries[entry.id] = entry;

  @override
  Future<void> saveAll(Iterable<MoodEntry> entries) async {
    for (final entry in entries) {
      _entries[entry.id] = entry;
    }
  }

  @override
  Future<void> delete(String id) async => _entries.remove(id);

  @override
  Future<void> deleteWhere(bool Function(MoodEntry entry) test) async =>
      _entries.removeWhere((_, entry) => test(entry));

  @override
  Future<void> clear() async => _entries.clear();
}
