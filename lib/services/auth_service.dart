import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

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
  static const String _baseUrl = 'https://mola.forloop.my.id/api';
  static const String _apiKey = 'moL@-2026';
  static const Duration _requestTimeout = Duration(seconds: 15);

  static Future<String> login({
    required String email,
    required String password,
  }) async {
    final response = await _send(
      http.post(
        Uri.parse('$_baseUrl/login'),
        headers: _headers(withJsonContentType: true),
        body: jsonEncode({'email': email.trim(), 'password': password}),
      ),
    );
    final responseData = _decodeResponse(response, operation: 'Login');
    final result = _readAuthData(responseData, response, operation: 'Login');
    await PreferenceService.saveCachedUser(result.user);
    return result.token;
  }

  static Future<String> register({
    required String name,
    required String email,
    String? phone,
    required String password,
    required String passwordConfirmation,
  }) async {
    final requestBody = <String, dynamic>{
      'name': name.trim(),
      'email': email.trim(),
      'phone': phone == null || phone.trim().isEmpty ? null : phone.trim(),
      'password': password,
      'password_confirmation': passwordConfirmation,
    };
    final response = await _send(
      http.post(
        Uri.parse('$_baseUrl/register'),
        headers: _headers(withJsonContentType: true),
        body: jsonEncode(requestBody),
      ),
    );
    final responseData = _decodeResponse(response, operation: 'Registrasi');
    final result = _readAuthData(
      responseData,
      response,
      operation: 'Registrasi',
    );
    await PreferenceService.saveCachedUser(result.user);
    return result.token;
  }

  static Future<UserModel> getCurrentUser(String accessToken) async {
    final response = await _send(
      http.get(
        Uri.parse('$_baseUrl/profile'),
        headers: _headers(accessToken: accessToken),
      ),
    );
    final responseData = _decodeResponse(response, operation: 'Validasi sesi');
    final data = responseData['data'];
    final userData = data is Map<String, dynamic> ? data['user'] : null;
    if (userData is! Map<String, dynamic>) {
      throw AuthException(
        'Respons profil tidak berisi data user yang valid.',
        statusCode: response.statusCode,
      );
    }

    try {
      final user = UserModel.fromJson(userData);
      await PreferenceService.saveCachedUser(user);
      return user;
    } on FormatException catch (error) {
      throw AuthException(error.message, statusCode: response.statusCode);
    }
  }

  static Future<void> logout() async {
    final accessToken = await PreferenceService.getAccessToken();
    if (accessToken == null || accessToken.isEmpty) {
      await _clearLocalSession();
      return;
    }

    try {
      final response = await _send(
        http.post(
          Uri.parse('$_baseUrl/logout'),
          headers: _headers(
            accessToken: accessToken,
            withJsonContentType: true,
          ),
        ),
      );
      _decodeResponse(response, operation: 'Logout');
    } on AuthException catch (error) {
      if (error.statusCode != 401 && error.statusCode != 403) rethrow;
    }

    await _clearLocalSession();
  }

  static Future<void> _clearLocalSession() async {
    await PreferenceService.removeAccessToken();
    await PreferenceService.removeCachedUser();
  }

  static Map<String, String> _headers({
    String? accessToken,
    bool withJsonContentType = false,
  }) {
    return {
      'Accept': 'application/json',
      'api-key': _apiKey,
      if (withJsonContentType) 'Content-Type': 'application/json',
      if (accessToken != null && accessToken.isNotEmpty)
        'Authorization': 'Bearer $accessToken',
    };
  }

  static _AuthData _readAuthData(
    Map<String, dynamic> responseData,
    http.Response response, {
    required String operation,
  }) {
    final data = responseData['data'];
    if (data is! Map<String, dynamic>) {
      throw AuthException(
        'Respons $operation dari server tidak valid.',
        statusCode: response.statusCode,
      );
    }
    final token = data['token'];
    final userData = data['user'];
    if (token is! String || token.isEmpty) {
      throw AuthException(
        'Respons $operation tidak berisi token yang valid.',
        statusCode: response.statusCode,
      );
    }
    if (userData is! Map<String, dynamic>) {
      throw AuthException(
        'Respons $operation tidak berisi data user yang valid.',
        statusCode: response.statusCode,
      );
    }

    try {
      return _AuthData(token, UserModel.fromJson(userData));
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
        'Tidak dapat terhubung ke Mola Store: ${error.message}',
      );
    } on TimeoutException {
      throw const AuthException('Koneksi ke Mola Store melewati batas waktu.');
    }
  }
}

class _AuthData {
  const _AuthData(this.token, this.user);

  final String token;
  final UserModel user;
}
