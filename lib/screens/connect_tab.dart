import 'package:flutter/material.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart';

import '../services/ble_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/ui_kit.dart';
import '../widgets/wifi_card.dart';

class ConnectTab extends StatefulWidget {
  const ConnectTab({super.key, required this.ble});

  final BleService ble;

  @override
  State<ConnectTab> createState() => _ConnectTabState();
}

class _ConnectTabState extends State<ConnectTab> {
  bool _showAllDevices = false;
  bool _busy = false;

  Future<void> _scan() async {
    final error = await widget.ble.startScan();
    if (!mounted || error == null) return;
    _showMessage(error);
  }

  Future<void> _connect(BluetoothDevice device) async {
    if (_busy) return;
    setState(() => _busy = true);
    final error = await widget.ble.connect(device);
    if (!mounted) return;
    setState(() => _busy = false);
    if (error != null) {
      _showMessage(error);
    } else {
      _showMessage('Connected to ${widget.ble.deviceLabel}');
    }
  }

  Future<void> _disconnect() async {
    await widget.ble.disconnect();
    if (!mounted) return;
    _showMessage('Disconnected');
  }

  Future<void> _clearAlert() async {
    final error = await widget.ble.clearDeviceFall();
    if (!mounted) return;
    if (error != null) {
      _showMessage(error);
      return;
    }
    _showMessage('Fall alert cleared');
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  List<ScanResult> _visibleResults() {
    final results = widget.ble.scanResults
        .where((result) {
          if (_showAllDevices) return true;
          final name = result.device.platformName.toLowerCase();
          final advName = result.device.advName.toLowerCase();
          return name.contains('fall') || advName.contains('fall');
        })
        .toList();
    results.sort((a, b) => b.rssi.compareTo(a.rssi));
    return results;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.ble,
      builder: (context, _) {
        final ble = widget.ble;
        final results = _visibleResults();

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            SectionHeader(
              title: 'Device connection',
              subtitle: 'Bluetooth Low Energy',
              trailing: StatusPill(
                label: ble.isReady
                    ? 'READY'
                    : ble.isConnecting
                        ? 'CONNECTING'
                        : 'OFFLINE',
                tone: ble.isReady
                    ? PillTone.success
                    : ble.isConnecting
                        ? PillTone.warning
                        : PillTone.neutral,
                compact: true,
              ),
            ),
            const SizedBox(height: 12),
            if (ble.isConnected || ble.isConnecting)
              _ConnectedCard(
                ble: ble,
                busy: _busy,
                onDisconnect: _disconnect,
                onClearAlert: _clearAlert,
              )
            else
              _DisconnectedCard(
                ble: ble,
                busy: _busy,
                onScan: ble.isScanning ? ble.stopScan : _scan,
              ),
            const SizedBox(height: 24),
            SectionHeader(
              title: 'Nearby devices',
              subtitle: _showAllDevices
                  ? 'Showing all BLE devices'
                  : 'Filtered to fall detectors',
              trailing: _showAllDevices
                  ? null
                  : const StatusPill(
                      label: 'FILTER ON',
                      tone: PillTone.info,
                      compact: true,
                    ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        FilledButton.icon(
                          onPressed: ble.isScanning ? ble.stopScan : _scan,
                          icon: ble.isScanning
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.bluetooth_searching),
                          label: Text(
                            ble.isScanning ? 'Stop scan' : 'Scan for devices',
                          ),
                        ),
                        const Spacer(),
                        IconButton.filledTonal(
                          tooltip: 'Refresh scan',
                          onPressed: ble.isScanning ? null : _scan,
                          icon: const Icon(Icons.refresh_rounded),
                        ),
                      ],
                    ),
                    if (ble.isScanning) ...[
                      const SizedBox(height: 14),
                      const LinearProgressIndicator(),
                      const SizedBox(height: 6),
                      Text(
                        'Discovering nearby devices...',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                    const Divider(height: 24),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: const Text('Show all BLE devices'),
                      subtitle: const Text(
                        'Useful when the device name is not configured yet.',
                      ),
                      value: _showAllDevices,
                      onChanged: (value) {
                        setState(() => _showAllDevices = value);
                      },
                    ),
                    const Divider(height: 24),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: const Text('Auto-connect to last device'),
                      subtitle: Text(
                        ble.lastDeviceId == null
                            ? 'Connect once to remember this detector.'
                            : ble.autoConnectEnabled
                                ? 'Reconnect automatically when the app starts.'
                                : 'Saved detector will not reconnect automatically.',
                      ),
                      value:
                          ble.autoConnectEnabled && ble.lastDeviceId != null,
                      onChanged: ble.lastDeviceId == null
                          ? null
                          : (value) => ble.setAutoConnectEnabled(value),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            if (results.isEmpty)
              Card(
                child: EmptyState(
                  icon: ble.isScanning
                      ? Icons.radar_rounded
                      : Icons.bluetooth_disabled_rounded,
                  title: ble.isScanning
                      ? 'Searching for devices'
                      : 'No devices found',
                  message: ble.isScanning
                      ? 'Keep the phone close to the fall detector.'
                      : 'Power on the detector, then start a scan.',
                  compact: true,
                ),
              )
            else
              for (final result in results) ...[
                _DeviceCard(
                  result: result,
                  busy: _busy || ble.isConnecting,
                  connected:
                      ble.device?.remoteId.str == result.device.remoteId.str,
                  onConnect: () => _connect(result.device),
                ),
                const SizedBox(height: 8),
              ],
            if (ble.error != null) ...[
              const SizedBox(height: 6),
              Card(
                color: Theme.of(context).colorScheme.errorContainer,
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        color: Theme.of(context).colorScheme.onErrorContainer,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          ble.error!,
                          style: Theme.of(context)
                              .textTheme
                              .bodySmall
                              ?.copyWith(
                                color: Theme.of(context)
                                    .colorScheme
                                    .onErrorContainer,
                              ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 24),
            const SectionHeader(
              title: 'Network',
              subtitle: 'WiFi provisioning for the device',
            ),
            const SizedBox(height: 12),
            WifiCard(ble: ble),
            const SizedBox(height: 10),
            Text(
              'WiFi credentials are sent directly to the device over BLE. '
              'The saved network name stays on this phone for convenience.',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    height: 1.4,
                  ),
            ),
          ],
        );
      },
    );
  }
}

