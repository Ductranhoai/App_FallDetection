import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../models/care_reminder.dart';
import '../models/notification_alert_mode.dart';

class LocalNotificationService {
  static const String _soundChannelId = 'care_reminders_sound';
  static const String _silentChannelId = 'care_reminders_silent';
  static const String _channelDescription =
      'Medication, device checks and appointment reminders';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _ready = false;

  bool get isReady => _ready;

  Future<void> init() async {
    try {
      tz_data.initializeTimeZones();
      try {
        final timezone = await FlutterTimezone.getLocalTimezone();
        tz.setLocalLocation(tz.getLocation(timezone.identifier));
      } catch (error) {
        debugPrint('Could not determine the local timezone: $error');
      }

      const settings = InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      );
      await _plugin.initialize(settings: settings);
      _ready = true;
    } catch (error) {
      _ready = false;
      debugPrint('Could not initialize notifications: $error');
    }
  }

  Future<bool> requestPermission() async {
    if (!_ready) return false;
    if (defaultTargetPlatform != TargetPlatform.android) return true;

    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      return await android?.requestNotificationsPermission() ?? true;
    } catch (error) {
      debugPrint('Could not request notification permission: $error');
      return false;
    }
  }

  Future<bool> schedule(
    CareReminder reminder, {
    required NotificationAlertMode mode,
  }) async {
    if (!_ready || !reminder.enabled) return false;

    try {
      final details = _notificationDetails(mode);
      final notes = reminder.notes.trim();
      final body = notes.isEmpty
          ? reminder.category.notificationBody
          : notes;
      final payload = 'reminder:${reminder.id}';

      switch (reminder.repeat) {
        case ReminderRepeat.once:
          final scheduled = _nextOneTime(reminder);
          if (scheduled == null) return true;
          await _plugin.zonedSchedule(
            id: _baseNotificationId(reminder),
            title: reminder.title,
            body: body,
            payload: payload,
            scheduledDate: scheduled,
            notificationDetails: details,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          );
          break;
        case ReminderRepeat.daily:
          await _plugin.zonedSchedule(
            id: _baseNotificationId(reminder),
            title: reminder.title,
            body: body,
            payload: payload,
            scheduledDate: _nextDaily(reminder),
            notificationDetails: details,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
            matchDateTimeComponents: DateTimeComponents.time,
          );
          break;
        case ReminderRepeat.weekly:
          final weekdays = reminder.weekdays.toList()..sort();
          for (final weekday in weekdays) {
            await _plugin.zonedSchedule(
              id: _baseNotificationId(reminder) + weekday,
              title: reminder.title,
              body: body,
              payload: payload,
              scheduledDate: _nextWeekly(reminder, weekday),
              notificationDetails: details,
              androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
              matchDateTimeComponents: DateTimeComponents.dayOfWeekAndTime,
            );
          }
          break;
      }
      return true;
    } catch (error) {
      debugPrint('Could not schedule reminder ${reminder.id}: $error');
      return false;
    }
  }

  NotificationDetails _notificationDetails(NotificationAlertMode mode) {
    final silent = mode == NotificationAlertMode.silent;
    return NotificationDetails(
      android: AndroidNotificationDetails(
        silent ? _silentChannelId : _soundChannelId,
        silent ? 'Care reminders (silent)' : 'Care reminders',
        channelDescription: _channelDescription,
        importance: Importance.high,
        priority: Priority.high,
        category: AndroidNotificationCategory.reminder,
        playSound: !silent,
        enableVibration: true,
      ),
    );
  }

  Future<void> cancel(CareReminder reminder) async {
    if (!_ready) return;

    try {
      final baseId = _baseNotificationId(reminder);
      for (var offset = 0; offset <= 7; offset++) {
        await _plugin.cancel(id: baseId + offset);
      }
    } catch (error) {
      debugPrint('Could not cancel reminder ${reminder.id}: $error');
    }
  }

  int _baseNotificationId(CareReminder reminder) => reminder.id * 10;

  tz.TZDateTime? _nextOneTime(CareReminder reminder) {
    final date = reminder.date;
    if (date == null) return null;

    final scheduled = tz.TZDateTime(
      tz.local,
      date.year,
      date.month,
      date.day,
      reminder.hour,
      reminder.minute,
    );
    return scheduled.isAfter(tz.TZDateTime.now(tz.local)) ? scheduled : null;
  }

  tz.TZDateTime _nextDaily(CareReminder reminder) {
    final now = tz.TZDateTime.now(tz.local);
    var scheduled = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      reminder.hour,
      reminder.minute,
    );
    if (!scheduled.isAfter(now)) {
      final tomorrow = DateTime(now.year, now.month, now.day + 1);
      scheduled = tz.TZDateTime(
        tz.local,
        tomorrow.year,
        tomorrow.month,
        tomorrow.day,
        reminder.hour,
        reminder.minute,
      );
    }
    return scheduled;
  }

  tz.TZDateTime _nextWeekly(CareReminder reminder, int weekday) {
    final now = tz.TZDateTime.now(tz.local);
    var offset = (weekday - now.weekday) % 7;
    var day = DateTime(now.year, now.month, now.day + offset);
    var scheduled = tz.TZDateTime(
      tz.local,
      day.year,
      day.month,
      day.day,
      reminder.hour,
      reminder.minute,
    );

    if (!scheduled.isAfter(now)) {
      offset += 7;
      day = DateTime(now.year, now.month, now.day + offset);
      scheduled = tz.TZDateTime(
        tz.local,
        day.year,
        day.month,
        day.day,
        reminder.hour,
        reminder.minute,
      );
    }
    return scheduled;
  }
}
