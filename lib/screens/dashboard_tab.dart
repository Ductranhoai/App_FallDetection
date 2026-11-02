import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../models/care_reminder.dart';
import '../models/fall_event.dart';
import '../models/sensor_sample.dart';
import '../services/ble_service.dart';
import '../services/reminder_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/month_calendar.dart';
import '../widgets/reminder_kit.dart';
import '../widgets/ui_kit.dart';

class DashboardTab extends StatelessWidget {
  const DashboardTab({
    super.key,
    required this.ble,
    required this.reminderService,
    required this.onOpenCalendar,
    required this.onOpenCharts,
    required this.onOpenHistory,
    required this.onOpenConnect,
  });

  final BleService ble;
  final ReminderService reminderService;
  final VoidCallback onOpenCalendar;
  final VoidCallback onOpenCharts;
  final VoidCallback onOpenHistory;
  final VoidCallback onOpenConnect;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([ble, reminderService]),
      builder: (context, _) {
        final sample = ble.latestSample;
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            if (ble.fallActive) ...[
              _FallAlert(
                onClear: ble.isReady
                    ? () async {
                        final error = await ble.clearDeviceFall();
                        if (!context.mounted || error == null) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(content: Text(error)),
                        );
                      }
                    : null,
              ),
              const SizedBox(height: 12),
            ],
            _HeroCard(
              ble: ble,
              onPrimaryAction: ble.isReady ? onOpenCharts : onOpenConnect,
            ),
            const SizedBox(height: 24),
            SectionHeader(
              title: 'Care calendar',
              subtitle: 'Reminders and daily schedule',
              trailing: TextButton(
                onPressed: onOpenCalendar,
                child: const Text('Open'),
              ),
            ),
            const SizedBox(height: 8),
            _CalendarPreviewCard(
              service: reminderService,
              onOpen: onOpenCalendar,
            ),
            const SizedBox(height: 24),
            SectionHeader(
              title: 'Device orientation',
              subtitle: 'Live 3D tilt from the sensor',
              trailing: StatusPill(
                label: ble.isTelemetryLive ? 'LIVE' : 'WAITING',
                tone: ble.isTelemetryLive
                    ? PillTone.success
                    : PillTone.neutral,
                compact: true,
              ),
            ),
            const SizedBox(height: 8),
            _OrientationCard(sample: sample),
            const SizedBox(height: 24),
            SectionHeader(
              title: 'Safety status',
              subtitle: 'Rule-based fall detection',
              trailing: TextButton(
                onPressed: onOpenCharts,
                child: const Text('Charts'),
              ),
            ),
            const SizedBox(height: 8),
            _SafetyCard(
              ble: ble,
              sample: sample,
              onOpenHistory: onOpenHistory,
            ),
            const SizedBox(height: 24),
            SectionHeader(
              title: 'Recent events',
              subtitle: '${ble.events.length} saved on this phone',
              trailing: TextButton(
                onPressed: onOpenHistory,
                child: const Text('View all'),
              ),
            ),
            const SizedBox(height: 8),
            if (ble.events.isEmpty)
              Card(
                child: EmptyState(
                  icon: Icons.event_available_outlined,
                  title: 'No fall events yet',
                  message:
                      'Events will appear here automatically when the device detects a fall.',
                  compact: true,
                ),
              )
            else
              ...ble.events
                  .take(3)
                  .map((event) => _RecentEvent(event: event)),
            const SizedBox(height: 24),
            SectionHeader(
              title: 'Device & network',
              trailing: TextButton(
                onPressed: onOpenConnect,
                child: const Text('Manage'),
              ),
            ),
            const SizedBox(height: 8),
            _NetworkCard(ble: ble, onManage: onOpenConnect),
          ],
        );
      },
    );
  }
}

class _HeroCard extends StatelessWidget {
  const _HeroCard({required this.ble, required this.onPrimaryAction});

  final BleService ble;
  final VoidCallback onPrimaryAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final statusLabel = ble.isReady
        ? 'LIVE MONITORING'
        : ble.isConnecting
            ? 'CONNECTING'
            : 'DEVICE OFFLINE';
    final statusTone = ble.isReady
        ? PillTone.success
        : ble.isConnecting
            ? PillTone.warning
            : PillTone.danger;
    final headline = ble.isReady
        ? 'Monitoring is active'
        : ble.isConnecting
            ? 'Connecting to device'
            : 'Connect to start monitoring';

