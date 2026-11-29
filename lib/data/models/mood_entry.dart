import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../core/dates.dart';
import 'mood_type.dart';

/// One check-in.
@immutable
class MoodEntry {
  const MoodEntry({
    required this.id,
    required this.createdAt,
    required this.mood,
    required this.energy,
    this.activities = const [],
    this.people = const [],
    this.tags = const [],
    this.note,
    this.reflectionPromptId,
  });

  final String id;
  final DateTime createdAt;
  final MoodType mood;

  /// 1 (drained) to 5 (buzzing).
  final int energy;
  final List<String> activities;
  final List<String> people;

  /// Optional tags picked during a reflection.
  final List<String> tags;

  /// Reflection answers or a free note.
  final String? note;
  final String? reflectionPromptId;

  /// Entries created by the demo-data toggle carry this id prefix so they
  /// can be removed again without touching real entries.
  static const seedPrefix = 'seed-';

  bool get isSeed => id.startsWith(seedPrefix);

  String get dayKey => dayKeyOf(createdAt);

  static final _random = Random();

  static String newId([DateTime? now]) {
    final stamp = (now ?? DateTime.now()).microsecondsSinceEpoch;
    final salt = _random.nextInt(0xFFFFFF).toRadixString(16).padLeft(6, '0');
    return '$stamp-$salt';
  }

  MoodEntry copyWith({
    MoodType? mood,
    int? energy,
    List<String>? activities,
    List<String>? people,
    List<String>? tags,
    String? note,
    String? reflectionPromptId,
  }) {
    return MoodEntry(
      id: id,
      createdAt: createdAt,
      mood: mood ?? this.mood,
      energy: energy ?? this.energy,
      activities: activities ?? this.activities,
      people: people ?? this.people,
      tags: tags ?? this.tags,
      note: note ?? this.note,
      reflectionPromptId: reflectionPromptId ?? this.reflectionPromptId,
    );
  }

  Map<String, dynamic> toMap() => {
    'id': id,
    'createdAt': createdAt.millisecondsSinceEpoch,
    'mood': mood.name,
    'energy': energy,
    'activities': activities,
    'people': people,
    'tags': tags,
    'note': note,
    'reflectionPromptId': reflectionPromptId,
  };

  factory MoodEntry.fromMap(Map<dynamic, dynamic> map) {
    List<String> strings(Object? value) =>
        value is List ? value.map((e) => e.toString()).toList() : const [];

    final energy = map['energy'];
    final createdAt = map['createdAt'];
    return MoodEntry(
      id: map['id'].toString(),
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        createdAt is int ? createdAt : 0,
      ),
      mood: MoodType.fromName(map['mood']),
      energy: energy is int ? energy.clamp(1, 5) : 3,
      activities: strings(map['activities']),
      people: strings(map['people']),
      tags: strings(map['tags']),
      note: map['note'] as String?,
      reflectionPromptId: map['reflectionPromptId'] as String?,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is MoodEntry &&
      other.id == id &&
      other.createdAt == createdAt &&
      other.mood == mood &&
      other.energy == energy &&
      listEquals(other.activities, activities) &&
      listEquals(other.people, people) &&
      listEquals(other.tags, tags) &&
      other.note == note &&
      other.reflectionPromptId == reflectionPromptId;

  @override
  int get hashCode => Object.hash(id, createdAt, mood, energy, note);

  @override
  String toString() => 'MoodEntry($id, ${mood.name}, $createdAt)';
}
