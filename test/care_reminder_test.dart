import 'package:flutter_test/flutter_test.dart';

import 'package:fall_detection_app/models/care_reminder.dart';
import 'package:fall_detection_app/utils/formatters.dart';

CareReminder _reminder({
  int id = 1,
  ReminderCategory category = ReminderCategory.medication,
  ReminderRepeat repeat = ReminderRepeat.daily,
  Set<int> weekdays = const {},
  DateTime? date,
  bool enabled = true,
  int hour = 9,
  int minute = 30,
}) {
  return CareReminder(
    id: id,
    title: 'Take medication',
    notes: 'After breakfast',
    category: category,
    hour: hour,
    minute: minute,
    repeat: repeat,
    weekdays: weekdays,
    date: date,
    enabled: enabled,
    createdAt: DateTime(2026, 5, 1, 8),
  );
}

void main() {
  group('CareReminder JSON', () {
    test('round-trips all fields and sorts weekdays', () {
      final original = _reminder(
        id: 7,
        category: ReminderCategory.appointment,
        repeat: ReminderRepeat.weekly,
        weekdays: {DateTime.friday, DateTime.monday, DateTime.wednesday},
        date: DateTime(2026, 6, 1),
      );

      final restored = CareReminder.fromJson(original.toJson());

      expect(restored.id, 7);
      expect(restored.title, original.title);
      expect(restored.notes, original.notes);
      expect(restored.category, ReminderCategory.appointment);
      expect(restored.hour, 9);
      expect(restored.minute, 30);
      expect(restored.repeat, ReminderRepeat.weekly);
      expect(restored.weekdays, {1, 3, 5});
      expect(restored.date, DateTime(2026, 6, 1));
      expect(restored.enabled, isTrue);
      expect(restored.createdAt, DateTime(2026, 5, 1, 8));
    });

    test('falls back to safe defaults for malformed data', () {
      final restored = CareReminder.fromJson({
        'weekdays': [0, 2, 9, 'bad'],
        'hour': 99,
        'minute': -5,
      });

      expect(restored.id, 0);
      expect(restored.title, 'Care reminder');
      expect(restored.category, ReminderCategory.medication);
      expect(restored.repeat, ReminderRepeat.once);
      expect(restored.weekdays, {2});
      expect(restored.hour, 23);
      expect(restored.minute, 0);
      expect(restored.enabled, isTrue);
    });
  });

  group('next occurrence', () {
    test('daily reminder rolls to tomorrow after its time', () {
      final reminder = _reminder();

      expect(
        reminder.nextOccurrence(DateTime(2026, 5, 11, 10)),
        DateTime(2026, 5, 12, 9, 30),
      );
      expect(
        reminder.nextOccurrence(DateTime(2026, 5, 11, 9)),
        DateTime(2026, 5, 11, 9, 30),
      );
    });

    test('weekly reminder picks the next selected day', () {
      final reminder = _reminder(
        repeat: ReminderRepeat.weekly,
        weekdays: {DateTime.wednesday},
      );

      final occurrence = reminder.nextOccurrence(DateTime(2026, 5, 11, 10));

      expect(occurrence, DateTime(2026, 5, 13, 9, 30));
      expect(occurrence!.weekday, DateTime.wednesday);
    });

    test('weekly reminder skips to next week when today already passed', () {
      final reminder = _reminder(
        repeat: ReminderRepeat.weekly,
        weekdays: {DateTime.monday},
      );

      expect(
        reminder.nextOccurrence(DateTime(2026, 5, 11, 10)),
        DateTime(2026, 5, 18, 9, 30),
      );
    });

    test('one-time reminder only occurs in the future', () {
      final reminder = _reminder(
        repeat: ReminderRepeat.once,
        date: DateTime(2026, 5, 11),
      );

      expect(
        reminder.nextOccurrence(DateTime(2026, 5, 11, 9)),
        DateTime(2026, 5, 11, 9, 30),
      );
      expect(
        reminder.nextOccurrence(DateTime(2026, 5, 11, 10)),
        isNull,
      );
    });

    test('disabled reminders have no next occurrence', () {
      final reminder = _reminder(enabled: false);

      expect(reminder.nextOccurrence(DateTime(2026, 5, 11)), isNull);
    });
  });

  group('occursOn', () {
    final monday = DateTime(2026, 5, 11);

    test('daily reminders occur every day', () {
      expect(_reminder().occursOn(monday), isTrue);
    });

    test('weekly reminders only occur on selected days', () {
      final reminder = _reminder(
        repeat: ReminderRepeat.weekly,
        weekdays: {DateTime.wednesday},
      );

      expect(reminder.occursOn(monday), isFalse);
      expect(reminder.occursOn(DateTime(2026, 5, 13)), isTrue);
    });

    test('one-time reminders only occur on their date', () {
      final reminder = _reminder(
        repeat: ReminderRepeat.once,
        date: DateTime(2026, 5, 12),
      );

      expect(reminder.occursOn(monday), isFalse);
      expect(reminder.occursOn(DateTime(2026, 5, 12)), isTrue);
    });
  });

  test('formats reminder weekdays', () {
    expect(
      formatReminderWeekdays({DateTime.monday, DateTime.tuesday}),
      'Mon, Tue',
    );
    expect(
      formatReminderWeekdays({
        DateTime.monday,
        DateTime.tuesday,
        DateTime.wednesday,
        DateTime.thursday,
        DateTime.friday,
      }),
      'Weekdays',
    );
    expect(
      formatReminderWeekdays({DateTime.saturday, DateTime.sunday}),
      'Weekends',
    );
    expect(formatReminderWeekdays(const <int>{}), 'No days selected');
  });
}
