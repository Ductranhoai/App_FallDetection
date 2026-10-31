import 'package:flutter/material.dart';

import '../services/ble_service.dart';
import '../theme/app_theme.dart';
import '../widgets/ui_kit.dart';
import 'charts_tab.dart';
import 'connect_tab.dart';
import 'dashboard_tab.dart';
import 'history_tab.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.ble});

  final BleService ble;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _index = 0;

  static const List<String> _titles = [
    'Overview',
    'Charts',
    'History',
    'Connect',
  ];

  void _select(int index) {
    if (index == _index) return;
    setState(() => _index = index);
    final ble = widget.ble;
    if (index == 3 &&
        !ble.isConnected &&
        !ble.isConnecting &&
        !ble.isScanning &&
        ble.scanResults.isEmpty) {
      ble.startScan();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.ble,
      builder: (context, _) {
        final ble = widget.ble;
        return Scaffold(
          appBar: AppBar(
            toolbarHeight: 66,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Fall Detection',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                ),
                Text(
                  _titles[_index],
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: Theme.of(context)
                            .colorScheme
                            .onSurfaceVariant,
                      ),
                ),
              ],
            ),
            actions: [
              Padding(
                padding: const EdgeInsets.only(right: 16),
                child: _ConnectionIndicator(ble: ble),
              ),
            ],
          ),
          body: IndexedStack(
            index: _index,
            children: [
              DashboardTab(
                ble: ble,
                onOpenCharts: () => _select(1),
                onOpenHistory: () => _select(2),
                onOpenConnect: () => _select(3),
              ),
              ChartsTab(ble: ble),
              HistoryTab(ble: ble),
              ConnectTab(ble: ble),
            ],
          ),
          bottomNavigationBar: NavigationBar(
            selectedIndex: _index,
            onDestinationSelected: _select,
            destinations: [
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: ble.fallActive,
                  backgroundColor: Theme.of(context).colorScheme.error,
                  child: const Icon(Icons.dashboard_outlined),
                ),
                selectedIcon: Badge(
                  isLabelVisible: ble.fallActive,
                  backgroundColor: Theme.of(context).colorScheme.error,
                  child: const Icon(Icons.dashboard_rounded),
                ),
                label: 'Overview',
              ),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: ble.isTelemetryLive,
                  smallSize: 7,
                  backgroundColor: AppColors.success,
                  child: const Icon(Icons.show_chart_rounded),
                ),
                selectedIcon: const Icon(Icons.stacked_line_chart_rounded),
                label: 'Charts',
              ),
              NavigationDestination(
                icon: const Icon(Icons.history_rounded),
                selectedIcon: const Icon(Icons.timeline_rounded),
                label: 'History',
              ),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: ble.isReady,
                  smallSize: 7,
                  backgroundColor: AppColors.success,
                  child: const Icon(Icons.bluetooth_outlined),
                ),
                selectedIcon: const Icon(Icons.bluetooth_connected_rounded),
                label: 'Connect',
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ConnectionIndicator extends StatelessWidget {
  const _ConnectionIndicator({required this.ble});

  final BleService ble;

  @override
  Widget build(BuildContext context) {
    if (ble.fallActive) {
      return const StatusPill(
        label: 'FALL ALERT',
        tone: PillTone.danger,
        icon: Icons.warning_amber_rounded,
        compact: true,
      );
    }
    if (ble.isReady) {
      return StatusPill(
        label: ble.isTelemetryLive ? 'LIVE' : 'READY',
        tone: ble.isTelemetryLive ? PillTone.success : PillTone.info,
        icon: Icons.sensors_rounded,
        compact: true,
      );
    }
    if (ble.isConnecting) {
      return const StatusPill(
        label: 'CONNECTING',
        tone: PillTone.warning,
        compact: true,
      );
    }
    return const StatusPill(
      label: 'OFFLINE',
      tone: PillTone.neutral,
      compact: true,
    );
  }
}
