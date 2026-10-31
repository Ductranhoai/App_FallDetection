import 'package:flutter/material.dart';

import 'screens/home_page.dart';
import 'services/ble_service.dart';
import 'services/local_notification_service.dart';
import 'services/reminder_service.dart';
import 'services/theme_controller.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final ble = BleService();
  final themeController = ThemeController();
  final notificationService = LocalNotificationService();
  await notificationService.init();
  final reminderService = ReminderService(
    notifications: notificationService,
  );
  await Future.wait([
    ble.init(),
    themeController.load(),
    reminderService.load(),
  ]);
  runApp(
    FallDetectionApp(
      ble: ble,
      themeController: themeController,
      reminders: reminderService,
    ),
  );
}

class FallDetectionApp extends StatelessWidget {
  const FallDetectionApp({
    super.key,
    required this.ble,
    required this.themeController,
    required this.reminders,
  });

  final BleService ble;
  final ThemeController themeController;
  final ReminderService reminders;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: themeController,
      builder: (context, _) {
        return MaterialApp(
          title: 'FallCare',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: themeController.mode,
          home: HomePage(
            ble: ble,
            themeController: themeController,
            reminderService: reminders,
          ),
        );
      },
    );
  }
}