    final lastEvent = ble.lastEvent;
    final today = DateTime.now();
    final todayEvents = ble.events
        .where((event) =>
            event.time.year == today.year &&
            event.time.month == today.month &&
            event.time.day == today.day)
        .length;

    return GradientPanel(
      child: Stack(
        children: [
          Positioned(
            right: -36,
            top: -42,
            child: Container(
              width: 150,
              height: 150,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.07),
              ),
            ),
          ),
          Positioned(
            right: 26,
            bottom: -54,
            child: Container(
              width: 110,
              height: 110,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.05),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  StatusPill(
                    label: statusLabel,
                    tone: statusTone,
                    icon: ble.isReady
                        ? Icons.sensors
                        : ble.isConnecting
                            ? Icons.sync
                            : Icons.bluetooth_disabled,
                    compact: true,
                  ),
                  const Spacer(),
                  const Icon(
                    Icons.health_and_safety_rounded,
                    color: Colors.white70,
                    size: 28,
                  ),
                ],
              ),
              const SizedBox(height: 22),
              Text(
                headline,
                style: theme.textTheme.headlineSmall?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.8,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                ble.isReady
                    ? '${ble.deviceLabel} · ${ble.sampleCount} samples this session'
                    : 'Turn on the device and connect over Bluetooth Low Energy.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: Colors.white.withValues(alpha: 0.78),
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  _HeroStat(
                    label: 'Falls today',
                    value: '$todayEvents',
                  ),
                  _HeroStat(
                    label: 'WiFi',
                    value: ble.wifiState == 'connected' ? 'Online' : 'Offline',
                  ),
                  _HeroStat(
                    label: 'Last alert',
                    value: lastEvent == null
                        ? 'None'
                        : formatClock(lastEvent.time),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: onPrimaryAction,
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppColors.deepTeal,
                  ),
                  icon: Icon(
                    ble.isReady
                        ? Icons.show_chart_rounded
                        : Icons.bluetooth_searching_rounded,
                    size: 20,
                  ),
                  label: Text(
                    ble.isReady ? 'Open live charts' : 'Connect device',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _HeroStat extends StatelessWidget {
  const _HeroStat({required this.label, required this.value});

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
            style: theme.textTheme.titleMedium?.copyWith(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: Colors.white.withValues(alpha: 0.65),
            ),
          ),
        ],
      ),
    );
  }
}

class _CalendarPreviewCard extends StatelessWidget {
  const _CalendarPreviewCard({
    required this.service,
    required this.onOpen,
  });

