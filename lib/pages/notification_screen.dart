import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:rebite_mobile/controllers/notification_controller.dart';

class NotificationScreen extends StatelessWidget {
  const NotificationScreen({super.key, required this.isTenant});

  final bool isTenant;

  @override
  Widget build(BuildContext context) {
    final controller = Get.find<NotificationController>();
    final role = isTenant ? 'Penjual' : 'Pembeli';

    return Scaffold(
      appBar: AppBar(
        title: const Text('Notifikasi'),
        centerTitle: true,
        actions: [
          TextButton(
            onPressed: () => controller.markAllAsRead(role),
            child: const Text('Baca Semua'),
          ),
        ],
      ),
      body: Obx(() {
        final items = controller.notificationsFor(role);

        if (items.isEmpty) {
          return const Center(child: Text('Belum ada notifikasi.'));
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: items.length,
          itemBuilder: (context, index) {
            final item = items[index];

            return Card(
              child: ListTile(
                leading: Icon(
                  item.isRead
                      ? Icons.notifications_none
                      : Icons.notifications_active,
                  color: const Color(0xFF176B45),
                ),
                title: Text(
                  item.title,
                  style: TextStyle(
                    fontWeight: item.isRead
                        ? FontWeight.normal
                        : FontWeight.bold,
                  ),
                ),
                subtitle: Text(item.message),
                trailing: item.isRead
                    ? const Icon(Icons.check, size: 18)
                    : const Icon(
                        Icons.circle,
                        color: Color(0xFF176B45),
                        size: 10,
                      ),
                onTap: () {
                  controller.markAsRead(item.id);
                },
              ),
            );
          },
        );
      }),
    );
  }
}
