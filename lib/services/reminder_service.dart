import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/care_reminder.dart';
import '../models/notification_alert_mode.dart';
import 'local_notification_service.dart';

class ReminderService extends ChangeNotifier {
  ReminderService({required LocalNotificationService notifications})
      : _notifications = notifications;

  static const String _storageKey = 'care_reminders_v1';
  static const String _alertModeKey = 'notification_alert_mode_v1';

  final LocalNotificationService _notifications;

  SharedPreferences? _prefs;
  List<CareReminder> _reminders = [];
  NotificationAlertMode _alertMode = NotificationAlertMode.sound;

  List<CareReminder> get reminders => List.unmodifiable(_reminders);

  NotificationAlertMode get alertMode => _alertMode;

  bool get isSilentMode => _alertMode == NotificationAlertMode.silent;

  Future<void> load() async {
    try {
      _prefs = await SharedPreferences.getInstance();
      _alertMode = _parseAlertMode(_prefs?.getString(_alertModeKey));
      final raw = _prefs?.getString(_storageKey);
      if (raw != null) {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          _reminders = [
            for (final item in decoded)
              if (item is Map)
                CareReminder.fromJson(Map<String, dynamic>.from(item)),
          ];
        }
      }
    } catch (error) {
      debugPrint('Could not load care reminders: $error');
      _reminders = [];
    }

    _assignMissingIds();
    _disableExpiredOneTimeReminders();
    await _rescheduleAll();
    await _persist();
    notifyListeners();
  }

  Future<bool> requestNotificationPermission() {
    return _notifications.requestPermission();
  }

  Future<void> setAlertMode(NotificationAlertMode mode) async {
    if (mode == _alertMode) return;
    _alertMode = mode;

    try {
      await _prefs?.setString(_alertModeKey, mode.name);
    } catch (error) {
      debugPrint('Could not save notification alert mode: $error');
    }

    await _rescheduleAll();
    notifyListeners();
  }

  Future<CareReminder> save(CareReminder reminder) async {
    final previous = _find(reminder.id);
    final CareReminder saved;

    if (reminder.id == 0) {
      saved = reminder.copyWith(id: _nextId());
      _reminders.add(saved);
    } else {
      final index = _reminders.indexWhere((item) => item.id == reminder.id);
      saved = reminder;
      if (index == -1) {
        _reminders.add(saved);
      } else {
        _reminders[index] = saved;
      }
    }

    if (previous != null) {
      await _notifications.cancel(previous);
    }
    await _notifications.cancel(saved);
    if (saved.enabled) {
      await _notifications.schedule(saved, mode: _alertMode);
    }
    await _persist();
    notifyListeners();
    return saved;
  }

  Future<void> setEnabled(CareReminder reminder, bool enabled) async {
    final index = _reminders.indexWhere((item) => item.id == reminder.id);
    if (index == -1) return;

    final updated = _reminders[index].copyWith(enabled: enabled);
    _reminders[index] = updated;

    await _notifications.cancel(updated);
    if (updated.enabled) {
      await _notifications.schedule(updated, mode: _alertMode);
    }
    await _persist();
    notifyListeners();
  }

  Future<void> delete(CareReminder reminder) async {
    final existing = _find(reminder.id);
    if (existing == null) return;

    await _notifications.cancel(existing);
    _reminders.removeWhere((item) => item.id == reminder.id);
    await _persist();
    notifyListeners();
  }

  CareReminder? _find(int id) {
    if (id == 0) return null;
    for (final reminder in _reminders) {
      if (reminder.id == id) return reminder;
    }
    return null;
  }

  int _nextId() {
    var highest = 0;
    for (final reminder in _reminders) {
      if (reminder.id > highest) highest = reminder.id;
    }
    return highest + 1;
  }

  void _assignMissingIds() {
    final usedIds = <int>{};
    var highest = 0;
    for (var index = 0; index < _reminders.length; index++) {
      final reminder = _reminders[index];
      if (reminder.id > highest) highest = reminder.id;
      if (reminder.id <= 0 || usedIds.contains(reminder.id)) {
        highest += 1;
        _reminders[index] = reminder.copyWith(id: highest);
      }
      usedIds.add(_reminders[index].id);
    }
  }

  void _disableExpiredOneTimeReminders() {
    final now = DateTime.now();
    for (var index = 0; index < _reminders.length; index++) {
      final reminder = _reminders[index];
      if (!reminder.enabled || reminder.repeat != ReminderRepeat.once) {
        continue;
      }
      final date = reminder.date;
      if (date == null || !reminder.timeOn(date).isAfter(now)) {
        _reminders[index] = reminder.copyWith(enabled: false);
      }
    }
  }

  Future<void> _rescheduleAll() async {
    for (final reminder in _reminders) {
      await _notifications.cancel(reminder);
      if (reminder.enabled) {
        await _notifications.schedule(reminder, mode: _alertMode);
      }
    }
  }

  NotificationAlertMode _parseAlertMode(String? raw) {
    for (final mode in NotificationAlertMode.values) {
      if (mode.name == raw) return mode;
    }
    return NotificationAlertMode.sound;
  }

  Future<void> _persist() async {
    try {
      final encoded = jsonEncode([
        for (final reminder in _reminders) reminder.toJson(),
      ]);
      await _prefs?.setString(_storageKey, encoded);
    } catch (error) {
      debugPrint('Could not save care reminders: $error');
    }
  }
}
