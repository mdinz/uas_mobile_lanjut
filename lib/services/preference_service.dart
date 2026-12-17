import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/user_model.dart';

class PreferenceService {
  static const String _accessTokenKey = 'access_token';
  static const String _profileCacheKey = 'cached_user_profile';

  static Future<void> saveAccessToken(String accessToken) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_accessTokenKey, accessToken);
  }

  static Future<String?> getAccessToken() async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getString(_accessTokenKey);
  }

  static Future<void> removeAccessToken() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_accessTokenKey);
  }

  static Future<void> saveCachedUser(UserModel user) async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.setString(_profileCacheKey, jsonEncode(user.toJson()));
  }

  static Future<UserModel?> getCachedUser() async {
    final preferences = await SharedPreferences.getInstance();
    final raw = preferences.getString(_profileCacheKey);
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return UserModel.fromJson(decoded);
      }
    } catch (_) {
      // Abaikan cache yang rusak.
    }
    return null;
  }

  static Future<void> removeCachedUser() async {
    final preferences = await SharedPreferences.getInstance();
    await preferences.remove(_profileCacheKey);
  }
}
