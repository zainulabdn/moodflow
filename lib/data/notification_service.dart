import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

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

class LocalNotificationService implements NotificationService {
  LocalNotificationService();

  static const _reminderId = 1;

  final _plugin = FlutterLocalNotificationsPlugin();
  bool _ready = false;

  Future<void> _ensureReady() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    try {
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
    } catch (error) {
      // Unknown zone name: fall back to UTC rather than failing. The
      // reminder then fires at the right UTC time, which may be off by the
      // local offset, but the app keeps working.
      debugPrint('MoodFlow: could not resolve local time zone: $error');
    }
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
    );
    _ready = true;
  }

  @override
  Future<bool> requestPermission() async {
    try {
      await _ensureReady();
      final android = _plugin
          .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin
          >();
      if (android != null) {
        return await android.requestNotificationsPermission() ?? false;
      }
      final ios = _plugin
          .resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin
          >();
      if (ios != null) {
        return await ios.requestPermissions(alert: true, sound: true) ?? false;
      }
      return false;
    } catch (error) {
      debugPrint('MoodFlow: notification permission failed: $error');
      return false;
    }
  }

  @override
  Future<void> scheduleDaily(int minutesOfDay) async {
    try {
      await _ensureReady();
      final now = tz.TZDateTime.now(tz.local);
      var first = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day,
        minutesOfDay ~/ 60,
        minutesOfDay % 60,
      );
      if (!first.isAfter(now)) first = first.add(const Duration(days: 1));

      await _plugin.cancel(id: _reminderId);
      await _plugin.zonedSchedule(
        id: _reminderId,
        title: 'How are you feeling?',
        body: 'Take a minute for your daily check-in.',
        scheduledDate: first,
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'daily_checkin',
            'Daily check-in',
            channelDescription: 'A gentle reminder to log your mood',
            importance: Importance.defaultImportance,
            priority: Priority.defaultPriority,
          ),
          iOS: DarwinNotificationDetails(),
        ),
        // Inexact is enough for a mood reminder and needs no special
        // exact-alarm permission on Android.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        // Repeat every day at the same local time.
        matchDateTimeComponents: DateTimeComponents.time,
      );
    } catch (error) {
      debugPrint('MoodFlow: could not schedule reminder: $error');
    }
  }

  @override
  Future<void> cancel() async {
    try {
      await _ensureReady();
      await _plugin.cancel(id: _reminderId);
    } catch (error) {
      debugPrint('MoodFlow: could not cancel reminder: $error');
    }
  }
}
