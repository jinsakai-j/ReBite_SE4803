import 'package:flutter/material.dart';
import 'package:rebite_mobile/pages/home_pages.dart';
import 'package:rebite_mobile/pages/tenant_dashboard_screen.dart';

import 'package:get/get.dart';

import 'theme/app_theme.dart';
import 'routes/app_routes.dart';
import 'pages/welcome_screen.dart';
import 'pages/splash_screen.dart';
import 'pages/login_screen.dart';
import 'pages/register_screen.dart';
import 'controllers/auth_controller.dart';

void main() {
  Get.put(AuthController(), permanent: true);
  runApp(const ReBiteApp());
}

class ReBiteApp extends StatelessWidget {
  const ReBiteApp({super.key});

  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: 'ReBite',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.lightTheme,
      initialRoute: AppRoutes.splash,
      routes: {
        AppRoutes.splash: (context) => const SplashScreen(),
        AppRoutes.welcome: (context) => const WelcomeScreen(),
        AppRoutes.login: (context) => const LoginScreen(),
        AppRoutes.register: (context) => const RegisterScreen(),
        '/tenant-dashboard': (context) => const TenantDashboardScreen(),

        '/home': (context) => const HomePage(),
      },
    );
  }
}
