import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/notification_alert_mode.dart';
import '../services/ble_service.dart';
import '../services/reminder_service.dart';
import '../services/theme_controller.dart';
import '../theme/app_theme.dart';
import 'charts_tab.dart';
import 'connect_tab.dart';
import 'dashboard_tab.dart';
import 'history_tab.dart';
import 'reminders_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({
    super.key,
    required this.ble,
    required this.themeController,
    required this.reminderService,
  });

  final BleService ble;
  final ThemeController themeController;
  final ReminderService reminderService;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  int _index = 0;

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

  Future<void> _openAppearanceSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => _AppearanceSheet(
        controller: widget.themeController,
      ),
    );
  }

  Future<void> _openCalendar() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => RemindersPage(service: widget.reminderService),
      ),
    );
  }

  Future<void> _openAlertModeSheet() async {
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      useSafeArea: true,
      builder: (_) => _AlertModeSheet(service: widget.reminderService),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.ble,
      builder: (context, _) {
        final ble = widget.ble;
        final theme = Theme.of(context);
        final overlay = (theme.brightness == Brightness.dark
                ? SystemUiOverlayStyle.light
                : SystemUiOverlayStyle.dark)
            .copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: theme.scaffoldBackgroundColor,
          systemNavigationBarIconBrightness: theme.brightness ==
                  Brightness.dark
              ? Brightness.light
              : Brightness.dark,
        );

        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: overlay,
          child: Scaffold(
            body: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  _HealthHeader(
                    ble: ble,
                    themeController: widget.themeController,
                    reminderService: widget.reminderService,
                    onAlertModeTap: _openAlertModeSheet,
                    onAppearanceTap: _openAppearanceSheet,
                  ),
                  Expanded(
                    child: IndexedStack(
                      index: _index,
                      children: [
                        DashboardTab(
                          ble: ble,
                          reminderService: widget.reminderService,
                          onOpenCalendar: _openCalendar,
                          onOpenCharts: () => _select(1),
                          onOpenHistory: () => _select(2),
                          onOpenConnect: () => _select(3),
                        ),
                        ChartsTab(ble: ble),
                        HistoryTab(ble: ble),
                        ConnectTab(ble: ble),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            bottomNavigationBar: NavigationBar(
              selectedIndex: _index,
              onDestinationSelected: _select,
              destinations: [
                NavigationDestination(
                  icon: Badge(
                    isLabelVisible: ble.fallActive,
                    backgroundColor: theme.colorScheme.error,
                    child: const Icon(Icons.dashboard_outlined),
                  ),
                  selectedIcon: Badge(
                    isLabelVisible: ble.fallActive,
                    backgroundColor: theme.colorScheme.error,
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
          ),
        );
      },
    );
  }
}

class _HealthHeader extends StatelessWidget {
  const _HealthHeader({
    required this.ble,
    required this.themeController,
    required this.reminderService,
    required this.onAlertModeTap,
    required this.onAppearanceTap,
  });

  final BleService ble;
  final ThemeController themeController;
  final ReminderService reminderService;
  final VoidCallback onAlertModeTap;
  final VoidCallback onAppearanceTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 10, 12),
      child: Row(
        children: [
          const _BrandMark(),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'FallCare',
                  style: theme.textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -0.6,
                  ),
                ),
                const SizedBox(height: 3),
                _HeaderStatus(ble: ble),
              ],
            ),
          ),
          const SizedBox(width: 4),
          ListenableBuilder(
            listenable: reminderService,
            builder: (context, _) {
              final silent = reminderService.isSilentMode;
              return IconButton.filledTonal(
                onPressed: onAlertModeTap,
                tooltip: silent
                    ? 'Notifications: Silent (vibrate only)'
                    : 'Notifications: Sound & vibration',
                icon: Icon(
                  silent
                      ? Icons.notifications_none_rounded
                      : Icons.notifications_active_rounded,
                  size: 20,
                ),
              );
            },
          ),
          const SizedBox(width: 4),
          ListenableBuilder(
            listenable: themeController,
            builder: (context, _) {
              return IconButton.filledTonal(
                onPressed: onAppearanceTap,
                tooltip: 'Appearance: ${_themeLabel(themeController.mode)}',
                icon: Icon(
                  _themeIcon(themeController.mode),
                  size: 20,
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _BrandMark extends StatelessWidget {
  const _BrandMark();

  @override
  Widget build(BuildContext context) {
    final primary = Theme.of(context).colorScheme.primary;

    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [primary, AppColors.deepTeal],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: primary.withValues(alpha: 0.24),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: const Icon(
        Icons.favorite_rounded,
        color: Colors.white,
        size: 24,
      ),
    );
  }
}

class _HeaderStatus extends StatelessWidget {
  const _HeaderStatus({required this.ble});

  final BleService ble;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (color, text) = _status(theme);

    return Row(
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.35),
                blurRadius: 5,
              ),
            ],
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: Text(
              text,
              key: ValueKey(text),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }

  (Color, String) _status(ThemeData theme) {
    if (ble.fallActive) {
      return (theme.colorScheme.error, 'Fall detected · Check the wearer');
    }
    if (ble.isReady && ble.isTelemetryLive) {
      return (AppColors.success, 'Live monitoring · Sensors active');
    }
    if (ble.isReady) {
      return (AppColors.success, 'Connected · Waiting for sensor data');
    }
    if (ble.isConnecting) {
      return (AppColors.warning, 'Connecting to FallDetector...');
    }
    return (
      theme.colorScheme.onSurfaceVariant,
      'Health monitoring · Device offline',
    );
  }
}

class _AlertModeSheet extends StatelessWidget {
  const _AlertModeSheet({required this.service});

  final ReminderService service;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListenableBuilder(
      listenable: service,
      builder: (context, _) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 2, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Notification alerts',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Choose how FallCare alerts you to care reminders.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      tooltip: 'Close',
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                for (final mode in NotificationAlertMode.values)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _AlertModeOption(
                      mode: mode,
                      selected: service.alertMode == mode,
                      onTap: () async {
                        Navigator.pop(context);
                        await service.setAlertMode(mode);
                      },
                    ),
                  ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                      Icons.lock_outline_rounded,
                      size: 15,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'This preference is saved on this phone and applies to all reminders.',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _AlertModeOption extends StatelessWidget {
  const _AlertModeOption({
    required this.mode,
    required this.selected,
    required this.onTap,
  });

  final NotificationAlertMode mode;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: selected
                ? scheme.primary.withValues(alpha: 0.08)
                : scheme.surfaceContainerHighest.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected
                  ? scheme.primary.withValues(alpha: 0.5)
                  : scheme.outlineVariant,
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: selected
                      ? scheme.primary.withValues(alpha: 0.14)
                      : scheme.surface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  mode == NotificationAlertMode.sound
                      ? Icons.volume_up_rounded
                      : Icons.vibration_rounded,
                  size: 20,
                  color: selected ? scheme.primary : scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      mode.label,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      mode.description,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: selected ? scheme.primary : Colors.transparent,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? scheme.primary : scheme.outline,
                    width: 1.4,
                  ),
                ),
                child: selected
                    ? Icon(
                        Icons.check_rounded,
                        size: 14,
                        color: scheme.onPrimary,
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AppearanceSheet extends StatelessWidget {
  const _AppearanceSheet({required this.controller});

  final ThemeController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 2, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Appearance',
                            style: theme.textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.4,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Choose how FallCare looks on this device.',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      tooltip: 'Close',
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                for (final mode in ThemeMode.values)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _ThemeOption(
                      mode: mode,
                      selected: controller.mode == mode,
                      onTap: () => controller.setMode(mode),
                    ),
                  ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Icon(
                      Icons.lock_outline_rounded,
                      size: 15,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Your choice is saved on this device.',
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
      },
    );
  }
}

class _ThemeOption extends StatelessWidget {
  const _ThemeOption({
    required this.mode,
    required this.selected,
    required this.onTap,
  });

  final ThemeMode mode;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: selected
                ? scheme.primary.withValues(alpha: 0.08)
                : scheme.surfaceContainerHighest.withValues(alpha: 0.35),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected
                  ? scheme.primary.withValues(alpha: 0.5)
                  : scheme.outlineVariant,
              width: selected ? 1.4 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: selected
                      ? scheme.primary.withValues(alpha: 0.14)
                      : scheme.surface,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  _themeIcon(mode),
                  size: 20,
                  color: selected ? scheme.primary : scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _themeLabel(mode),
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      _themeDescription(mode),
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  color: selected ? scheme.primary : Colors.transparent,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? scheme.primary : scheme.outline,
                    width: 1.4,
                  ),
                ),
                child: selected
                    ? Icon(
                        Icons.check_rounded,
                        size: 14,
                        color: scheme.onPrimary,
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

IconData _themeIcon(ThemeMode mode) {
  return switch (mode) {
    ThemeMode.system => Icons.brightness_auto_rounded,
    ThemeMode.light => Icons.light_mode_rounded,
    ThemeMode.dark => Icons.dark_mode_rounded,
  };
}

String _themeLabel(ThemeMode mode) {
  return switch (mode) {
    ThemeMode.system => 'Automatic',
    ThemeMode.light => 'Light',
    ThemeMode.dark => 'Dark',
  };
}

String _themeDescription(ThemeMode mode) {
  return switch (mode) {
    ThemeMode.system => "Follow your phone's appearance",
    ThemeMode.light => 'Always use the light theme',
    ThemeMode.dark => 'Always use the dark theme',
  };
}
