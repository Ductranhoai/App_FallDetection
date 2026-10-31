import 'package:flutter/material.dart';

import 'screens/home_page.dart';
import 'services/ble_service.dart';
import 'theme/app_theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final ble = BleService();
  await ble.init();
  runApp(FallDetectionApp(ble: ble));
}

class FallDetectionApp extends StatelessWidget {
  const FallDetectionApp({super.key, required this.ble});

  final BleService ble;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Fall Detection',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: ThemeMode.system,
      home: HomePage(ble: ble),
    );
  }
}
