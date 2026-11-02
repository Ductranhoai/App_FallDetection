import 'package:flutter/material.dart';

import '../models/care_reminder.dart';
import '../services/reminder_service.dart';
import '../utils/formatters.dart';
import '../widgets/month_calendar.dart';
import '../widgets/reminder_kit.dart';
import '../widgets/ui_kit.dart';
import 'reminder_form_page.dart';

class RemindersPage extends StatefulWidget {
  const RemindersPage({super.key, required this.service});

  final ReminderService service;

  @override
  State<RemindersPage> createState() => _RemindersPageState();
}

class _RemindersPageState extends State<RemindersPage> {
  late DateTime _visibleMonth;
  late DateTime _selectedDay;

  ReminderService get _service => widget.service;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _visibleMonth = DateTime(now.year, now.month);
    _selectedDay = DateTime(now.year, now.month, now.day);
  }

  Future<void> _openForm({CareReminder? reminder}) async {
    final result = await Navigator.of(context).push<ReminderFormResult>(
      MaterialPageRoute(
        builder: (_) => ReminderFormPage(
          service: _service,
          reminder: reminder,
          initialDate: reminder == null ? _selectedDay : null,
        ),
      ),
    );
    if (!mounted || result == null) return;

    final message = switch (result) {
      ReminderFormResult.saved => 'Reminder saved',
      ReminderFormResult.savedWithoutNotifications =>
        'Reminder saved. Enable notifications in Android settings to receive alerts.',
      ReminderFormResult.deleted => 'Reminder deleted',
    };
    _showMessage(message);
  }

  Future<void> _toggle(CareReminder reminder, bool enabled) async {
    final granted = enabled
        ? await _service.requestNotificationPermission()
        : true;
    await _service.setEnabled(reminder, enabled);
    if (!mounted) return;

    if (enabled && !granted) {
      _showMessage(
        'Notifications are disabled. Enable them in Android settings to receive alerts.',
      );
    }
  }

  void _shiftMonth(int offset) {
    final target = DateTime(_visibleMonth.year, _visibleMonth.month + offset);
    final daysInMonth = DateTime(target.year, target.month + 1, 0).day;
    final day = _selectedDay.day.clamp(1, daysInMonth).toInt();
    setState(() {
      _visibleMonth = DateTime(target.year, target.month);
      _selectedDay = DateTime(target.year, target.month, day);
    });
  }

  void _selectDay(DateTime day) {
    setState(() {
      _selectedDay = DateTime(day.year, day.month, day.day);
      _visibleMonth = DateTime(day.year, day.month);
    });
  }

  void _goToday() {
    final now = DateTime.now();
    setState(() {
      _visibleMonth = DateTime(now.year, now.month);
      _selectedDay = DateTime(now.year, now.month, now.day);
    });
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        toolbarHeight: 72,
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Care calendar'),
            Text(
              'Tap a day to see its reminders',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            onPressed: _goToday,
            tooltip: 'Jump to today',
            icon: const Icon(Icons.today_rounded),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: ListenableBuilder(
        listenable: _service,
        builder: (context, _) {
          final now = DateTime.now();
          final all = _service.reminders;
          final active = all.where((item) => item.enabled).toList();
          final selected = active
              .where((item) => item.occursOn(_selectedDay))
              .toList()
            ..sort((a, b) => a.timeOn(_selectedDay).compareTo(
                  b.timeOn(_selectedDay),
                ));
          final sorted = [...all]
            ..sort((a, b) {
              final nextA = a.nextOccurrence(now);
              final nextB = b.nextOccurrence(now);
              if (nextA == null && nextB == null) {
                return a.createdAt.compareTo(b.createdAt);
              }
              if (nextA == null) return 1;
              if (nextB == null) return -1;
              return nextA.compareTo(nextB);
            });

          CareReminder? next;
          DateTime? nextAt;
          for (final reminder in active) {
            final occurrence = reminder.nextOccurrence(now);
            if (occurrence == null) continue;
            if (nextAt == null || occurrence.isBefore(nextAt)) {
              next = reminder;
              nextAt = occurrence;
            }
          }

          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
            children: [
              _ReminderHero(
                reminder: next,
                occursAt: nextAt,
                todayCount: active.where((item) => item.occursOn(now)).length,
                activeCount: active.length,
              ),
              const SizedBox(height: 18),
              _CalendarCard(
                month: _visibleMonth,
                selectedDay: _selectedDay,
                reminders: all,
                onPrevious: () => _shiftMonth(-1),
                onNext: () => _shiftMonth(1),
                onSelectDay: _selectDay,
              ),
              if (all.isEmpty) ...[
                const SizedBox(height: 18),
                EmptyState(
                  icon: Icons.notifications_none_rounded,
                  title: 'No care reminders yet',
                  message:
                      'Pick a date and tap + to add medication, device check-ins or appointments.',
                  action: FilledButton.icon(
                    onPressed: () => _openForm(),
                    icon: const Icon(Icons.add_alarm_rounded),
                    label: const Text('Create reminder'),
                  ),
                ),
              ] else ...[
                const SizedBox(height: 26),
                SectionHeader(
                  title: formatCalendarDay(_selectedDay),
                  subtitle: selected.isEmpty
                      ? 'No reminders scheduled'
                      : '${selected.length} reminder${selected.length == 1 ? '' : 's'}',
                  trailing: TextButton.icon(
                    onPressed: () => _openForm(),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: const Text('Add'),
                  ),
                ),
                const SizedBox(height: 12),
                if (selected.isEmpty)
                  Card(
                    child: EmptyState(
                      icon: Icons.event_available_outlined,
                      title: 'Nothing scheduled',
                      message:
                          'Add a reminder for this day, or choose another date on the calendar.',
                      compact: true,
                    ),
                  )
                else
                  for (final reminder in selected)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _ReminderCard(
                        reminder: reminder,
                        onTap: () => _openForm(reminder: reminder),
                        onToggle: (value) => _toggle(reminder, value),
                      ),
                    ),
                const SizedBox(height: 26),
                SectionHeader(
                  title: 'All reminders',
                  subtitle: '${all.length} saved · ${active.length} active',
                ),
                const SizedBox(height: 12),
                for (final reminder in sorted)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _ReminderCard(
                      reminder: reminder,
                      onTap: () => _openForm(reminder: reminder),
                      onToggle: (value) => _toggle(reminder, value),
                    ),
                  ),
              ],
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add_alarm_rounded),
        label: const Text('New reminder'),
      ),
    );
  }
}

