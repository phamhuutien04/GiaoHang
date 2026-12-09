import 'package:flutter/material.dart';
import 'screens/auth/auth_gate.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  AppThemeController.applySystemUi();
  runApp(const ShipMatchApp());
}

class ShipMatchApp extends StatefulWidget {
  const ShipMatchApp({super.key});

  @override
  State<ShipMatchApp> createState() => _ShipMatchAppState();
}

class _ShipMatchAppState extends State<ShipMatchApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangePlatformBrightness() {
    if (AppThemeController.mode.value == ThemeMode.system && mounted) {
      AppThemeController.applySystemUi();
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: AppThemeController.mode,
      builder: (context, mode, _) => MaterialApp(
        title: 'ShipMatch AI',
        debugShowCheckedModeBanner: false,
        theme: AppTheme.theme,
        home: const AuthGate(),
      ),
    );
  }
}
