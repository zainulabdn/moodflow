
import '../../core/dates.dart';
import '../../data/models/mood_entry.dart';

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
