import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'auth_api_service.dart';

class ProfileApiService {
  final http.Client _client;

  ProfileApiService({http.Client? client}) : _client = client ?? http.Client();

  Uri _uri(String path) => Uri.parse('${ApiConfig.baseUrl}$path');

  Map<String, String> _headers(String token) => {
    'Accept': 'application/json',
    'Content-Type': 'application/json',
    'Authorization': 'Bearer $token',
  };

  Future<Map<String, dynamic>> getProfile({required String token}) async {
    final response = await _send(() {
      return _client.get(_uri('/profile'), headers: _headers(token));
    });

    return _extractUser(response);
  }

  Future<Map<String, dynamic>> updateProfile({
    required String token,
    required String name,
    required String email,
    required String phone,
    required String address,
  }) async {
    final response = await _send(() {
      return _client.put(
        _uri('/profile'),
        headers: _headers(token),
        body: jsonEncode({
          'name': name,
          'email': email,
          'phone': phone,
          'address': address,
        }),
      );
    });

    return _extractUser(response);
  }

  Future<http.Response> _send(Future<http.Response> Function() request) async {
    try {
      return await request();
    } on SocketException {
      throw const AuthApiException(
        'Tidak dapat terhubung ke server. Periksa koneksi atau konfigurasi API.',
      );
    } on HttpException {
      throw const AuthApiException('Terjadi kesalahan jaringan.');
    } on FormatException {
      throw const AuthApiException('Respons server tidak valid.');
    } catch (_) {
      throw const AuthApiException('Terjadi kesalahan jaringan.');
    }
  }

  Map<String, dynamic> _extractUser(http.Response response) {
    final payload = _decodePayload(response.body);

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final data = payload['data'];
      if (data is Map<String, dynamic> &&
          data['user'] is Map<String, dynamic>) {
        return Map<String, dynamic>.from(data['user'] as Map);
      }
      throw const AuthApiException('Format respons server tidak sesuai.');
    }

    final message = _extractErrorMessage(payload, response.statusCode);
    final errors = payload['errors'] is Map<String, dynamic>
        ? payload['errors'] as Map<String, dynamic>
        : null;
    throw AuthApiException(
      message,
      statusCode: response.statusCode,
      errors: errors,
    );
  }

  Map<String, dynamic> _decodePayload(String body) {
    if (body.isEmpty) return {};
    try {
      final decoded = jsonDecode(body);
      if (decoded is Map<String, dynamic>) {
        return decoded;
      }
    } catch (_) {
      return {};
    }
    return {};
  }

  String _extractErrorMessage(Map<String, dynamic> payload, int statusCode) {
    final errors = payload['errors'];
    if (errors is Map<String, dynamic> && errors.isNotEmpty) {
      final first = errors.values.first;
      if (first is List && first.isNotEmpty) {
        return first.first.toString();
      }
      if (first is String && first.isNotEmpty) {
        return first;
      }
    }

    final message = payload['message'];
    if (message is String && message.isNotEmpty) {
      return message;
    }

    if (statusCode == 401) {
      return 'Sesi berakhir. Silakan login kembali.';
    }

    return 'Permintaan gagal. Silakan coba lagi.';
  }
}
