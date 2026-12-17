import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../services/auth_service.dart';
import '../services/preference_service.dart';

/// ViewModel untuk ProfileView (Mola Store): mengambil profil (`/profile`),
/// memperbarui profil (`PUT /profile`), dan logout (`POST /logout`).
class ProfileViewModel extends ChangeNotifier {
  static const String _baseUrl = 'https://mola.forloop.my.id/api';
  static const String _apiKey = 'moL@-2026';
  static const String _profileCacheKey = 'cached_mola_profile';
  static const Duration _timeout = Duration(seconds: 15);

  String _name = 'Pengguna';
  String _email = '-';
  String _phone = '-';
  String _role = 'CUSTOMER';
  String _address = '-';
  String _city = '-';
  String _avatarUrl = '';
  bool _loading = true;
  bool _saving = false;
  bool _usingCache = false;

  String get name => _name;
  String get email => _email;
  String get phone => _phone;
  String get role => _role;
  String get address => _address;
  String get city => _city;
  String get avatarUrl => _avatarUrl;
  bool get loading => _loading;
  bool get saving => _saving;
  bool get usingCache => _usingCache;

  bool get isAdmin => _role.toUpperCase() == 'ADMIN';

  static Map<String, String> _headers(String token) => {
        'Accept': 'application/json',
        'api-key': _apiKey,
        'Content-Type': 'application/json',
        'Authorization': 'Bearer $token',
      };

  Future<String?> init({http.Client? client}) async {
    _loading = true;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    final token = await PreferenceService.getAccessToken();

    if (token != null && token.isNotEmpty) {
      try {
        final uri = Uri.parse('$_baseUrl/profile');
        final response = await (client != null
                ? client.get(uri, headers: _headers(token))
                : http.get(uri, headers: _headers(token)))
            .timeout(_timeout);

        if (response.statusCode == 200) {
          final decoded = jsonDecode(response.body) as Map<String, dynamic>;
          final data = decoded['data'] as Map<String, dynamic>? ?? {};
          await prefs.setString(_profileCacheKey, jsonEncode(data));
          _applyProfilePayload(data, fromCache: false);
          return null;
        }

        if (response.statusCode == 401 || response.statusCode == 403) {
          await prefs.remove(_profileCacheKey);
          await AuthService.logout();
          return 'Sesi berakhir, silakan login kembali.';
        }
      } catch (_) {
        // Offline / timeout -> lanjut ke fallback cache.
      }
    }

    final rawCache = prefs.getString(_profileCacheKey);
    if (rawCache != null && rawCache.isNotEmpty) {
      try {
        final data = jsonDecode(rawCache) as Map<String, dynamic>;
        _applyProfilePayload(data, fromCache: true);
        return null;
      } catch (_) {
        // Abaikan cache rusak.
      }
    }

    _loading = false;
    notifyListeners();
    return 'Silakan login untuk melihat profil.';
  }

  Future<void> updateProfile({
    required String name,
    required String email,
    String? phone,
    String? address,
    String? city,
    http.Client? client,
  }) async {
    final token = await PreferenceService.getAccessToken();
    if (token == null || token.isEmpty) {
      throw Exception('Token tidak ditemukan. Silakan login ulang.');
    }

    _saving = true;
    notifyListeners();

    try {
      final body = <String, dynamic>{
        'name': name.trim(),
        'full_name': name.trim(),
        'email': email.trim(),
        'phone': (phone == null || phone.trim().isEmpty) ? null : phone.trim(),
        if (address != null) 'address': address.trim(),
        if (city != null) 'city': city.trim(),
      };

      final uri = Uri.parse('$_baseUrl/profile');
      final response = await (client != null
              ? client.put(uri, headers: _headers(token), body: jsonEncode(body))
              : http.put(uri, headers: _headers(token), body: jsonEncode(body)))
          .timeout(_timeout);

      final decoded = jsonDecode(response.body) as Map<String, dynamic>;
      if (response.statusCode < 200 || response.statusCode >= 300) {
        final msg = decoded['message'];
        throw Exception(
          msg is String && msg.isNotEmpty
              ? msg
              : 'Gagal memperbarui profil (${response.statusCode})',
        );
      }

      final data = decoded['data'] as Map<String, dynamic>? ?? {};
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_profileCacheKey, jsonEncode(data));
      _applyProfilePayload(data, fromCache: false);
    } finally {
      _saving = false;
      notifyListeners();
    }
  }

  void _applyProfilePayload(
    Map<String, dynamic> data, {
    required bool fromCache,
  }) {
    final user = data['user'] is Map<String, dynamic>
        ? data['user'] as Map<String, dynamic>
        : data;
    final profile = data['profile'] is Map<String, dynamic>
        ? data['profile'] as Map<String, dynamic>
        : const <String, dynamic>{};

    final rawName = (user['name'] as String? ?? '').trim();
    final rawEmail = (user['email'] as String? ?? '').trim();
    final rawPhone = (user['phone'] as String? ?? '').trim();
    final rawRole = (user['role'] as String? ?? 'customer').trim().toUpperCase();
    final rawAddress = (profile['address'] as String? ?? '').trim();
    final rawCity = (profile['city'] as String? ?? '').trim();
    final rawAvatar = (profile['avatar_url'] as String? ??
            profile['avatar'] as String? ??
            '')
        .trim();

    _name = rawName.isNotEmpty ? rawName : 'Pengguna';
    _email = rawEmail.isNotEmpty ? rawEmail : '-';
    _phone = rawPhone.isNotEmpty ? rawPhone : '-';
    _role = rawRole == 'ADMIN' ? 'ADMIN' : 'CUSTOMER';
    _address = rawAddress.isNotEmpty ? rawAddress : '-';
    _city = rawCity.isNotEmpty ? rawCity : '-';
    _avatarUrl = rawAvatar;
    _usingCache = fromCache;
    _loading = false;
    notifyListeners();
  }

  Future<void> logout({http.Client? client}) async {
    final token = await PreferenceService.getAccessToken();
    if (token != null && token.isNotEmpty) {
      try {
        final uri = Uri.parse('$_baseUrl/logout');
        await (client != null
                ? client.post(uri, headers: _headers(token))
                : http.post(uri, headers: _headers(token)))
            .timeout(_timeout);
      } catch (_) {
        // Tetap bersihkan sesi lokal jika request logout gagal/offline.
      }
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_profileCacheKey);
    await AuthService.logout();
  }
}
