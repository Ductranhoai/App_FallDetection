import 'package:flutter/material.dart';

import '../models/care_reminder.dart';
import 'reminder_kit.dart';

class MonthCalendar extends StatelessWidget {
  const MonthCalendar({
    super.key,
    required this.month,
    required this.selectedDay,
    required this.reminders,
    this.onSelectDay,
    this.compact = false,
  });

  final DateTime month;
  final DateTime selectedDay;
  final List<CareReminder> reminders;
  final ValueChanged<DateTime>? onSelectDay;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final first = DateTime(month.year, month.month);
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final leading = first.weekday - DateTime.monday;
    final rows = ((leading + daysInMonth + 6) ~/ 7);
    final today = DateTime.now();
    final active = reminders.where((item) => item.enabled).toList();
    final labels = compact
        ? const ['M', 'T', 'W', 'T', 'F', 'S', 'S']
        : const ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            for (final label in labels)
              Expanded(
                child: Center(
                  child: Text(
                    label,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
          ],
        ),
        SizedBox(height: compact ? 6 : 8),
        GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          itemCount: rows * 7,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: 7,
            mainAxisExtent: compact ? 28 : 46,
            crossAxisSpacing: compact ? 2 : 4,
            mainAxisSpacing: compact ? 2 : 4,
          ),
          itemBuilder: (context, index) {
            final dayNumber = index - leading + 1;
            if (dayNumber < 1 || dayNumber > daysInMonth) {
              return const SizedBox.shrink();
            }

            final day = DateTime(month.year, month.month, dayNumber);
            final selected = _isSameDay(day, selectedDay);
            final isToday = _isSameDay(day, today);
            final dayReminders = active
                .where((reminder) => reminder.occursOn(day))
                .toList();
            final primary = theme.colorScheme.primary;
            final foreground = selected
                ? theme.colorScheme.onPrimary
                : isToday
                    ? primary
                    : theme.colorScheme.onSurface;

            return InkWell(
              onTap: onSelectDay == null ? null : () => onSelectDay!(day),
              borderRadius: BorderRadius.circular(compact ? 8 : 12),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                decoration: BoxDecoration(
                  color: selected
                      ? primary
                      : isToday
                          ? primary.withValues(alpha: 0.1)
                          : Colors.transparent,
                  borderRadius: BorderRadius.circular(compact ? 8 : 12),
                  border: isToday && !selected
                      ? Border.all(color: primary.withValues(alpha: 0.4))
                      : null,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '$dayNumber',
                      style: theme.textTheme.labelMedium?.copyWith(
                        fontSize: compact ? 11 : 13,
                        fontWeight:
                            selected || isToday ? FontWeight.w800 : FontWeight.w600,
                        color: foreground,
                      ),
                    ),
                    SizedBox(height: compact ? 6 : 7),
                    SizedBox(
                      height: compact ? 3 : 5,
                      child: dayReminders.isEmpty
                          ? null
                          : Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (final reminder
                                    in dayReminders.take(compact ? 3 : 4))
                                  Container(
                                    width: compact ? 3 : 4,
                                    height: compact ? 3 : 4,
                                    margin: const EdgeInsets.symmetric(
                                      horizontal: 1,
                                    ),
                                    decoration: BoxDecoration(
                                      color: selected
                                          ? foreground.withValues(alpha: 0.85)
                                          : reminderCategoryColor(
                                              reminder.category,
                                            ),
                                      shape: BoxShape.circle,
                                    ),
                                  ),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ],
    );
  }
}

bool _isSameDay(DateTime a, DateTime b) {
  return a.year == b.year && a.month == b.month && a.day == b.day;
}
