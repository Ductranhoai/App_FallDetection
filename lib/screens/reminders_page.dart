import 'package:flutter/material.dart';

import '../models/care_reminder.dart';
import '../services/reminder_service.dart';
import '../utils/formatters.dart';
import '../widgets/reminder_kit.dart';
import '../widgets/ui_kit.dart';
import 'reminder_form_page.dart';

class RemindersPage extends StatelessWidget {
  const RemindersPage({super.key, required this.service});

  final ReminderService service;

  Future<void> _openForm(
    BuildContext context, {
    CareReminder? reminder,
  }) async {
    final result = await Navigator.of(context).push<ReminderFormResult>(
      MaterialPageRoute(
        builder: (_) => ReminderFormPage(
          service: service,
          reminder: reminder,
        ),
      ),
    );
    if (!context.mounted || result == null) return;

    final message = switch (result) {
      ReminderFormResult.saved => 'Reminder saved',
      ReminderFormResult.savedWithoutNotifications =>
        'Reminder saved. Enable notifications in Android settings to receive alerts.',
      ReminderFormResult.deleted => 'Reminder deleted',
    };
    _showMessage(context, message);
  }

  Future<void> _toggle(
    BuildContext context,
    CareReminder reminder,
    bool enabled,
  ) async {
    final granted = enabled
        ? await service.requestNotificationPermission()
        : true;
    await service.setEnabled(reminder, enabled);
    if (!context.mounted) return;

    if (enabled && !granted) {
      _showMessage(
        context,
        'Notifications are disabled. Enable them in Android settings to receive alerts.',
      );
    }
  }

  void _showMessage(BuildContext context, String message) {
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
            const Text('Care reminders'),
            Text(
              'Medication, device checks & appointments',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
      body: ListenableBuilder(
        listenable: service,
        builder: (context, _) {
          final now = DateTime.now();
          final all = service.reminders;
          final active = all.where((item) => item.enabled).toList();
          final today = active
              .where((item) => item.occursOn(now))
              .toList()
            ..sort((a, b) => a.timeOn(now).compareTo(b.timeOn(now)));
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
                todayCount: today.length,
                activeCount: active.length,
              ),
              if (all.isEmpty) ...[
                const SizedBox(height: 18),
                EmptyState(
                  icon: Icons.notifications_none_rounded,
                  title: 'No care reminders yet',
                  message:
                      'Add medication, device check-ins or appointment reminders. FallCare will alert you on time.',
                  action: FilledButton.icon(
                    onPressed: () => _openForm(context),
                    icon: const Icon(Icons.add_alarm_rounded),
                    label: const Text('Create reminder'),
                  ),
                ),
              ] else ...[
                if (today.isNotEmpty) ...[
                  const SizedBox(height: 26),
                  SectionHeader(
                    title: "Today's schedule",
                    subtitle: formatReminderDateValue(now),
                    trailing: StatusPill(
                      label: '${today.length} TODAY',
                      tone: PillTone.info,
                      compact: true,
                    ),
                  ),
                  const SizedBox(height: 12),
                  for (final reminder in today)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: _ReminderCard(
                        reminder: reminder,
                        onTap: () => _openForm(
                          context,
                          reminder: reminder,
                        ),
                        onToggle: (value) => _toggle(
                          context,
                          reminder,
                          value,
                        ),
                      ),
                    ),
                ],
                const SizedBox(height: 26),
                SectionHeader(
                  title: 'All reminders',
                  subtitle:
                      '${all.length} saved · ${active.length} active',
                ),
                const SizedBox(height: 12),
                for (final reminder in sorted)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: _ReminderCard(
                      reminder: reminder,
                      onTap: () => _openForm(context, reminder: reminder),
                      onToggle: (value) => _toggle(
                        context,
                        reminder,
                        value,
                      ),
                    ),
                  ),
              ],
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(context),
        icon: const Icon(Icons.add_alarm_rounded),
        label: const Text('New reminder'),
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
                  Icons.alarm_rounded,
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
