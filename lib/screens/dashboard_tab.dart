import 'package:flutter/material.dart';

import '../models/fall_event.dart';
import '../models/sensor_sample.dart';
import '../services/ble_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/ui_kit.dart';

class DashboardTab extends StatelessWidget {
  const DashboardTab({
    super.key,
    required this.ble,
    required this.onOpenCharts,
    required this.onOpenHistory,
    required this.onOpenConnect,
  });

  final BleService ble;
  final VoidCallback onOpenCharts;
  final VoidCallback onOpenHistory;
  final VoidCallback onOpenConnect;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ble,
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
              title: 'Live readings',
              subtitle: 'Streamed over BLE at 4 Hz',
              trailing: StatusPill(
                label: ble.isTelemetryLive ? 'LIVE' : 'WAITING',
                tone: ble.isTelemetryLive
                    ? PillTone.success
                    : PillTone.neutral,
                compact: true,
              ),
            ),
            const SizedBox(height: 12),
            _MetricGrid(sample: sample),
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

class _MetricGrid extends StatelessWidget {
  const _MetricGrid({required this.sample});

  final SensorSample? sample;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final magnitude = sample?.magnitude;
    final tilt = sample?.maxTilt;
    final impactTone = magnitude != null && magnitude > 2.5
        ? theme.colorScheme.error
        : AppColors.teal;
    final tiltTone = tilt != null && tilt > 45
        ? AppColors.warning
        : AppColors.violet;

    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 1.15,
      children: [
        MetricTile(
          label: 'Acceleration',
          value: formatDecimal(magnitude),
          unit: 'g',
          icon: Icons.speed_rounded,
          color: impactTone,
          caption: '|a|',
        ),
        MetricTile(
          label: 'Max tilt',
          value: formatDecimal(tilt, digits: 0),
          unit: '°',
          icon: Icons.screen_rotation_rounded,
          color: tiltTone,
          caption: 'threshold 45°',
        ),
        MetricTile(
          label: 'Rotation',
          value: formatDecimal(sample?.rotationMagnitude, digits: 0),
          unit: '°/s',
          icon: Icons.rotate_right_rounded,
          color: AppColors.cyan,
          caption: 'gyro',
        ),
        MetricTile(
          label: 'Chip temperature',
          value: formatDecimal(sample?.temperature),
          unit: '°C',
          icon: Icons.thermostat_rounded,
          color: AppColors.warning,
          caption: 'MPU6050',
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
