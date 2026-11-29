
/// The daily check-in reminder.
abstract interface class NotificationService {
  /// Asks the system for permission to show notifications. Returns whether
  /// reminders can be shown.
  Future<bool> requestPermission();

  /// Schedules the reminder every day at [minutesOfDay] (minutes since
  /// midnight, local time), replacing any earlier schedule.
  Future<void> scheduleDaily(int minutesOfDay);

  Future<void> cancel();
}

/// Does nothing. Used in tests and on platforms without notifications.
class NoopNotificationService implements NotificationService {
  const NoopNotificationService();

  @override
  Future<bool> requestPermission() async => true;

  @override
  Future<void> scheduleDaily(int minutesOfDay) async {}

  @override
  Future<void> cancel() async {}
}
