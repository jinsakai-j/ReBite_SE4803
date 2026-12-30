import 'package:flutter/material.dart';
import 'package:rebite_mobile/pages/home_pages.dart';
import 'package:rebite_mobile/pages/smart_features/smart_features_page.dart';
import 'package:rebite_mobile/pages/tenant_dashboard_screen.dart';
import 'package:rebite_mobile/pages/transaction/cart_page.dart';
import 'package:rebite_mobile/pages/transaction/order_history_page.dart';
import 'package:rebite_mobile/pages/transaction/tenant_verification_page.dart';
import 'package:get/get.dart';
import 'package:rebite_mobile/controllers/navigation_controller.dart';
import 'package:rebite_mobile/controllers/profile_controller.dart';
import 'package:rebite_mobile/controllers/notification_controller.dart';

import 'profile_screen.dart';

class MainNavigationScreen extends StatefulWidget {
  const MainNavigationScreen({super.key, required this.isTenant});

  final bool isTenant;

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  late final NavigationController _navigationController;

  @override
  void initState() {
    super.initState();
    _navigationController = Get.put(NavigationController());
    Get.put(ProfileController(isTenant: widget.isTenant));
    Get.put(NotificationController());
  }

  @override
  void dispose() {
    if (Get.isRegistered<NotificationController>()) {
      Get.delete<NotificationController>();
    }

    if (Get.isRegistered<ProfileController>()) {
      Get.delete<ProfileController>();
    }

    if (Get.isRegistered<NavigationController>()) {
      Get.delete<NavigationController>();
    }

    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pages = widget.isTenant
        ? <Widget>[
            const TenantDashboardScreen(),
            const SmartFeaturesPage(),
            const TenantVerificationPage(tenantId: 'TNT001'),
            ProfileScreen(
              isTenant: true,
              onOpenOrders: () => _navigationController.changeTab(2),
            ),
          ]
        : <Widget>[
            const HomePage(),
            CartPage(),
            const OrderHistoryPage(consumerId: 'CNS001'),
            ProfileScreen(
              isTenant: false,
              onOpenOrders: () => _navigationController.changeTab(2),
            ),
          ];
    final labels = widget.isTenant
        ? ['Dashboard', 'Smart', 'Pesanan', 'Profil']
        : ['Home', 'Keranjang', 'Pesanan', 'Profil'];
    final icons = widget.isTenant
        ? [
            Icons.dashboard_outlined,
            Icons.insights_outlined,
            Icons.receipt_long_outlined,
            Icons.person_outline,
          ]
        : [
            Icons.home_outlined,
            Icons.shopping_cart_outlined,
            Icons.receipt_long_outlined,
            Icons.person_outline,
          ];

    return Obx(() {
      final isFirstTab = _navigationController.selectedIndex.value == 0;

      return PopScope(
        canPop: isFirstTab,
        onPopInvokedWithResult: (didPop, result) {
          if (didPop) return;

          if (!isFirstTab) {
            _navigationController.changeTab(0);
          }
        },
        child: Scaffold(
          backgroundColor: const Color(0xFFF7FAF7),
          body: IndexedStack(
            index: _navigationController.selectedIndex.value,
            children: pages,
          ),
          bottomNavigationBar: BottomNavigationBar(
            currentIndex: _navigationController.selectedIndex.value,
            selectedItemColor: const Color(0xFF176B45),
            unselectedItemColor: const Color(0xFF718076),
            type: BottomNavigationBarType.fixed,
            onTap: _navigationController.changeTab,
            items: [
              for (var index = 0; index < labels.length; index++)
                BottomNavigationBarItem(
                  icon: Icon(icons[index]),
                  label: labels[index],
                ),
            ],
          ),
        ),
      );
    });
  }
}
