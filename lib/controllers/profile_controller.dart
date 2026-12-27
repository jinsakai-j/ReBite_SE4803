import 'dart:typed_data';

import 'package:get/get.dart';

class ProfileController extends GetxController {
  ProfileController({required bool isTenant})
    : name = (isTenant ? 'ReBite Tenant' : 'Andi Pratama').obs,
      email = (isTenant ? 'tenant@rebite.com' : 'pembeli@rebite.com').obs;

  final RxString name;
  final RxString email;

  final phone = '081234567890'.obs;
  final address = 'Bandung, Jawa Barat'.obs;

  final Rxn<Uint8List> photoBytes = Rxn<Uint8List>();

  final RxList<String> addresses = <String>[
    'Rumah — Bandung, Jawa Barat',
    'Kantor — Jl. Asia Afrika No. 8, Bandung',
  ].obs;

  void updateDetails({
    required String name,
    required String email,
    required String phone,
  }) {
    this.name.value = name;
    this.email.value = email;
    this.phone.value = phone;
  }

  void updatePhoto(Uint8List bytes) {
    photoBytes.value = bytes;
  }

  void updateAddress(String newAddress) {
    final value = newAddress.trim();
    if (value.isEmpty) return;

    address.value = value;

    if (!addresses.any((item) => item.endsWith(value))) {
      addresses.add('Alamat — $value');
    }
  }
}
