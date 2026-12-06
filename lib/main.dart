import 'package:flutter/material.dart';
import 'core/app_theme.dart';
import 'screens/auth/splash_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const InfraksyonApp());
}

class InfraksyonApp extends StatelessWidget {
  const InfraksyonApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'infrAksyon',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      home: const SplashScreen(),
    );
  }
}
