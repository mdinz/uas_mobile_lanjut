import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/task.dart';
import '../services/auth_service.dart';
import '../services/task_service.dart';

/// ViewModel untuk ProfileView: mengelola data profil user, statistik task, dan logout.
class ProfileViewModel extends ChangeNotifier {
  static const String _tokenKey = 'access_token';
  static const String _profileCacheKey = 'cached_user_profile';
  static const String _authMeUrl = 'https://dummyjson.com/auth/me';

  String _fullName = 'User';
  String _username = '-';
  String _email = '-';
  String _role = 'USER';
  String _imageUrl = '';
  List<Task> _tasks = [];
  bool _loading = true;
  bool _usingCache = false;

  String get fullName => _fullName;
  String get username => _username;
  String get email => _email;
  String get role => _role;
  String get imageUrl => _imageUrl;
  List<Task> get tasks => _tasks;
  bool get loading => _loading;
  bool get usingCache => _usingCache;

  bool get isAdmin => _role.toUpperCase() == 'ADMIN';
  int get totalCount => _tasks.length;
  int get doneCount => _tasks.where((t) => t.isDone).length;
  int get activeCount => totalCount - doneCount;
  int get overdueCount => _tasks.where((t) => t.isOverdue).length;
  double get progress => totalCount == 0 ? 0.0 : doneCount / totalCount;

  /// Mengembalikan pesan redirect ke login jika sesi tidak valid/kosong, atau null jika berhasil.
  Future<String?> init() async {
    _loading = true;
    notifyListeners();

    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_tokenKey);
    final tasks = await TaskService.loadTasks();

    if (token != null && token.isNotEmpty) {
      try {
        final response = await http
            .get(
              Uri.parse(_authMeUrl),
              headers: {
                'Authorization': 'Bearer $token',
                'Content-Type': 'application/json',
              },
            )
            .timeout(const Duration(seconds: 10));

        if (response.statusCode == 200) {
          final data = jsonDecode(response.body) as Map<String, dynamic>;
          await prefs.setString(_profileCacheKey, jsonEncode(data));
          _applyProfileData(
            data,
            tasks: _tasksForUser(data, tasks),
            fromCache: false,
          );
          return null;
        }

        if (response.statusCode == 401 || response.statusCode == 403) {
          await prefs.remove(_tokenKey);
          await prefs.remove(_profileCacheKey);
          return 'Sesi berakhir, silakan login kembali.';
        }
      } catch (_) {
        // Gagal memanggil API, lanjut ke fallback cache.
      }
    }

    final loadedFromCache = await _loadFromCache(prefs, tasks);
    if (!loadedFromCache) {
      return 'Silakan login untuk melihat profil.';
    }
    return null;
  }

  Future<bool> _loadFromCache(SharedPreferences prefs, List<Task> tasks) async {
    final rawCache = prefs.getString(_profileCacheKey);
    if (rawCache != null && rawCache.isNotEmpty) {
      try {
        final data = jsonDecode(rawCache) as Map<String, dynamic>;
        _applyProfileData(
          data,
          tasks: _tasksForUser(data, tasks),
          fromCache: true,
        );
        return true;
      } catch (_) {
        // Abaikan cache yang rusak.
      }
    }

    final isLoggedIn = prefs.getBool('isLoggedIn') ?? false;
    final cachedName = await AuthService.getUserName();
    final cachedEmail = await AuthService.getUserEmail();

    if (isLoggedIn ||
        (cachedName != null && cachedName.trim().isNotEmpty) ||
        (cachedEmail != null && cachedEmail.trim().isNotEmpty)) {
      _fullName = (cachedName != null && cachedName.trim().isNotEmpty)
          ? cachedName.trim()
          : 'User';
      _username = '-';
      _email = (cachedEmail != null && cachedEmail.trim().isNotEmpty)
          ? cachedEmail.trim()
          : '-';
      _role = 'USER';
      _imageUrl = '';
      _tasks = tasks;
      _usingCache = true;
      _loading = false;
      notifyListeners();
      return true;
    }

    return false;
  }

  List<Task> _tasksForUser(Map<String, dynamic> profile, List<Task> tasks) {
    final userId = (profile['id'] as num?)?.toInt();
    final isAdmin = (profile['role'] as String?)?.toLowerCase() == 'admin';
    if (isAdmin) return tasks;
    if (userId == null) return [];
    return tasks.where((task) => task.userId == userId).toList();
  }

  void _applyProfileData(
    Map<String, dynamic> data, {
    required List<Task> tasks,
    required bool fromCache,
  }) {
    final first = (data['firstName'] as String? ?? '').trim();
    final last = (data['lastName'] as String? ?? '').trim();
    final combinedName = '$first $last'.trim();
    final username = (data['username'] as String? ?? '').trim();
    final email = (data['email'] as String? ?? '').trim();
    final rawRole = (data['role'] as String? ?? 'user').trim().toUpperCase();
    final image = (data['image'] as String? ?? '').trim();

    _fullName = combinedName.isNotEmpty
        ? combinedName
        : (username.isNotEmpty ? username : 'User');
    _username = username.isNotEmpty ? username : '-';
    _email = email.isNotEmpty ? email : '-';
    _role = rawRole == 'ADMIN' ? 'ADMIN' : 'USER';
    _imageUrl = image;
    _tasks = tasks;
    _usingCache = fromCache;
    _loading = false;
    notifyListeners();
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    await prefs.remove(_profileCacheKey);
    await AuthService.logout();
  }
}
