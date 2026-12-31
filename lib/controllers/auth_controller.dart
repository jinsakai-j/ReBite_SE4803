import 'package:get/get.dart';

import '../services/auth_api_service.dart';
import '../services/token_storage.dart';

class AuthController extends GetxController {
  AuthController({AuthApiService? apiService, TokenStorage? tokenStorage})
    : _apiService = apiService ?? AuthApiService(),
      _tokenStorage = tokenStorage ?? TokenStorage();

  final AuthApiService _apiService;
  final TokenStorage _tokenStorage;

  final selectedRole = 'Pembeli'.obs;
  final isLoggedIn = false.obs;
  final currentEmail = ''.obs;
  final isLoading = false.obs;
  final errorMessage = ''.obs;

  bool get isTenant => selectedRole.value == 'Penjual';

  void setRole(String role) {
    selectedRole.value = role;
  }

  void clearError() {
    errorMessage.value = '';
  }

  Future<bool> login({required String email, required String password}) async {
    isLoading.value = true;
    errorMessage.value = '';
    try {
      final result = await _apiService.login(
        email: email.trim(),
        password: password,
      );
      await _tokenStorage.saveToken(result.token);
      _applyAuthenticatedUser(result);
      return true;
    } on AuthApiException catch (e) {
      errorMessage.value = e.message;
      return false;
    } catch (_) {
      errorMessage.value = 'Terjadi kesalahan. Silakan coba lagi.';
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  Future<bool> register({
    required String name,
    required String email,
    required String password,
    required String passwordConfirmation,
    required String role,
  }) async {
    isLoading.value = true;
    errorMessage.value = '';
    try {
      await _apiService.register(
        name: name.trim(),
        email: email.trim(),
        password: password,
        passwordConfirmation: passwordConfirmation,
        role: role,
      );
      return true;
    } on AuthApiException catch (e) {
      errorMessage.value = e.message;
      return false;
    } catch (_) {
      errorMessage.value = 'Terjadi kesalahan. Silakan coba lagi.';
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> logout() async {
    await _tokenStorage.clearToken();
    currentEmail.value = '';
    isLoggedIn.value = false;
    selectedRole.value = 'Pembeli';
    errorMessage.value = '';
  }

  void _applyAuthenticatedUser(AuthApiResult result) {
    final role = result.role.toLowerCase();
    selectedRole.value = role == 'penjual' ? 'Penjual' : 'Pembeli';
    currentEmail.value = (result.user['email'] ?? '').toString();
    isLoggedIn.value = true;
  }
}