  final ReminderService service;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final now = DateTime.now();
    final active = service.reminders.where((item) => item.enabled).toList();
    final today = active.where((item) => item.occursOn(now)).toList()
      ..sort((a, b) => a.timeOn(now).compareTo(b.timeOn(now)));
    final primary = theme.colorScheme.primary;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: primary.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.calendar_month_rounded,
                      size: 20,
                      color: primary,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          formatMonthYear(now),
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          active.length == 1
                              ? '1 active reminder'
                              : '${active.length} active reminders',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
              const SizedBox(height: 10),
              MonthCalendar(
                month: now,
                selectedDay: now,
                reminders: active,
                compact: true,
              ),
              const SizedBox(height: 10),
              Divider(
                height: 1,
                color: theme.dividerTheme.color ??
                    theme.colorScheme.outlineVariant,
              ),
              if (today.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Row(
                    children: [
                      Icon(
                        Icons.event_available_outlined,
                        size: 16,
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 7),
                      Expanded(
                        child: Text(
                          'No reminders today. Tap to open the calendar and add one.',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              else ...[
                for (final reminder in today.take(2))
                  _PreviewReminderRow(reminder: reminder),
                if (today.length > 2)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        '+${today.length - 2} more today',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _PreviewReminderRow extends StatelessWidget {
  const _PreviewReminderRow({required this.reminder});

  final CareReminder reminder;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = reminderCategoryColor(reminder.category);

    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        children: [
          Text(
            formatReminderTimeValue(reminder.hour, reminder.minute),
            style: theme.textTheme.labelMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: theme.colorScheme.primary,
            ),
          ),
          const SizedBox(width: 10),
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              reminder.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(
            reminder.category.label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

class _FallAlert extends StatelessWidget {
  const _FallAlert({this.onClear});

  final Future<void> Function()? onClear;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFDC2626), Color(0xFF991B1B)],
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: AppColors.danger.withValues(alpha: 0.25),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.16),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(
              Icons.warning_amber_rounded,
              color: Colors.white,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Fall detected',
                  style: theme.textTheme.titleSmall?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  'Check the user and clear the alert when safe.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: Colors.white.withValues(alpha: 0.8),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          FilledButton(
            onPressed: onClear,
            style: FilledButton.styleFrom(
              backgroundColor: Colors.white,
              foregroundColor: AppColors.danger,
              minimumSize: const Size(0, 38),
              padding: const EdgeInsets.symmetric(horizontal: 14),
            ),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
  }
}

class _OrientationCard extends StatefulWidget {
  const _OrientationCard({required this.sample});

  final SensorSample? sample;

  @override
  State<_OrientationCard> createState() => _OrientationCardState();
}

class _OrientationCardState extends State<_OrientationCard>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  double _pitch = 0;
  double _roll = 0;

  double get _targetPitch => widget.sample?.pitch ?? 0;
  double get _targetRoll => widget.sample?.roll ?? 0;

  @override
  void initState() {
    super.initState();
    _pitch = _targetPitch;
    _roll = _targetRoll;
    _ticker = createTicker(_onTick);
  }

  @override
  void didUpdateWidget(covariant _OrientationCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((_targetPitch - _pitch).abs() > 0.1 ||
        (_targetRoll - _roll).abs() > 0.1) {
      if (!_ticker.isActive) _ticker.start();
    }
  }

  void _onTick(Duration elapsed) {
    final pitch = _approachAngle(_pitch, _targetPitch);
    final roll = _approachAngle(_roll, _targetRoll);
    final settled = (pitch - _targetPitch).abs() < 0.2 &&
        (roll - _targetRoll).abs() < 0.2;
    setState(() {
      _pitch = settled ? _targetPitch : pitch;
      _roll = settled ? _targetRoll : roll;
    });
    if (settled) _ticker.stop();
  }

  double _approachAngle(double current, double target) {
    var delta = (target - current) % 360;
    if (delta > 180) delta -= 360;
    if (delta < -180) delta += 360;
    return current + delta * 0.6;
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sample = widget.sample;
    final tilt = sample?.maxTilt ?? 0;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        child: Column(
          children: [
            SizedBox(
              height: 230,
              width: double.infinity,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: RepaintBoundary(
                      child: CustomPaint(
                        painter: _OrientationPainter(
                          pitchDeg: _pitch,
                          rollDeg: _roll,
                          hasData: sample != null,
                        ),
                      ),
                    ),
                  ),
                  if (sample == null)
                    Center(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: theme.colorScheme.surface
                              .withValues(alpha: 0.88),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          'Waiting for telemetry',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                _OrientationValue(
                  label: 'Pitch',
                  value: _pitch,
                  color: AppColors.cyan,
                ),
                _OrientationValue(
                  label: 'Roll',
                  value: _roll,
                  color: AppColors.violet,
                ),
                _OrientationValue(
                  label: 'Tilt',
                  value: tilt,
                  color: tilt > 45 ? AppColors.warning : AppColors.teal,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _OrientationValue extends StatelessWidget {
  const _OrientationValue({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Expanded(
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            '${value.round()}°',
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _OrientationPainter extends CustomPainter {
  _OrientationPainter({
    required this.pitchDeg,
    required this.rollDeg,
    required this.hasData,
  });

  final double pitchDeg;
  final double rollDeg;
  final bool hasData;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final center = Offset(size.width / 2, size.height / 2 + 8);
    final scale = math.min(size.width, size.height) * 0.34;
    final pitch = pitchDeg * math.pi / 180;
    final roll = rollDeg * math.pi / 180;

    _Vec3 orient(_Vec3 point) {
      var result = _rotateX(point, roll);
      result = _rotateY(result, pitch);
      return result;
    }

    _Vec3 toView(_Vec3 point) {
      var result = _rotateX(point, -0.32);
      result = _rotateY(result, 0.55);
      return result;
    }

    Offset project(_Vec3 point) {
      final view = toView(orient(point));
      final perspective = 1 / (1 + view.z * 0.11);
      return Offset(
        center.dx + view.x * scale * perspective,
        center.dy - view.y * scale * perspective,
      );
    }

    final alpha = hasData ? 1.0 : 0.45;
    final origin = project(_Vec3.zero);
    final axes = [
      (end: const _Vec3(1.15, 0, 0), color: AppColors.danger, label: 'X'),
      (end: const _Vec3(0, 1.15, 0), color: AppColors.success, label: 'Y'),
      (end: const _Vec3(0, 0, 1.0), color: AppColors.cyan, label: 'Z'),
    ];
    for (final axis in axes) {
      final end = project(axis.end);
      final color = axis.color.withValues(alpha: alpha);
      canvas.drawLine(
        origin,
        end,
        Paint()
          ..color = color
          ..strokeWidth = 2.2
          ..strokeCap = StrokeCap.round,
      );
      canvas.drawCircle(end, 3.5, Paint()..color = color);
      final label = TextPainter(
        text: TextSpan(
          text: axis.label,
          style: TextStyle(
            color: color,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      label.paint(canvas, end + const Offset(6, -16));
    }
    canvas.drawCircle(
      origin,
      4,
      Paint()..color = const Color(0xFF94A3B8).withValues(alpha: alpha),
    );
  }

  @override
  bool shouldRepaint(covariant _OrientationPainter oldDelegate) {
    return oldDelegate.pitchDeg != pitchDeg ||
        oldDelegate.rollDeg != rollDeg ||
        oldDelegate.hasData != hasData;
  }
}

class _Vec3 {
  const _Vec3(this.x, this.y, this.z);

  static const zero = _Vec3(0, 0, 0);

  final double x;
  final double y;
  final double z;
}

_Vec3 _rotateX(_Vec3 point, double angle) {
  final cosine = math.cos(angle);
  final sine = math.sin(angle);
  return _Vec3(
    point.x,
    point.y * cosine - point.z * sine,
    point.y * sine + point.z * cosine,
  );
}

_Vec3 _rotateY(_Vec3 point, double angle) {
  final cosine = math.cos(angle);
  final sine = math.sin(angle);
  return _Vec3(
    point.x * cosine + point.z * sine,
    point.y,
    -point.x * sine + point.z * cosine,
  );
}

class _LiveChartCard extends StatelessWidget {
  const _LiveChartCard({
    required this.samples,
    required this.isLive,
    required this.onOpenCharts,
    required this.onOpenConnect,
  });

  final List<SensorSample> samples;
  final bool isLive;
  final VoidCallback onOpenCharts;
  final VoidCallback onOpenConnect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final outline = theme.dividerTheme.color ??
        theme.colorScheme.outlineVariant;
    final reference = samples.isEmpty ? null : samples.last.time;
    final windowStart = reference?.subtract(const Duration(seconds: 60));
    final visible = windowStart == null
        ? const <SensorSample>[]
        : samples
            .where((sample) => !sample.time.isBefore(windowStart))
            .toList();
    final spots = <FlSpot>[
      for (final sample in visible)
        FlSpot(
          sample.time.difference(reference!).inMilliseconds / 1000,
          sample.magnitude,
        ),
    ];
    const maxY = 6.0;
    final primary = theme.colorScheme.primary;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: samples.isEmpty ? onOpenConnect : onOpenCharts,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 12, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Acceleration trend',
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Text(
                          isLive
                              ? 'Live · last 60 seconds'
                              : 'Waiting for sensor data',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  StatusPill(
                    label: isLive ? 'LIVE' : 'PAUSED',
                    tone: isLive ? PillTone.success : PillTone.neutral,
                    compact: true,
                  ),
                  const SizedBox(width: 2),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (spots.isEmpty)
                SizedBox(
                  height: 140,
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.sensors_off_rounded,
                          size: 30,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'No sensor data yet',
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Tap here to connect FallDetector and start streaming telemetry.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                SizedBox(
                  height: 150,
                  child: LineChart(
                    LineChartData(
                      minX: -60,
                      maxX: 0,
                      minY: 0,
                      maxY: maxY,
                      clipData: const FlClipData.all(),
                      gridData: FlGridData(
                        show: true,
                        drawVerticalLine: false,
                        horizontalInterval: maxY / 3,
                        getDrawingHorizontalLine: (value) => FlLine(
                          color: outline,
                          strokeWidth: 1,
                        ),
                      ),
                      borderData: FlBorderData(show: false),
                      titlesData: FlTitlesData(
                        topTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        rightTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        bottomTitles: const AxisTitles(
                          sideTitles: SideTitles(showTitles: false),
                        ),
                        leftTitles: AxisTitles(
                          sideTitles: SideTitles(
                            showTitles: true,
                            reservedSize: 30,
                            interval: maxY / 3,
                            getTitlesWidget: (value, meta) {
                              return SideTitleWidget(
                                meta: meta,
                                space: 4,
                                child: Text(
                                  value.toStringAsFixed(1),
                                  style: theme.textTheme.labelSmall?.copyWith(
                                    color: theme.colorScheme.onSurfaceVariant,
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                      extraLinesData: ExtraLinesData(
                        horizontalLines: [
                          HorizontalLine(
                            y: 2.5,
                            color: theme.colorScheme.error
                                .withValues(alpha: 0.55),
                            strokeWidth: 1.2,
                            dashArray: const [6, 4],
                            label: HorizontalLineLabel(
                              show: true,
                              alignment: Alignment.topRight,
                              padding: const EdgeInsets.only(bottom: 2),
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.error,
                                fontWeight: FontWeight.w600,
                              ),
                              labelResolver: (_) => '2.5 g',
                            ),
                          ),
                        ],
                      ),
                      lineTouchData: const LineTouchData(enabled: false),
                      lineBarsData: [
                        LineChartBarData(
                          spots: spots,
                          color: primary,
                          barWidth: 2.2,
                          isCurved: false,
                          isStrokeCapRound: true,
                          dotData: FlDotData(show: spots.length <= 2),
                          belowBarData: BarAreaData(
                            show: true,
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [
                                primary.withValues(alpha: 0.22),
                                primary.withValues(alpha: 0),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    duration: Duration.zero,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VitalsCard extends StatelessWidget {
  const _VitalsCard({required this.ble});

  final BleService ble;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final live = ble.isVitalsLive;
    final last = ble.lastVitalsAt;
    final detail = !ble.isReady
        ? last == null
            ? 'Connect the device to measure heart rate and blood oxygen.'
            : 'Last sample ${formatRelativeTime(last)}. Connect to measure again.'
        : live
            ? 'Measuring now. Keep your finger still on the sensor.'
            : last == null
                ? 'Place a finger on the MAX30102 sensor to start.'
                : 'Last sample ${formatRelativeTime(last)}.';

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(18, 16, 18, 14),
        child: Column(
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _VitalReading(
                    label: 'Heart rate',
                    value: formatDecimal(ble.heartRate, digits: 0),
                    unit: 'bpm',
                    icon: Icons.favorite_rounded,
                    color: AppColors.danger,
                    history: ble.heartRateHistory,
                    minY: 40,
                    maxY: 180,
                  ),
                ),
                Container(
                  width: 1,
                  height: 96,
                  margin: const EdgeInsets.symmetric(horizontal: 14),
                  color: theme.dividerTheme.color ??
                      theme.colorScheme.outlineVariant,
                ),
                Expanded(
                  child: _VitalReading(
                    label: 'Blood oxygen',
                    value: formatDecimal(ble.spo2, digits: 0),
                    unit: '%',
                    icon: Icons.water_drop_rounded,
                    color: AppColors.cyan,
                    history: ble.spo2History,
                    minY: 70,
                    maxY: 100,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest
                    .withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Icon(
                    live ? Icons.sensors_rounded : Icons.touch_app_rounded,
                    size: 18,
                    color: live
                        ? AppColors.success
                        : theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      detail,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _VitalReading extends StatelessWidget {
  const _VitalReading({
    required this.label,
    required this.value,
    required this.unit,
    required this.icon,
    required this.color,
    required this.history,
    required this.minY,
    required this.maxY,
  });

  final String label;
  final String value;
  final String unit;
  final IconData icon;
  final Color color;
  final List<double> history;
  final double minY;
  final double maxY;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 16, color: color),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Flexible(
              child: Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1,
                ),
              ),
            ),
            const SizedBox(width: 4),
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                unit,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Sparkline(
          values: history,
          color: color,
          minY: minY,
          maxY: maxY,
          height: 30,
        ),
      ],
    );
  }
}

class _SafetyCard extends StatelessWidget {
  const _SafetyCard({
    required this.ble,
    required this.sample,
    required this.onOpenHistory,
  });

  final BleService ble;
  final SensorSample? sample;
  final VoidCallback onOpenHistory;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final state = _SafetyState.from(ble, sample);
    final color = state.color(theme);
    final lastEvent = ble.lastEvent;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(state.icon, color: color, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        state.title,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        state.description,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (lastEvent != null) ...[
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceContainerHighest
                      .withValues(alpha: 0.45),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.history_rounded,
                      size: 18,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Last event ${formatShortDateTime(lastEvent.time)}',
                        style: theme.textTheme.bodySmall,
                      ),
                    ),
                    Text(
                      formatImpact(lastEvent.impactG),
                      style: theme.textTheme.bodySmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.error,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: onOpenHistory,
                    icon: const Icon(Icons.list_alt_rounded, size: 18),
                    label: const Text('Event history'),
                  ),
                ),
                const SizedBox(width: 10),
                IconButton.filledTonal(
                  tooltip: 'Clear alert on device',
                  onPressed: ble.isReady
                      ? () async {
                          final error = await ble.clearDeviceFall();
                          if (!context.mounted || error == null) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(error)),
                          );
                        }
                      : null,
                  icon: const Icon(Icons.notifications_off_outlined),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

enum _SafetyState {
  stable,
  waiting,
  impact,
  tilt,
  fall;

  static _SafetyState from(BleService ble, SensorSample? sample) {
    if (ble.fallActive) return _SafetyState.fall;
    if (sample == null) return _SafetyState.waiting;
    if (sample.magnitude > 2.5) return _SafetyState.impact;
    if (sample.maxTilt > 45) return _SafetyState.tilt;
    return _SafetyState.stable;
  }

  String get title {
    return switch (this) {
      _SafetyState.stable => 'Stable',
      _SafetyState.waiting => 'Waiting for data',
      _SafetyState.impact => 'Impact detected',
      _SafetyState.tilt => 'High tilt',
      _SafetyState.fall => 'Fall alert',
    };
  }

  String get description {
    return switch (this) {
      _SafetyState.stable => 'Movement is within the normal range.',
      _SafetyState.waiting =>
        'Connect the device and keep it powered to see live readings.',
      _SafetyState.impact =>
        'Acceleration is above 2.5 g. Monitoring for a fall pattern.',
      _SafetyState.tilt =>
        'Tilt is above 45°. The wearer may be lying down.',
      _SafetyState.fall =>
        'A fall was confirmed. Check the wearer immediately.',
    };
  }

  IconData get icon {
    return switch (this) {
      _SafetyState.stable => Icons.verified_user_outlined,
      _SafetyState.waiting => Icons.hourglass_empty_rounded,
      _SafetyState.impact => Icons.bolt_rounded,
      _SafetyState.tilt => Icons.screen_rotation_alt_rounded,
      _SafetyState.fall => Icons.warning_amber_rounded,
    };
  }

  Color color(ThemeData theme) {
    return switch (this) {
      _SafetyState.stable => AppColors.success,
      _SafetyState.waiting => theme.colorScheme.onSurfaceVariant,
      _SafetyState.impact => AppColors.warning,
      _SafetyState.tilt => AppColors.warning,
      _SafetyState.fall => theme.colorScheme.error,
    };
  }
}

class _RecentEvent extends StatelessWidget {
  const _RecentEvent({required this.event});

  final FallEvent event;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final highImpact = (event.impactG ?? 0) >= 3;
    final color = highImpact ? theme.colorScheme.error : AppColors.warning;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.warning_amber_rounded,
                  color: color,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Fall detected',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      formatShortDateTime(event.time),
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    formatImpact(event.impactG),
                    style: theme.textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    formatTilt(event.tiltDeg),
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NetworkCard extends StatelessWidget {
  const _NetworkCard({required this.ble, required this.onManage});

  final BleService ble;
  final VoidCallback onManage;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          children: [
            InfoRow(
              label: 'Bluetooth',
              value: ble.status,
              icon: Icons.bluetooth_rounded,
              valueColor: ble.isReady ? AppColors.success : null,
            ),
            const Divider(height: 24),
            InfoRow(
              label: 'WiFi',
              value: wifiStateLabel(ble.wifiState),
              icon: Icons.wifi_rounded,
              valueColor: ble.wifiState == 'connected'
                  ? AppColors.success
                  : null,
            ),
            const Divider(height: 24),
            InfoRow(
              label: 'IP address',
              value: ble.ipAddress ?? '--',
              icon: Icons.lan_outlined,
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: onManage,
                icon: const Icon(Icons.settings_ethernet_rounded, size: 18),
                label: const Text('Manage connection'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
