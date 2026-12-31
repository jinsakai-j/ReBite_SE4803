import 'dart:typed_data';

import 'package:get/get.dart';

import '../services/auth_api_service.dart';
import '../services/profile_api_service.dart';
import '../services/token_storage.dart';
import 'auth_controller.dart';

class ProfileController extends GetxController {
  ProfileController({
    required bool isTenant,
    ProfileApiService? apiService,
    TokenStorage? tokenStorage,
  }) : name = (isTenant ? 'ReBite Tenant' : 'Andi Pratama').obs,
       email = (isTenant ? 'tenant@rebite.com' : 'pembeli@rebite.com').obs,
       _apiService = apiService ?? ProfileApiService(),
       _tokenStorage = tokenStorage ?? TokenStorage();

  final ProfileApiService _apiService;
  final TokenStorage _tokenStorage;

  final RxString name;
  final RxString email;

  final phone = '081234567890'.obs;
  final address = 'Bandung, Jawa Barat'.obs;

  final Rxn<Uint8List> photoBytes = Rxn<Uint8List>();

  final RxList<String> addresses = <String>[
    'Rumah — Bandung, Jawa Barat',
    'Kantor — Jl. Asia Afrika No. 8, Bandung',
  ].obs;

  final isLoading = false.obs;
  final isSaving = false.obs;
  final errorMessage = ''.obs;

  @override
  void onInit() {
    super.onInit();
    fetchProfile();
  }

  Future<bool> fetchProfile() async {
    isLoading.value = true;
    errorMessage.value = '';
    try {
      final token = await _requireToken();
      if (token == null) return false;

      final user = await _apiService.getProfile(token: token);
      _applyUser(user);
      return true;
    } on AuthApiException catch (e) {
      if (e.isUnauthorized) {
        await _handleUnauthorized();
        return false;
      }
      errorMessage.value = e.message;
      return false;
    } catch (_) {
      errorMessage.value = 'Gagal memuat profil. Silakan coba lagi.';
      return false;
    } finally {
      isLoading.value = false;
    }
  }

  Future<bool> saveProfile({
    required String name,
    required String email,
    required String phone,
  }) async {
    return _updateProfile(
      name: name,
      email: email,
      phone: phone,
      address: address.value,
    );
  }

  Future<bool> saveAddress(String newAddress) async {
    final value = newAddress.trim();
    if (value.isEmpty) return false;
    return _updateProfile(
      name: name.value,
      email: email.value,
      phone: phone.value,
      address: value,
    );
  }

  Future<bool> _updateProfile({
    required String name,
    required String email,
    required String phone,
    required String address,
  }) async {
    isSaving.value = true;
    errorMessage.value = '';
    try {
      final token = await _requireToken();
      if (token == null) return false;

      final user = await _apiService.updateProfile(
        token: token,
        name: name.trim(),
        email: email.trim(),
        phone: phone.trim(),
        address: address.trim(),
      );
      _applyUser(user);
      return true;
    } on AuthApiException catch (e) {
      if (e.isUnauthorized) {
        await _handleUnauthorized();
        return false;
      }
      errorMessage.value = e.message;
      return false;
    } catch (_) {
      errorMessage.value = 'Gagal menyimpan profil. Silakan coba lagi.';
      return false;
    } finally {
      isSaving.value = false;
    }
  }

  void updatePhoto(Uint8List bytes) {
    photoBytes.value = bytes;
  }

  void _applyUser(Map<String, dynamic> user) {
    name.value = (user['name'] ?? '').toString();
    email.value = (user['email'] ?? '').toString();
    phone.value = (user['phone'] ?? '').toString();
    address.value = (user['address'] ?? '').toString();

    final addressValue = address.value.trim();
    if (addressValue.isNotEmpty &&
        !addresses.any((item) => item.endsWith(addressValue))) {
      addresses.add('Alamat — $addressValue');
    }
  }

  Future<String?> _requireToken() async {
    final token = await _tokenStorage.readToken();
    if (token == null || token.isEmpty) {
      await _handleUnauthorized();
      return null;
    }
    return token;
  }

  Future<void> _handleUnauthorized() async {
    errorMessage.value = 'Sesi berakhir. Silakan login kembali.';
    if (Get.isRegistered<AuthController>()) {
      await Get.find<AuthController>().clearLocalSession();
    } else {
      await _tokenStorage.clearToken();
    }
  }
}
