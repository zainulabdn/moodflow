import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:moodflow/data/entry_repository.dart';
import 'package:moodflow/data/models/mood_entry.dart';
import 'package:moodflow/data/models/mood_type.dart';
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
}
