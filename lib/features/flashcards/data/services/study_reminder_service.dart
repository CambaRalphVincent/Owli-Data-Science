import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as timezone_data;
import 'package:timezone/timezone.dart' as tz;

class StudyReminderService {
  StudyReminderService._();

  static final StudyReminderService instance = StudyReminderService._();
  static const int _notificationId = 440;
  static const String _enabledKey = 'study_reminder_enabled';
  static const String _hourKey = 'study_reminder_hour';
  static const String _minuteKey = 'study_reminder_minute';

  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) return;
    timezone_data.initializeTimeZones();
    final TimezoneInfo zone = await FlutterTimezone.getLocalTimezone();
    tz.setLocalLocation(tz.getLocation(zone.identifier));
    await _notifications.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(),
      ),
    );
    _initialized = true;
  }

  Future<TimeOfDay?> loadDailyReminder() async {
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    if (!(preferences.getBool(_enabledKey) ?? false)) return null;
    return TimeOfDay(
      hour: preferences.getInt(_hourKey) ?? 20,
      minute: preferences.getInt(_minuteKey) ?? 0,
    );
  }

  Future<bool> scheduleDailyReminder(TimeOfDay time) async {
    await initialize();
    final bool permitted = await _requestPermission();
    if (!permitted) return false;

    final tz.TZDateTime now = tz.TZDateTime.now(tz.local);
    tz.TZDateTime firstTime = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      time.hour,
      time.minute,
    );
    if (!firstTime.isAfter(now)) {
      firstTime = firstTime.add(const Duration(days: 1));
    }

    await _notifications.zonedSchedule(
      id: _notificationId,
      title: 'Time for a study session',
      body: 'A little review today keeps your study streak going.',
      scheduledDate: firstTime,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'owli_study_reminders',
          'Study reminders',
          channelDescription: 'Opt-in daily reminders to review your studies.',
          importance: Importance.defaultImportance,
          priority: Priority.defaultPriority,
        ),
        iOS: DarwinNotificationDetails(),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );

    final SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_enabledKey, true);
    await preferences.setInt(_hourKey, time.hour);
    await preferences.setInt(_minuteKey, time.minute);
    return true;
  }

  Future<void> cancelDailyReminder() async {
    await initialize();
    await _notifications.cancel(id: _notificationId);
    final SharedPreferences preferences = await SharedPreferences.getInstance();
    await preferences.setBool(_enabledKey, false);
  }

  Future<bool> _requestPermission() async {
    final AndroidFlutterLocalNotificationsPlugin? android =
        _notifications.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      return await android.requestNotificationsPermission() ?? false;
    }

    final IOSFlutterLocalNotificationsPlugin? ios =
        _notifications.resolvePlatformSpecificImplementation<
            IOSFlutterLocalNotificationsPlugin>();
    if (ios != null) {
      return await ios.requestPermissions(
            alert: true,
            badge: true,
            sound: true,
          ) ??
          false;
    }
    return false;
  }
}
