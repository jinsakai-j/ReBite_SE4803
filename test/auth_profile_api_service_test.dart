import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get/get.dart';
import 'package:rebite_mobile/controllers/auth_controller.dart';
import 'package:rebite_mobile/controllers/notification_controller.dart';
import 'package:rebite_mobile/controllers/profile_controller.dart';
import 'package:rebite_mobile/pages/profile_screen.dart';
import 'package:rebite_mobile/services/token_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:rebite_mobile/services/auth_api_service.dart';
import 'package:rebite_mobile/services/profile_api_service.dart';

void main() {
  group('AuthApiService', () {
    test('login mengembalikan token dan user dari respons sukses', () async {
      final service = AuthApiService(
        client: MockClient((request) async {
          expect(request.method, 'POST');
          expect(request.url.path, '/api/login');
          final body = jsonDecode(request.body) as Map<String, dynamic>;
          expect(body['email'], 'user@example.com');
          expect(body['password'], 'password123');
          return http.Response(
            jsonEncode({
              'message': 'Login berhasil.',
              'data': {
                'user': {
                  'id': 1,
                  'name': 'User',
                  'email': 'user@example.com',
                  'role': 'pembeli',
                  'phone': null,
                  'address': null,
                  'photo_path': null,
                },
                'token': 'token-123',
              },
            }),
            200,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      final result = await service.login(
        email: 'user@example.com',
        password: 'password123',
      );

      expect(result.token, 'token-123');
      expect(result.role, 'pembeli');
      expect(result.user['email'], 'user@example.com');
    });

    test('login melempar pesan server saat kredensial salah', () async {
      final service = AuthApiService(
        client: MockClient((_) async {
          return http.Response(
            jsonEncode({'message': 'Email atau password salah.'}),
            401,
            headers: {'content-type': 'application/json'},
          );
        }),
      );

      expect(
        () => service.login(email: 'user@example.com', password: 'salah'),
        throwsA(
          isA<AuthApiException>().having(
            (e) => e.message,
            'message',
            'Email atau password salah.',
          ),
        ),
      );
    });

    test('logout mengirim Authorization bearer token', () async {
      String? authHeader;
      final service = AuthApiService(
        client: MockClient((request) async {
          authHeader = request.headers['Authorization'];
          expect(request.method, 'POST');
          expect(request.url.path, '/api/logout');
          return http.Response(
            jsonEncode({'message': 'Logout berhasil.'}),
            200,
          );
        }),
      );

      await service.logout(token: 'secret-token');

      expect(authHeader, 'Bearer secret-token');
    });
  });

  group('ProfileApiService', () {
    test('getProfile mengembalikan data user', () async {
      final service = ProfileApiService(
        client: MockClient((request) async {
          expect(request.method, 'GET');
          expect(request.url.path, '/api/profile');
          expect(request.headers['Authorization'], 'Bearer token-abc');
          return http.Response(
            jsonEncode({
              'data': {
                'user': {
                  'id': 2,
                  'name': 'Nama',
                  'email': 'nama@example.com',
                  'role': 'penjual',
                  'phone': '0812',
                  'address': 'Bandung',
                  'photo_path': null,
                },
              },
            }),
            200,
          );
        }),
      );

      final user = await service.getProfile(token: 'token-abc');

      expect(user['name'], 'Nama');
      expect(user['role'], 'penjual');
      expect(user['address'], 'Bandung');
    });

    test('updateProfile tidak mengirim role atau photo_path', () async {
      Map<String, dynamic>? body;
      final service = ProfileApiService(
        client: MockClient((request) async {
          expect(request.method, 'PUT');
          expect(request.url.path, '/api/profile');
          body = jsonDecode(request.body) as Map<String, dynamic>;
          return http.Response(
            jsonEncode({
              'message': 'Profil berhasil diperbarui.',
              'data': {
                'user': {
                  'id': 2,
                  'name': 'Nama Baru',
                  'email': 'baru@example.com',
                  'role': 'pembeli',
                  'phone': '0899',
                  'address': 'Alamat Baru',
                  'photo_path': null,
                },
              },
            }),
            200,
          );
        }),
      );

      final user = await service.updateProfile(
        token: 'token-abc',
        name: 'Nama Baru',
        email: 'baru@example.com',
        phone: '0899',
        address: 'Alamat Baru',
      );

      expect(body, {
        'name': 'Nama Baru',
        'email': 'baru@example.com',
        'phone': '0899',
        'address': 'Alamat Baru',
      });
      expect(body!.containsKey('role'), isFalse);
      expect(body!.containsKey('photo_path'), isFalse);
      expect(user['name'], 'Nama Baru');
    });

    test('updateProfile melempar error 401 saat token tidak valid', () async {
      final service = ProfileApiService(
        client: MockClient((_) async {
          return http.Response(
            jsonEncode({'message': 'Unauthenticated.'}),
            401,
          );
        }),
      );

      expect(
        () => service.updateProfile(
          token: 'bad-token',
          name: 'A',
          email: 'a@b.com',
          phone: '1',
          address: 'x',
        ),
        throwsA(
          isA<AuthApiException>().having(
            (e) => e.isUnauthorized,
            'isUnauthorized',
            true,
          ),
        ),
      );
    });
  });
  testWidgets(
    'Edit Alamat menyimpan PUT /api/profile tanpa error lifecycle dialog',
    (tester) async {
      Map<String, dynamic>? putBody;
      final user = {
        'id': 1,
        'name': 'Andi',
        'email': 'andi@example.com',
        'role': 'pembeli',
        'phone': '081234567890',
        'address': 'Bandung',
        'photo_path': null,
      };

      final apiClient = MockClient((request) async {
        if (request.method == 'GET') {
          return http.Response(
            jsonEncode({
              'data': {'user': user},
            }),
            200,
          );
        }
        putBody = jsonDecode(request.body) as Map<String, dynamic>;
        final updated = {...user, ...putBody!};
        return http.Response(
          jsonEncode({
            'data': {'user': updated},
          }),
          200,
        );
      });

      Get.put<NotificationController>(NotificationController());
      Get.put<AuthController>(
        AuthController(
          apiService: AuthApiService(
            client: MockClient((_) async => http.Response('{}', 200)),
          ),
          tokenStorage: _FakeTokenStorage(),
        ),
      );
      Get.put<ProfileController>(
        ProfileController(
          isTenant: false,
          apiService: ProfileApiService(client: apiClient),
          tokenStorage: _FakeTokenStorage(),
        ),
      );

      await tester.pumpWidget(
        GetMaterialApp(
          home: ProfileScreen(isTenant: false, onOpenOrders: () {}),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Alamat Saya'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'Rumah - Bandung');
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();

      expect(putBody, {
        'name': 'Andi',
        'email': 'andi@example.com',
        'phone': '081234567890',
        'address': 'Rumah - Bandung',
      });
      expect(find.text('Rumah - Bandung'), findsWidgets);
      expect(tester.takeException(), isNull);

      Get.reset();
    },
  );
}

class _FakeTokenStorage extends TokenStorage {
  @override
  Future<String?> readToken() async => 'test-token';

  @override
  Future<void> clearToken() async {}
}
