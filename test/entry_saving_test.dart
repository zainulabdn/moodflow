import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:moodflow/data/entry_repository.dart';
import 'package:moodflow/data/models/mood_entry.dart';
import 'package:moodflow/data/models/mood_type.dart';
import 'package:moodflow/data/providers.dart';
import 'package:moodflow/data/settings_repository.dart';

final now = DateTime(2026, 11, 28, 15);

MoodEntry sample({
  String id = 'a',
  DateTime? at,
  MoodType mood = MoodType.good,
}) {
  return MoodEntry(
    id: id,
    createdAt: at ?? now,
    mood: mood,
    energy: 4,
    activities: const ['Exercise', 'Music'],
    people: const ['Friends'],
    tags: const ['health'],
    note: 'Q: What made you feel this way?\nA long run, "finally".',
    reflectionPromptId: 'checkin',
  );
}

void main() {
  group('HiveEntryRepository', () {
    late Directory dir;

    setUp(() async {
      dir = await Directory.systemTemp.createTemp('moodflow_test_');
      Hive.init(dir.path);
    });

    tearDown(() async {
      await Hive.close();
      await dir.delete(recursive: true);
    });

    test('saves an entry and reads every field back', () async {
      final repo = await HiveEntryRepository.open();
      final entry = sample();

      await repo.save(entry);

      expect(repo.all(), [entry]);
    });

    test('keeps entries after the box is closed and reopened', () async {
      final entry = sample();
      await (await HiveEntryRepository.open()).save(entry);
      await Hive.close();

      Hive.init(dir.path);
      final reopened = await HiveEntryRepository.open();

      expect(reopened.all(), [entry]);
    });

    test('returns entries newest first', () async {
      final repo = await HiveEntryRepository.open();
      final old = sample(id: 'old', at: now.subtract(const Duration(days: 2)));
      final mid = sample(id: 'mid', at: now.subtract(const Duration(days: 1)));
      final recent = sample(id: 'new');

      await repo.saveAll([mid, recent, old]);

      expect(repo.all().map((e) => e.id), ['new', 'mid', 'old']);
    });

    test('saving the same id again replaces the entry', () async {
      final repo = await HiveEntryRepository.open();
      await repo.save(sample());
      await repo.save(sample().copyWith(mood: MoodType.sad, note: 'changed'));

      final stored = repo.all().single;
      expect(stored.mood, MoodType.sad);
      expect(stored.note, 'changed');
    });

    test('deletes one entry, or every entry matching a test', () async {
      final repo = await HiveEntryRepository.open();
      await repo.saveAll([
        sample(id: 'mine'),
        sample(id: '${MoodEntry.seedPrefix}1'),
        sample(id: '${MoodEntry.seedPrefix}2'),
      ]);

      await repo.deleteWhere((entry) => entry.isSeed);
      expect(repo.all().map((e) => e.id), ['mine']);

      await repo.delete('mine');
      expect(repo.all(), isEmpty);
    });

    test('settings survive a restart too', () async {
      const settings = AppSettings(
        name: 'Zain',
        premium: true,
        reminderEnabled: true,
        reminderMinutes: 7 * 60 + 30,
        themeMode: ThemeMode.dark,
        haptics: false,
      );
      await (await HiveSettingsRepository.open()).save(settings);
      await Hive.close();

      Hive.init(dir.path);
      expect((await HiveSettingsRepository.open()).load(), settings);
    });
  });

  group('entriesProvider', () {
    late MemoryEntryRepository repo;
    late ProviderContainer container;

    setUp(() {
      repo = MemoryEntryRepository();
      container = ProviderContainer(
        overrides: [
          entryRepositoryProvider.overrideWithValue(repo),
          settingsRepositoryProvider.overrideWithValue(
            MemorySettingsRepository(),
          ),
          clockProvider.overrideWithValue(() => now),
        ],
      );
      addTearDown(container.dispose);
    });

    test('saving updates both the store and what the app sees', () async {
      expect(container.read(entriesProvider), isEmpty);
      expect(container.read(todayEntryProvider), isNull);
      expect(container.read(streakProvider), 0);

      final entry = sample();
      await container.read(entriesProvider.notifier).save(entry);

      expect(repo.all(), [entry]);
      expect(container.read(entriesProvider), [entry]);
      expect(container.read(todayEntryProvider), entry);
      expect(container.read(streakProvider), 1);
    });

    test('removing an entry takes it out of the store', () async {
      final notifier = container.read(entriesProvider.notifier);
      await notifier.save(sample(id: 'a'));
      await notifier.save(sample(id: 'b'));

      await notifier.remove('a');

      expect(repo.all().map((e) => e.id), ['b']);
      expect(container.read(entriesProvider).map((e) => e.id), ['b']);
    });

    test('demo data can be switched on and off without touching real '
        'entries', () async {
      final notifier = container.read(entriesProvider.notifier);
      final mine = sample(id: 'mine');
      await notifier.save(mine);

      await notifier.setSeedData(true);
      final withDemo = container.read(entriesProvider);
      expect(withDemo.length, greaterThan(20));
      expect(withDemo.where((e) => !e.isSeed), [mine]);

      // Switching it on twice must not double the demo entries.
      await notifier.setSeedData(true);
      expect(container.read(entriesProvider).length, withDemo.length);

      await notifier.setSeedData(false);
      expect(container.read(entriesProvider), [mine]);
    });
  });
}
