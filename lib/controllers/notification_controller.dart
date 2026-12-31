import 'package:get/get.dart';

class ReBiteNotification {
  const ReBiteNotification({
    required this.id,
    required this.role,
    required this.title,
    required this.message,
    this.isRead = false,
  });

  final int id;
  final String role;
  final String title;
  final String message;
  final bool isRead;
}

class NotificationController extends GetxController {
  final notifications = <ReBiteNotification>[].obs;

  @override
  void onInit() {
    super.onInit();

    // Data contoh untuk menguji tampilan.
    notifications.assignAll([
      const ReBiteNotification(
        id: 1,
        role: 'Pembeli',
        title: 'Selamat datang di ReBite!',
        message: 'Ini adalah contoh notifikasi Pembeli.',
      ),
      const ReBiteNotification(
        id: 2,
        role: 'Pembeli',
        title: 'Informasi Pesanan',
        message: 'Status pesanan nantinya muncul di sini.',
      ),
      const ReBiteNotification(
        id: 3,
        role: 'Penjual',
        title: 'Selamat datang, Tenant!',
        message: 'Ini adalah contoh notifikasi Penjual.',
      ),
    ]);
  }

  List<ReBiteNotification> notificationsFor(String role) {
    return notifications.where((item) => item.role == role).toList();
  }

  int unreadCount(String role) {
    return notifications
        .where((item) => item.role == role && !item.isRead)
        .length;
  }

  void markAsRead(int id) {
    final index = notifications.indexWhere((item) => item.id == id);

    if (index == -1 || notifications[index].isRead) return;

    final old = notifications[index];

    notifications[index] = ReBiteNotification(
      id: old.id,
      role: old.role,
      title: old.title,
      message: old.message,
      isRead: true,
    );
  }

  void markAllAsRead(String role) {
    for (final item in notificationsFor(role)) {
      markAsRead(item.id);
    }
  }
}
