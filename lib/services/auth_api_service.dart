import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../config/api_config.dart';

class AuthApiException implements Exception {
  final String message;
  final int? statusCode;
  final Map<String, dynamic>? errors;

  const AuthApiException(this.message, {this.statusCode, this.errors});

  @override
  String toString() => message;
}

class AuthApiResult {
  final String token;
  final Map<String, dynamic> user;
  final String? message;

  const AuthApiResult({required this.token, required this.user, this.message});

  String get role => (user['role'] ?? '').toString();
}

class AuthApiService {
  final http.Client _client;

  AuthApiService({http.Client? client}) : _client = client ?? http.Client();

  Uri _uri(String path) => Uri.parse('${ApiConfig.baseUrl}$path');

  Map<String, String> get _headers => const {
    'Accept': 'application/json',
    'Content-Type': 'application/json',
  };

  Future<AuthApiResult> login({
    required String email,
    required String password,
  }) async {
    return _postAuth('/login', {'email': email, 'password': password});
  }

  Future<AuthApiResult> register({
    required String name,
    required String email,
    required String password,
    required String passwordConfirmation,
    required String role,
  }) async {
    return _postAuth('/register', {
      'name': name,
      'email': email,
      'password': password,
      'password_confirmation': passwordConfirmation,
      'role': role,
    });
  }

  Future<AuthApiResult> _postAuth(
    String path,
    Map<String, dynamic> body,
  ) async {
    http.Response response;
    try {
      response = await _client.post(
        _uri(path),
        headers: _headers,
        body: jsonEncode(body),
      );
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

    Map<String, dynamic> payload = {};
    if (response.body.isNotEmpty) {
      try {
        final decoded = jsonDecode(response.body);
        if (decoded is Map<String, dynamic>) {
          payload = decoded;
        }
      } catch (_) {
        throw const AuthApiException('Respons server tidak valid.');
      }
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      final data = payload['data'];
      if (data is! Map<String, dynamic>) {
        throw const AuthApiException('Format respons server tidak sesuai.');
      }

      final token = data['token'];
      final user = data['user'];
      if (token is! String || token.isEmpty || user is! Map<String, dynamic>) {
        throw const AuthApiException('Format respons server tidak sesuai.');
      }

      return AuthApiResult(
        token: token,
        user: user,
        message: payload['message']?.toString(),
      );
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
      return 'Email atau password salah.';
    }

    return 'Permintaan gagal. Silakan coba lagi.';
  }
}
