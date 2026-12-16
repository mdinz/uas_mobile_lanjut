import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/task.dart';

/// Service untuk mengelola CRUD Todos ke DummyJSON API dan cache lokal.
class TaskService {
  static const String baseUrl = 'https://dummyjson.com';
  static const String _cacheKey = 'tasks';
  static const String _accessTokenKey = 'access_token';

  static Map<String, String> _headers({String? accessToken}) {
    final headers = <String, String>{'Content-Type': 'application/json'};
    if (accessToken != null && accessToken.isNotEmpty) {
      headers['Authorization'] = 'Bearer $accessToken';
    }
    return headers;
  }

  /// Ambil access token dari SharedPreferences (sesuai pola PreferenceService).
  static Future<String?> getAccessToken() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_accessTokenKey);
  }

  /// Ambil data user yang sedang login (termasuk id & role) dari `/auth/me`.
  static Future<Map<String, dynamic>?> fetchCurrentUser(String accessToken) async {
    final response = await http.get(
      Uri.parse('$baseUrl/auth/me'),
      headers: _headers(accessToken: accessToken),
    );
    if (response.statusCode == 200) {
      return jsonDecode(response.body) as Map<String, dynamic>;
    }
    return null;
  }

  /// GET (Read): Ambil daftar todos dari DummyJSON.
  /// Admin melihat semua todos (`/todos`), sedangkan User hanya miliknya (`/todos/user/{id}`).
  static Future<List<Task>> fetchTodos({
    int? userId,
    bool isAdmin = false,
    String? accessToken,
  }) async {
    final endpoint = (!isAdmin && userId != null)
        ? '$baseUrl/todos/user/$userId'
        : '$baseUrl/todos?limit=30';

    final response = await http.get(
      Uri.parse(endpoint),
      headers: _headers(accessToken: accessToken),
    );

    if (response.statusCode != 200) {
      throw Exception('Gagal mengambil todos (${response.statusCode})');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final rawList = (data['todos'] as List<dynamic>? ?? []);
    final tasks = rawList
        .map((e) => Task.fromJson(e as Map<String, dynamic>))
        .toList();

    await saveTasks(tasks);
    return tasks;
  }

  /// POST (Create): Tambah todo baru ke DummyJSON (`/todos/add`).
  static Future<Task> addTodo({
    required Task task,
    String? accessToken,
  }) async {
    final response = await http.post(
      Uri.parse('$baseUrl/todos/add'),
      headers: _headers(accessToken: accessToken),
      body: jsonEncode(task.toDummyJson()),
    );

    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception('Gagal menambah todo (${response.statusCode})');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    return Task.fromJson(data).copyWith(
      note: task.note,
      dueDate: task.dueDate,
    );
  }

  /// PUT (Update): Perbarui todo di DummyJSON (`/todos/{id}`).
  static Future<Task> updateTodo({
    required Task task,
    String? accessToken,
  }) async {
    final response = await http.put(
      Uri.parse('$baseUrl/todos/${task.id}'),
      headers: _headers(accessToken: accessToken),
      body: jsonEncode({
        'todo': task.title,
        'completed': task.isDone,
      }),
    );

    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      return Task.fromJson(data).copyWith(
        note: task.note,
        dueDate: task.dueDate,
      );
    }

    // Todo baru hasil POST /todos/add tidak disimpan permanen oleh server DummyJSON,
    // sehingga PUT ke ID tersebut mengembalikan 404; tetap pertahankan perubahan di state lokal.
    if (response.statusCode == 404) {
      return task;
    }

    throw Exception('Gagal memperbarui todo (${response.statusCode})');
  }

  /// DELETE (Delete): Hapus todo di DummyJSON (`/todos/{id}`).
  static Future<void> deleteTodo({
    required String id,
    String? accessToken,
  }) async {
    final response = await http.delete(
      Uri.parse('$baseUrl/todos/$id'),
      headers: _headers(accessToken: accessToken),
    );

    if (response.statusCode != 200 && response.statusCode != 404) {
      throw Exception('Gagal menghapus todo (${response.statusCode})');
    }
  }

  /// Load cache lokal (digunakan juga oleh ProfileScreen & CalendarScreen).
  static Future<List<Task>> loadTasks() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_cacheKey);
    if (raw == null || raw.isEmpty) return [];
    try {
      final list = jsonDecode(raw) as List<dynamic>;
      return list
          .map((e) => Task.fromJson(e as Map<String, dynamic>))
          .toList();
    } catch (_) {
      return [];
    }
  }

  /// Simpan cache lokal ke SharedPreferences.
  static Future<void> saveTasks(List<Task> tasks) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _cacheKey,
      jsonEncode(tasks.map((t) => t.toJson()).toList()),
    );
  }
}
