import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:rebite_mobile/controllers/notification_controller.dart';

import '../pages/notification_screen.dart';

class NotificationBell extends StatelessWidget {
  const NotificationBell({super.key, required this.isTenant});

  final bool isTenant;

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<NotificationController>();
    final role = isTenant ? 'Penjual' : 'Pembeli';

    return Obx(() {
      final unread = controller.unreadCount(role);

      return IconButton(
        tooltip: 'Notifikasi',
        icon: unread > 0
            ? Badge.count(
                count: unread,
                child: const Icon(Icons.notifications_outlined),
              )
            : const Icon(Icons.notifications_outlined),
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute<void>(
              builder: (_) => NotificationScreen(isTenant: isTenant),
            ),
          );
        },
      );
    });
  }
}
