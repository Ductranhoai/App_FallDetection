import 'package:flutter/material.dart';

import '../models/care_reminder.dart';
import '../services/reminder_service.dart';
import '../utils/formatters.dart';
import '../widgets/reminder_kit.dart';

enum ReminderFormResult { saved, savedWithoutNotifications, deleted }

class ReminderFormPage extends StatefulWidget {
  const ReminderFormPage({
    super.key,
    required this.service,
    this.reminder,
    this.initialDate,
  });

  final ReminderService service;
  final CareReminder? reminder;
  final DateTime? initialDate;

  @override
  State<ReminderFormPage> createState() => _ReminderFormPageState();
}

class _ReminderFormPageState extends State<ReminderFormPage> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _notesController;

  late ReminderCategory _category;
  late ReminderRepeat _repeat;
  late TimeOfDay _time;
  late Set<int> _weekdays;
  late bool _enabled;
  DateTime? _date;
  bool _saving = false;

  bool get _isEditing => widget.reminder != null;

  @override
  void initState() {
    super.initState();
    final reminder = widget.reminder;
    _titleController = TextEditingController(text: reminder?.title ?? '');
    _notesController = TextEditingController(text: reminder?.notes ?? '');
    _category = reminder?.category ?? ReminderCategory.medication;
    _repeat = reminder?.repeat ??
        (widget.initialDate == null
            ? ReminderRepeat.daily
            : ReminderRepeat.once);
    _time = TimeOfDay(
      hour: reminder?.hour ?? 8,
      minute: reminder?.minute ?? 0,
    );
    _weekdays = {
      ...(reminder?.weekdays ??
          {DateTime.monday, DateTime.wednesday, DateTime.friday}),
    };
    _date = reminder?.date ?? widget.initialDate;
    _enabled = reminder?.enabled ?? true;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _time,
      helpText: 'Reminder time (24-hour)',
      builder: (context, child) {
        return MediaQuery(
          data: MediaQuery.of(context).copyWith(
            alwaysUse24HourFormat: true,
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() => _time = picked);
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final initial = _date != null && _date!.isAfter(now) ? _date! : today;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: today,
      lastDate: DateTime(now.year + 5, now.month, now.day),
      helpText: 'Reminder date',
    );
    if (picked != null) {
      setState(() => _date = picked);
    }
  }

  void _selectRepeat(ReminderRepeat repeat) {
    setState(() {
      _repeat = repeat;
      if (repeat == ReminderRepeat.once && _date == null) {
        final now = DateTime.now();
        _date = DateTime(now.year, now.month, now.day);
      }
    });
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!_formKey.currentState!.validate()) return;

    if (_repeat == ReminderRepeat.once) {
      if (_date == null) {
        _showMessage('Choose a date for this reminder.');
        return;
      }
      final occurrence = DateTime(
        _date!.year,
        _date!.month,
        _date!.day,
        _time.hour,
        _time.minute,
      );
      if (!occurrence.isAfter(DateTime.now())) {
        _showMessage('Choose a future date and time.');
        return;
      }
    }

    if (_repeat == ReminderRepeat.weekly && _weekdays.isEmpty) {
      _showMessage('Choose at least one day of the week.');
      return;
    }

    setState(() => _saving = true);
    final granted = _enabled
        ? await widget.service.requestNotificationPermission()
        : true;
    final reminder = CareReminder(
      id: widget.reminder?.id ?? 0,
      title: _titleController.text.trim(),
      notes: _notesController.text.trim(),
      category: _category,
      hour: _time.hour,
      minute: _time.minute,
      repeat: _repeat,
      weekdays: _repeat == ReminderRepeat.weekly ? _weekdays : const {},
      date: _repeat == ReminderRepeat.once ? _date : null,
      enabled: _enabled,
      createdAt: widget.reminder?.createdAt ?? DateTime.now(),
    );
    await widget.service.save(reminder);
    if (!mounted) return;

    Navigator.pop(
      context,
      _enabled && !granted
          ? ReminderFormResult.savedWithoutNotifications
          : ReminderFormResult.saved,
    );
  }

  Future<void> _delete() async {
    if (_saving) return;
    final reminder = widget.reminder;
    if (reminder == null) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete reminder?'),
        content: const Text(
          'This reminder and its scheduled notifications will be removed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _saving = true);
    await widget.service.delete(reminder);
    if (!mounted) return;
    Navigator.pop(context, ReminderFormResult.deleted);
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final outline = theme.dividerTheme.color ?? theme.colorScheme.outlineVariant;

    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Edit reminder' : 'New reminder'),
        actions: [
          if (_isEditing)
            IconButton(
              onPressed: _saving ? null : _delete,
              tooltip: 'Delete reminder',
              icon: const Icon(Icons.delete_outline_rounded),
            ),
          const SizedBox(width: 6),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            _SectionLabel('Reminder details'),
            const SizedBox(height: 8),
            TextFormField(
              controller: _titleController,
              textInputAction: TextInputAction.next,
              textCapitalization: TextCapitalization.sentences,
              maxLength: 60,
              decoration: const InputDecoration(
                labelText: 'Title',
                hintText: 'Take medication, check sensor, doctor visit...',
                counterText: '',
                prefixIcon: Icon(Icons.edit_note_rounded),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Enter a reminder title';
                }
                return null;
              },
            ),
            const SizedBox(height: 14),
            Text(
              'Type',
              style: theme.textTheme.labelMedium?.copyWith(
                fontWeight: FontWeight.w700,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final category in ReminderCategory.values)
                  ChoiceChip(
                    selected: _category == category,
                    showCheckmark: false,
                    avatar: Icon(
                      reminderCategoryIcon(category),
                      size: 17,
                      color: _category == category
                          ? reminderCategoryColor(category)
                          : theme.colorScheme.onSurfaceVariant,
                    ),
                    label: Text(category.label),
                    onSelected: (_) => setState(() => _category = category),
                  ),
              ],
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _notesController,
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Notes (optional)',
                hintText: 'Dose, room, appointment details...',
                alignLabelWithHint: true,
              ),
            ),
            const SizedBox(height: 24),
            _SectionLabel('Schedule'),
            const SizedBox(height: 10),
            _PickerTile(
              icon: Icons.schedule_rounded,
              title: 'Time',
              value: formatReminderTimeValue(_time.hour, _time.minute),
              onTap: _pickTime,
              outline: outline,
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: SegmentedButton<ReminderRepeat>(
                segments: const [
                  ButtonSegment(
                    value: ReminderRepeat.once,
                    label: Text('Once'),
                  ),
                  ButtonSegment(
                    value: ReminderRepeat.daily,
                    label: Text('Daily'),
                  ),
                  ButtonSegment(
                    value: ReminderRepeat.weekly,
                    label: Text('Weekly'),
                  ),
                ],
                selected: {_repeat},
                showSelectedIcon: false,
                style: const ButtonStyle(
                  visualDensity: VisualDensity.compact,
                ),
                onSelectionChanged: (selection) {
                  _selectRepeat(selection.first);
                },
              ),
            ),
            if (_repeat == ReminderRepeat.once) ...[
              const SizedBox(height: 12),
              _PickerTile(
                icon: Icons.calendar_month_rounded,
                title: 'Date',
                value: _date == null
                    ? 'Choose a date'
                    : formatReminderDateValue(_date!),
                onTap: _pickDate,
                outline: outline,
              ),
            ],
            if (_repeat == ReminderRepeat.weekly) ...[
              const SizedBox(height: 14),
              Text(
                'Repeat on',
                style: theme.textTheme.labelMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var day = DateTime.monday;
                      day <= DateTime.sunday;
                      day++)
                    FilterChip(
                      selected: _weekdays.contains(day),
                      showCheckmark: false,
                      label: Text(
                        const [
                          'Mon',
                          'Tue',
                          'Wed',
                          'Thu',
                          'Fri',
                          'Sat',
                          'Sun',
                        ][day - 1],
                      ),
                      onSelected: (selected) {
                        setState(() {
                          if (selected) {
                            _weekdays.add(day);
                          } else {
                            _weekdays.remove(day);
                          }
                        });
                      },
                    ),
                ],
              ),
            ],
            const SizedBox(height: 24),
            _SectionLabel('Notifications'),
            const SizedBox(height: 8),
            Material(
              color: theme.cardTheme.color,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
                side: BorderSide(color: outline),
              ),
              child: SwitchListTile.adaptive(
                value: _enabled,
                onChanged: (value) => setState(() => _enabled = value),
                title: const Text('Reminder active'),
                subtitle: const Text(
                  'Alerts are scheduled on this phone, even when FallCare is closed.',
                ),
                secondary: Icon(
                  _enabled
                      ? Icons.notifications_active_rounded
                      : Icons.notifications_off_outlined,
                  color: _enabled
                      ? theme.colorScheme.primary
                      : theme.colorScheme.onSurfaceVariant,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(18),
                ),
              ),
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: theme.colorScheme.onPrimary,
                      ),
                    )
                  : const Icon(Icons.check_rounded),
              label: Text(_saving ? 'Saving...' : 'Save reminder'),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.lock_outline_rounded,
                  size: 14,
                  color: theme.colorScheme.onSurfaceVariant,
                ),
                const SizedBox(width: 5),
                Text(
                  'Reminders stay on this device.',
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      label,
      style: theme.textTheme.titleSmall?.copyWith(
        fontWeight: FontWeight.w800,
        letterSpacing: -0.2,
      ),
    );
  }
}

class _PickerTile extends StatelessWidget {
  const _PickerTile({
    required this.icon,
    required this.title,
    required this.value,
    required this.onTap,
    required this.outline,
  });

  final IconData icon;
  final String title;
  final String value;
  final VoidCallback onTap;
  final Color outline;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      color: theme.cardTheme.color,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: outline),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  icon,
                  size: 19,
                  color: theme.colorScheme.primary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      value,
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                Icons.chevron_right_rounded,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
