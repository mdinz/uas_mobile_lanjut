import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/user_model.dart';
import 'preference_service.dart';

class AuthException implements Exception {
  const AuthException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

class AuthService {
  static const String _baseUrl = 'https://dummyjson.com';
  static const Duration _requestTimeout = Duration(seconds: 15);

  static Future<String> login({
    required String username,
    required String password,
  }) async {
    final response = await _send(
      http.post(
        Uri.parse('$_baseUrl/auth/login'),
        headers: const {'Content-Type': 'application/json'},
        body: jsonEncode({'username': username, 'password': password}),
      ),
    );
    final data = _decodeResponse(response, operation: 'Login');
    final accessToken = data['accessToken'];
    if (accessToken is! String || accessToken.isEmpty) {
      throw AuthException(
        'Respons login tidak berisi access token yang valid.',
        statusCode: response.statusCode,
      );
    }
    return accessToken;
  }

  static Future<UserModel> getCurrentUser(String accessToken) async {
    final response = await _send(
      http.get(
        Uri.parse('$_baseUrl/auth/me'),
        headers: {
          'Authorization': 'Bearer $accessToken',
          'Content-Type': 'application/json',
        },
      ),
    );
    final data = _decodeResponse(response, operation: 'Validasi sesi');
    try {
      return UserModel.fromJson(data);
    } on FormatException catch (error) {
      throw AuthException(error.message, statusCode: response.statusCode);
    }
  }

  static Map<String, dynamic> _decodeResponse(
    http.Response response, {
    required String operation,
  }) {
    final Object? decoded;
    try {
      decoded = jsonDecode(response.body);
    } on FormatException {
      throw AuthException(
        'Respons $operation dari server tidak valid.',
        statusCode: response.statusCode,
      );
    }

    if (decoded is! Map<String, dynamic>) {
      throw AuthException(
        'Respons $operation dari server tidak valid.',
        statusCode: response.statusCode,
      );
    }

    if (response.statusCode < 200 || response.statusCode >= 300) {
      final message = decoded['message'];
      throw AuthException(
        message is String && message.isNotEmpty
            ? message
            : '$operation gagal (${response.statusCode}).',
        statusCode: response.statusCode,
      );
    }

    return decoded;
  }

  static Future<http.Response> _send(Future<http.Response> request) async {
    try {
      return await request.timeout(_requestTimeout);
    } on http.ClientException catch (error) {
      throw AuthException(
        'Tidak dapat terhubung ke DummyJSON: ${error.message}',
      );
    } on TimeoutException {
      throw const AuthException('Koneksi ke DummyJSON melewati batas waktu.');
    }
  }

  static Future<void> logout() async {
    await PreferenceService.removeAccessToken();
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool('isLoggedIn', false);
  }

  static Future<String?> getUserEmail() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getString('registeredEmail');
  }

  static Future<String?> getUserName() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getString('registeredName');
  }
}
