import 'package:flutter/material.dart';
import 'package:hive/hive.dart';

/// Everything the user can set, plus a few flags the app keeps for itself.
@immutable
class AppSettings {
  const AppSettings({
    this.name = '',
    this.premium = false,
    this.reminderEnabled = false,
    this.reminderMinutes = 20 * 60,
    this.themeMode = ThemeMode.system,
    this.seedData = false,
    this.insightsSeen = 0,
    this.haptics = true,
  });

  final String name;

  /// Set by the mock purchase on the paywall.
  final bool premium;
  final bool reminderEnabled;

  /// Reminder time as minutes since midnight. Default is 8:00 PM.
  final int reminderMinutes;
  final ThemeMode themeMode;

  /// Whether the 30 days of demo entries are currently loaded.
  final bool seedData;

  /// Number of entries the last time the user looked at Insights. Drives the
  /// badge dot on the nav bar.
  final int insightsSeen;
  final bool haptics;

  String get displayName => name.trim().isEmpty ? 'friend' : name.trim();

  AppSettings copyWith({
    String? name,
    bool? premium,
    bool? reminderEnabled,
    int? reminderMinutes,
    ThemeMode? themeMode,
    bool? seedData,
    int? insightsSeen,
    bool? haptics,
  }) {
    return AppSettings(
      name: name ?? this.name,
      premium: premium ?? this.premium,
      reminderEnabled: reminderEnabled ?? this.reminderEnabled,
      reminderMinutes: reminderMinutes ?? this.reminderMinutes,
      themeMode: themeMode ?? this.themeMode,
      seedData: seedData ?? this.seedData,
      insightsSeen: insightsSeen ?? this.insightsSeen,
      haptics: haptics ?? this.haptics,
    );
  }

  Map<String, dynamic> toMap() => {
    'name': name,
    'premium': premium,
    'reminderEnabled': reminderEnabled,
    'reminderMinutes': reminderMinutes,
    'themeMode': themeMode.name,
    'seedData': seedData,
    'insightsSeen': insightsSeen,
    'haptics': haptics,
  };

  factory AppSettings.fromMap(Map<dynamic, dynamic> map) {
    const defaults = AppSettings();
    T read<T>(String key, T fallback) {
      final value = map[key];
      return value is T ? value : fallback;
    }

    final themeName = map['themeMode'];
    return AppSettings(
      name: read('name', defaults.name),
      premium: read('premium', defaults.premium),
      reminderEnabled: read('reminderEnabled', defaults.reminderEnabled),
      reminderMinutes: read('reminderMinutes', defaults.reminderMinutes),
      themeMode: ThemeMode.values.firstWhere(
        (mode) => mode.name == themeName,
        orElse: () => defaults.themeMode,
      ),
      seedData: read('seedData', defaults.seedData),
      insightsSeen: read('insightsSeen', defaults.insightsSeen),
      haptics: read('haptics', defaults.haptics),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is AppSettings &&
      other.name == name &&
      other.premium == premium &&
      other.reminderEnabled == reminderEnabled &&
      other.reminderMinutes == reminderMinutes &&
      other.themeMode == themeMode &&
      other.seedData == seedData &&
      other.insightsSeen == insightsSeen &&
      other.haptics == haptics;

  @override
  int get hashCode => Object.hash(
    name,
    premium,
    reminderEnabled,
    reminderMinutes,
    themeMode,
    seedData,
    insightsSeen,
    haptics,
  );
}

abstract interface class SettingsRepository {
  AppSettings load();
  Future<void> save(AppSettings settings);
}

class HiveSettingsRepository implements SettingsRepository {
  HiveSettingsRepository(this._box);

  static const boxName = 'settings';
  static const _key = 'app';

  final Box<dynamic> _box;

  static Future<HiveSettingsRepository> open() async {
    return HiveSettingsRepository(await Hive.openBox<dynamic>(boxName));
  }

  @override
  AppSettings load() {
    final raw = _box.get(_key);
    return raw is Map ? AppSettings.fromMap(raw) : const AppSettings();
  }

  @override
  Future<void> save(AppSettings settings) => _box.put(_key, settings.toMap());
}

class MemorySettingsRepository implements SettingsRepository {
  MemorySettingsRepository([this._settings = const AppSettings()]);

  AppSettings _settings;

  @override
  AppSettings load() => _settings;

  @override
  Future<void> save(AppSettings settings) async => _settings = settings;
}