class _ConnectedCard extends StatelessWidget {
  const _ConnectedCard({
    required this.ble,
    required this.busy,
    required this.onDisconnect,
    required this.onClearAlert,
  });

  final BleService ble;
  final bool busy;
  final Future<void> Function() onDisconnect;
  final Future<void> Function() onClearAlert;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [AppColors.teal, AppColors.deepTeal],
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: const Icon(
                    Icons.bluetooth_connected_rounded,
                    color: Colors.white,
                    size: 25,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        ble.deviceLabel,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        ble.isReady ? 'Device is ready' : 'Connecting...',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                StatusPill(
                  label: ble.isTelemetryLive ? 'STREAMING' : 'WAITING',
                  tone: ble.isTelemetryLive
                      ? PillTone.success
                      : PillTone.warning,
                  compact: true,
                ),
              ],
            ),
            const SizedBox(height: 16),
            InfoRow(
              label: 'Status',
              value: ble.status,
              icon: Icons.info_outline_rounded,
            ),
            const SizedBox(height: 10),
            InfoRow(
              label: 'Device ID',
              value: ble.device?.remoteId.str ?? '--',
              icon: Icons.fingerprint_rounded,
            ),
            const SizedBox(height: 10),
            InfoRow(
              label: 'Last update',
              value: formatRelativeTime(ble.lastSeen),
              icon: Icons.schedule_rounded,
            ),
            const SizedBox(height: 10),
            InfoRow(
              label: 'Sensor samples',
              value: '${ble.sampleCount}',
              icon: Icons.sensors_rounded,
            ),
            if (ble.lastMessage != null) ...[
              const SizedBox(height: 10),
              InfoRow(
                label: 'Latest packet',
                value: _shortPacket(ble.lastMessage!),
                icon: Icons.data_object_rounded,
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                if (ble.fallActive) ...[
                  Expanded(
                    child: FilledButton.tonalIcon(
                      onPressed: onClearAlert,
                      icon: const Icon(Icons.notifications_off_outlined),
                      label: const Text('Clear alert'),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: busy || ble.isConnecting ? null : onDisconnect,
                    icon: const Icon(Icons.link_off_rounded),
                    label: const Text('Disconnect'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _shortPacket(String message) {
    if (message.length <= 26) return message;
    return '${message.substring(0, 26)}...';
  }
}

class _DisconnectedCard extends StatelessWidget {
  const _DisconnectedCard({
    required this.ble,
    required this.busy,
    required this.onScan,
  });

  final BleService ble;
  final bool busy;
  final VoidCallback onScan;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GradientPanel(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.bluetooth_rounded,
                  color: Colors.white,
                  size: 23,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'No device connected',
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Power on the FallDetector and keep it close.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Colors.white.withValues(alpha: 0.75),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: busy ? null : onScan,
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: AppColors.deepTeal,
              ),
              icon: ble.isScanning
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.bluetooth_searching_rounded),
              label: Text(
                ble.isScanning ? 'Stop scanning' : 'Scan for FallDetector',
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DeviceCard extends StatelessWidget {
  const _DeviceCard({
    required this.result,
    required this.busy,
    required this.connected,
    required this.onConnect,
  });

  final ScanResult result;
  final bool busy;
  final bool connected;
  final VoidCallback onConnect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final name = result.device.platformName.isNotEmpty
        ? result.device.platformName
        : result.device.advName.isNotEmpty
            ? result.device.advName
            : 'Unnamed device';

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: theme.colorScheme.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                Icons.sensors_rounded,
                color: theme.colorScheme.primary,
                size: 21,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    result.device.remoteId.str,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      SignalBars(rssi: result.rssi),
                      const SizedBox(width: 6),
                      Text(
                        '${result.rssi} dBm',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            connected
                ? const StatusPill(
                    label: 'CONNECTED',
                    tone: PillTone.success,
                    compact: true,
                  )
                : FilledButton(
                    onPressed: busy ? null : onConnect,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                    child: const Text('Connect'),
                  ),
          ],
        ),
      ),
    );
  }
}
