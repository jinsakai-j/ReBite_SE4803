import 'package:get/get.dart';

class AuthController extends GetxController {
  final selectedRole = 'Pembeli'.obs;
  final isLoggedIn = false.obs;
  final currentEmail = ''.obs;

  bool get isTenant => selectedRole.value == 'Penjual';

  void setRole(String role) {
    selectedRole.value = role;
  }

  bool login({
    required String email,
    required String password,
  }) {
    final cleanEmail = email.trim().toLowerCase();

    final isBuyerValid =
        selectedRole.value == 'Pembeli' &&
        cleanEmail == 'pembeli@rebite.com' &&
        password == 'user12345';

    final isTenantValid =
        selectedRole.value == 'Penjual' &&
        cleanEmail == 'tenant@rebite.com' &&
        password == 'tenant12345';

    if (!isBuyerValid && !isTenantValid) {
      return false;
    }

    currentEmail.value = cleanEmail;
    isLoggedIn.value = true;

    return true;
  }

  void logout() {
    currentEmail.value = '';
    isLoggedIn.value = false;
    selectedRole.value = 'Pembeli';
  }
}