import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../models/fall_event.dart';
import '../services/ble_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/ui_kit.dart';

class HistoryTab extends StatelessWidget {
  const HistoryTab({super.key, required this.ble});

  final BleService ble;

  Future<void> _clearHistory(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear history?'),
        content: const Text(
          'All fall events stored on this phone will be deleted. Data on the device is not affected.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    await ble.clearHistory();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ble,
      builder: (context, _) {
        final events = ble.events;
        final now = DateTime.now();
        final weekAgo = now.subtract(const Duration(days: 7));
        final weeklyEvents =
            events.where((event) => event.time.isAfter(weekAgo)).toList();
        final impacts = events
            .map((event) => event.impactG)
            .whereType<double>()
            .toList();
        final highestImpact =
            impacts.isEmpty ? null : impacts.reduce(math.max);
        final groups = <DateTime, List<FallEvent>>{};
        for (final event in events) {
          final day = DateTime(
            event.time.year,
            event.time.month,
            event.time.day,
          );
          groups.putIfAbsent(day, () => []).add(event);
        }

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            _HistorySummary(
              total: events.length,
              weekly: weeklyEvents.length,
              highestImpact: highestImpact,
            ),
            const SizedBox(height: 22),
            SectionHeader(
              title: 'Fall history',
              subtitle: events.isEmpty
                  ? 'No events saved'
                  : '${events.length} events across ${groups.length} days',
              trailing: TextButton.icon(
                onPressed:
                    events.isEmpty ? null : () => _clearHistory(context),
                icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                label: const Text('Clear'),
              ),
            ),
            const SizedBox(height: 10),
            if (events.isEmpty)
              const Card(
                child: EmptyState(
                  icon: Icons.event_note_outlined,
                  title: 'No fall history yet',
                  message:
                      'When the device detects a fall, the event is stored here with its impact and tilt values.',
                ),
              )
            else
              for (final entry in groups.entries) ...[
                _DateHeader(day: entry.key, count: entry.value.length),
                const SizedBox(height: 8),
                for (final event in entry.value) ...[
                  _EventCard(event: event),
                  const SizedBox(height: 8),
                ],
                const SizedBox(height: 10),
              ],
          ],
        );
      },
    );
  }
}

class _HistorySummary extends StatelessWidget {
  const _HistorySummary({
    required this.total,
    required this.weekly,
    required this.highestImpact,
  });

  final int total;
  final int weekly;
  final double? highestImpact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GradientPanel(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.assessment_outlined,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 10),
              Text(
                'Fall activity',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              StatusPill(
                label: total == 0 ? 'ALL CLEAR' : 'SAVED',
                tone: total == 0 ? PillTone.success : PillTone.warning,
                compact: true,
              ),
            ],
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              _SummaryStat(label: 'Total events', value: '$total'),
              _SummaryStat(label: 'Last 7 days', value: '$weekly'),
              _SummaryStat(
                label: 'Highest impact',
                value: highestImpact == null
                    ? '--'
                    : '${highestImpact!.toStringAsFixed(2)} g',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SummaryStat extends StatelessWidget {
  const _SummaryStat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.titleLarge?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              letterSpacing: -0.4,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: Colors.white.withValues(alpha: 0.68),
            ),
          ),
        ],
      ),
    );
  }
}

class _DateHeader extends StatelessWidget {
  const _DateHeader({required this.day, required this.count});

  final DateTime day;
  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 8, left: 2),
      child: Row(
        children: [
          Text(
            formatDateHeader(day),
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: theme.colorScheme.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(99),
            ),
            child: Text(
              '$count',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EventCard extends StatelessWidget {
  const _EventCard({required this.event});

  final FallEvent event;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final impact = event.impactG;
    final severity = _severity(impact);
    final color = severity.color(theme);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Column(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.11),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(
                    Icons.warning_amber_rounded,
                    color: color,
                    size: 21,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  formatClock(event.time),
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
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
                          'Fall detected',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      StatusPill(
                        label: severity.label,
                        tone: severity.tone,
                        compact: true,
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Text(
                    formatShortDateTime(event.time),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      _ValueChip(
                        icon: Icons.speed_rounded,
                        label: 'Impact ${formatImpact(impact)}',
                      ),
                      _ValueChip(
                        icon: Icons.screen_rotation_rounded,
                        label: 'Tilt ${formatTilt(event.tiltDeg)}',
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  _Severity _severity(double? impact) {
    if (impact == null) return _Severity.detected;
    if (impact >= 3) return _Severity.high;
    if (impact >= 2.5) return _Severity.moderate;
    return _Severity.detected;
  }
}

enum _Severity {
  detected,
  moderate,
  high;

  String get label {
    return switch (this) {
      _Severity.detected => 'DETECTED',
      _Severity.moderate => 'MODERATE',
      _Severity.high => 'HIGH',
    };
  }

  PillTone get tone {
    return switch (this) {
      _Severity.detected => PillTone.info,
      _Severity.moderate => PillTone.warning,
      _Severity.high => PillTone.danger,
    };
  }

  Color color(ThemeData theme) {
    return switch (this) {
      _Severity.detected => theme.colorScheme.primary,
      _Severity.moderate => AppColors.warning,
      _Severity.high => theme.colorScheme.error,
    };
  }
}

class _ValueChip extends StatelessWidget {
  const _ValueChip({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(9),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: theme.colorScheme.onSurfaceVariant),
          const SizedBox(width: 5),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