class _CalendarCard extends StatelessWidget {
  const _CalendarCard({
    required this.month,
    required this.selectedDay,
    required this.reminders,
    required this.onPrevious,
    required this.onNext,
    required this.onSelectDay,
  });

  final DateTime month;
  final DateTime selectedDay;
  final List<CareReminder> reminders;
  final VoidCallback onPrevious;
  final VoidCallback onNext;
  final ValueChanged<DateTime> onSelectDay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
        child: Column(
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'SCHEDULE',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        formatMonthYear(month),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  onPressed: onPrevious,
                  tooltip: 'Previous month',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.chevron_left_rounded),
                ),
                const SizedBox(width: 6),
                IconButton.filledTonal(
                  onPressed: onNext,
                  tooltip: 'Next month',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.chevron_right_rounded),
                ),
              ],
            ),
            const SizedBox(height: 12),
            MonthCalendar(
              month: month,
              selectedDay: selectedDay,
              reminders: reminders,
              onSelectDay: onSelectDay,
            ),
          ],
        ),
      ),
    );
  }
}

class _ReminderHero extends StatelessWidget {
  const _ReminderHero({
    required this.reminder,
    required this.occursAt,
    required this.todayCount,
    required this.activeCount,
  });

  final CareReminder? reminder;
  final DateTime? occursAt;
  final int todayCount;
  final int activeCount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final next = reminder;
    final time = occursAt;

    return GradientPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.calendar_month_rounded,
                  color: Colors.white,
                  size: 21,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'NEXT REMINDER',
                style: theme.textTheme.labelSmall?.copyWith(
                  color: Colors.white.withValues(alpha: 0.74),
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.1,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  '$activeCount active',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          if (next != null && time != null) ...[
            Text(
              formatReminderTimeValue(next.hour, next.minute),
              style: theme.textTheme.headlineMedium?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                letterSpacing: -1,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              next.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.titleMedium?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              '${formatReminderDay(time)} · ${next.category.label}',
              style: theme.textTheme.bodySmall?.copyWith(
                color: Colors.white.withValues(alpha: 0.72),
              ),
            ),
          ] else ...[
            Text(
              'No upcoming alerts',
              style: theme.textTheme.titleLarge?.copyWith(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.5,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Create a reminder to build a care routine.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: Colors.white.withValues(alpha: 0.72),
              ),
            ),
          ],
          const SizedBox(height: 18),
          Row(
            children: [
              _HeroStat(value: '$todayCount', label: 'today'),
              Container(
                width: 1,
                height: 28,
                margin: const EdgeInsets.symmetric(horizontal: 18),
                color: Colors.white.withValues(alpha: 0.2),
              ),
              _HeroStat(value: '$activeCount', label: 'active'),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          value,
          style: theme.textTheme.titleLarge?.copyWith(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.5,
          ),
        ),
        Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(
            color: Colors.white.withValues(alpha: 0.7),
          ),
        ),
      ],
    );
  }
}

class _ReminderCard extends StatelessWidget {
  const _ReminderCard({
    required this.reminder,
    required this.onTap,
    required this.onToggle,
  });

  final CareReminder reminder;
  final VoidCallback onTap;
  final ValueChanged<bool> onToggle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = reminderCategoryColor(reminder.category);
    final outline = theme.dividerTheme.color ?? theme.colorScheme.outlineVariant;
    final notes = reminder.notes.trim();

    return Opacity(
      opacity: reminder.enabled ? 1 : 0.62,
      child: Material(
        color: theme.cardTheme.color,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: outline),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(20),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 6, 12),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    reminderCategoryIcon(reminder.category),
                    size: 20,
                    color: color,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              reminder.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          if (!reminder.enabled) ...[
                            const SizedBox(width: 6),
                            const StatusPill(
                              label: 'PAUSED',
                              compact: true,
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Icon(
                            Icons.schedule_rounded,
                            size: 13,
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              _scheduleLabel(reminder),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (notes.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          notes,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                      const SizedBox(height: 6),
                      _CategoryPill(
                        label: reminder.category.label,
                        color: color,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 2),
                Switch.adaptive(
                  value: reminder.enabled,
                  onChanged: onToggle,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _CategoryPill extends StatelessWidget {
  const _CategoryPill({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

String _scheduleLabel(CareReminder reminder) {
  final time = formatReminderTimeValue(reminder.hour, reminder.minute);
  return switch (reminder.repeat) {
    ReminderRepeat.once => reminder.date == null
        ? 'One time · $time'
        : '${formatReminderDateValue(reminder.date!)} · $time',
    ReminderRepeat.daily => 'Every day · $time',
    ReminderRepeat.weekly =>
      '${formatReminderWeekdays(reminder.weekdays)} · $time',
  };
}
