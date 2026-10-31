import 'package:flutter/material.dart';

import '../models/care_reminder.dart';
import '../theme/app_theme.dart';

IconData reminderCategoryIcon(ReminderCategory category) {
  return switch (category) {
    ReminderCategory.medication => Icons.medication_rounded,
    ReminderCategory.deviceCheck => Icons.battery_charging_full_rounded,
    ReminderCategory.appointment => Icons.event_available_rounded,
  };
}

Color reminderCategoryColor(ReminderCategory category) {
  return switch (category) {
    ReminderCategory.medication => AppColors.violet,
    ReminderCategory.deviceCheck => AppColors.warning,
    ReminderCategory.appointment => AppColors.cyan,
  };
}
