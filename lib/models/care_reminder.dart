enum ReminderCategory { medication, deviceCheck, appointment }

enum ReminderRepeat { once, daily, weekly }

extension ReminderCategoryInfo on ReminderCategory {
  String get label {
    return switch (this) {
      ReminderCategory.medication => 'Medication',
      ReminderCategory.deviceCheck => 'Device check',
      ReminderCategory.appointment => 'Appointment',
    };
  }

  String get notificationBody {
    return switch (this) {
      ReminderCategory.medication => 'Time to take your medication.',
      ReminderCategory.deviceCheck => 'Time to check your FallCare device.',
      ReminderCategory.appointment => 'You have a care appointment scheduled.',
    };
  }
}

extension ReminderRepeatInfo on ReminderRepeat {
  String get label {
    return switch (this) {
      ReminderRepeat.once => 'One time',
      ReminderRepeat.daily => 'Every day',
      ReminderRepeat.weekly => 'Selected days',
    };
  }
}

class CareReminder {
  const CareReminder({
    this.id = 0,
    required this.title,
    this.notes = '',
    required this.category,
    required this.hour,
    required this.minute,
    required this.repeat,
    this.weekdays = const {},
    this.date,
    this.enabled = true,
    required this.createdAt,
  });

  final int id;
  final String title;
  final String notes;
  final ReminderCategory category;
  final int hour;
  final int minute;
  final ReminderRepeat repeat;
  final Set<int> weekdays;
  final DateTime? date;
  final bool enabled;
  final DateTime createdAt;

  DateTime? nextOccurrence(DateTime from) {
    if (!enabled) return null;

    if (repeat == ReminderRepeat.once) {
      final day = date;
      if (day == null) return null;
      final occurrence = DateTime(day.year, day.month, day.day, hour, minute);
      return occurrence.isAfter(from) ? occurrence : null;
    }

    if (repeat == ReminderRepeat.daily) {
      var occurrence = DateTime(from.year, from.month, from.day, hour, minute);
      if (!occurrence.isAfter(from)) {
        occurrence = DateTime(from.year, from.month, from.day + 1, hour, minute);
      }
      return occurrence;
    }

    if (weekdays.isEmpty) return null;

    for (var offset = 0; offset <= 7; offset++) {
      final day = DateTime(from.year, from.month, from.day + offset);
      if (!weekdays.contains(day.weekday)) continue;
      final occurrence = DateTime(
        day.year,
        day.month,
        day.day,
        hour,
        minute,
      );
      if (occurrence.isAfter(from)) return occurrence;
    }
    return null;
  }

  bool occursOn(DateTime day) {
    return switch (repeat) {
      ReminderRepeat.daily => true,
      ReminderRepeat.weekly => weekdays.contains(day.weekday),
      ReminderRepeat.once =>
        date != null &&
            date!.year == day.year &&
            date!.month == day.month &&
            date!.day == day.day,
    };
  }

  DateTime timeOn(DateTime day) {
    return DateTime(day.year, day.month, day.day, hour, minute);
  }

  CareReminder copyWith({
    int? id,
    String? title,
    String? notes,
    ReminderCategory? category,
    int? hour,
    int? minute,
    ReminderRepeat? repeat,
    Set<int>? weekdays,
    DateTime? date,
    bool? enabled,
  }) {
    return CareReminder(
      id: id ?? this.id,
      title: title ?? this.title,
      notes: notes ?? this.notes,
      category: category ?? this.category,
      hour: hour ?? this.hour,
      minute: minute ?? this.minute,
      repeat: repeat ?? this.repeat,
      weekdays: weekdays ?? this.weekdays,
      date: date ?? this.date,
      enabled: enabled ?? this.enabled,
      createdAt: createdAt,
    );
  }

  Map<String, dynamic> toJson() {
    final sortedWeekdays = weekdays.toList()..sort();
    return {
      'id': id,
      'title': title,
      'notes': notes,
      'category': category.name,
      'hour': hour,
      'minute': minute,
      'repeat': repeat.name,
      'weekdays': sortedWeekdays,
      'date': date?.toIso8601String(),
      'enabled': enabled,
      'createdAt': createdAt.toIso8601String(),
    };
  }

  factory CareReminder.fromJson(Map<String, dynamic> json) {
    final rawWeekdays = json['weekdays'];
    final parsedWeekdays = <int>{};
    if (rawWeekdays is List) {
      for (final value in rawWeekdays) {
        if (value is num) {
          final day = value.toInt();
          if (day >= DateTime.monday && day <= DateTime.sunday) {
            parsedWeekdays.add(day);
          }
        }
      }
    }

    return CareReminder(
      id: (json['id'] as num?)?.toInt() ?? 0,
      title: json['title'] as String? ?? 'Care reminder',
      notes: json['notes'] as String? ?? '',
      category: _parseCategory(json['category'] as String?),
      hour: ((json['hour'] as num?)?.toInt() ?? 9).clamp(0, 23).toInt(),
      minute: ((json['minute'] as num?)?.toInt() ?? 0).clamp(0, 59).toInt(),
      repeat: _parseRepeat(json['repeat'] as String?),
      weekdays: parsedWeekdays,
      date: DateTime.tryParse(json['date'] as String? ?? ''),
      enabled: json['enabled'] as bool? ?? true,
      createdAt:
          DateTime.tryParse(json['createdAt'] as String? ?? '') ??
              DateTime.now(),
    );
  }

  static ReminderCategory _parseCategory(String? value) {
    for (final category in ReminderCategory.values) {
      if (category.name == value) return category;
    }
    return ReminderCategory.medication;
  }

  static ReminderRepeat _parseRepeat(String? value) {
    for (final repeat in ReminderRepeat.values) {
      if (repeat.name == value) return repeat;
    }
    return ReminderRepeat.once;
  }
}
