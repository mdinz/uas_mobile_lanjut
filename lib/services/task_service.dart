import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../models/task.dart';

/// Service untuk mengelola CRUD Todos ke DummyJSON API dan cache lokal.
class TaskService {
  static const String baseUrl = 'https://dummyjson.com';
  static const String _cacheKey = 'tasks';
  static const String _deletedTaskIdsKey = 'deleted_task_ids';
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
  static Future<Map<String, dynamic>?> fetchCurrentUser(
    String accessToken,
  ) async {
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
    final remoteTasks = rawList
        .map((e) => Task.fromJson(e as Map<String, dynamic>))
        .toList();
    final tasks = await _mergeRemoteTasks(remoteTasks);

    if (isAdmin || userId == null) return tasks;
    return tasks.where((task) => task.userId == userId).toList();
  }

  /// POST (Create): Tambah todo baru ke DummyJSON (`/todos/add`).
  static Future<Task> addTodo({required Task task, String? accessToken}) async {
    final response = await http.post(
      Uri.parse('$baseUrl/todos/add'),
      headers: _headers(accessToken: accessToken),
      body: jsonEncode(task.toDummyJson()),
    );

    if (response.statusCode != 200 && response.statusCode != 201) {
      throw Exception('Gagal menambah todo (${response.statusCode})');
    }

    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final created = Task.fromJson(data).copyWith(
      id: task.id,
      title: task.title,
      note: task.note,
      dueDate: task.dueDate,
      isDone: task.isDone,
      userId: task.userId,
    );
    await saveTasks([created]);
    return created;
  }

  /// PUT (Update): Perbarui todo di DummyJSON (`/todos/{id}`).
  static Future<Task> updateTodo({
    required Task task,
    String? accessToken,
  }) async {
    final response = await http.put(
      Uri.parse('$baseUrl/todos/${task.id}'),
      headers: _headers(accessToken: accessToken),
      body: jsonEncode({'todo': task.title, 'completed': task.isDone}),
    );

    late final Task updated;
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      updated = Task.fromJson(data).copyWith(
        id: task.id,
        title: task.title,
        note: task.note,
        dueDate: task.dueDate,
        isDone: task.isDone,
        userId: task.userId,
      );
    } else if (response.statusCode == 404) {
      updated = task;
    } else {
      throw Exception('Gagal memperbarui todo (${response.statusCode})');
    }

    await saveTasks([updated]);
    return updated;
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
    await _deleteTaskFromCache(id);
  }

  /// Load shared local tasks, optionally limited to one user's assignments.
  static Future<List<Task>> loadTasks({
    int? userId,
    bool isAdmin = true,
  }) async {
    final prefs = await SharedPreferences.getInstance();
    final tasks = _readCachedTasks(prefs);
    if (isAdmin) return tasks;
    if (userId == null) return [];
    return tasks.where((task) => task.userId == userId).toList();
  }

  /// Merge changes into the shared cache without replacing other users' tasks.
  static Future<void> saveTasks(List<Task> tasks) async {
    final prefs = await SharedPreferences.getInstance();
    final deletedIds =
        (prefs.getStringList(_deletedTaskIdsKey) ?? const <String>[]).toSet();
    final merged = {
      for (final task in _readCachedTasks(prefs))
        if (!deletedIds.contains(task.id)) task.id: task,
    };

    for (final task in tasks) {
      if (!deletedIds.contains(task.id)) {
        merged[task.id] = task;
      }
    }

    await _writeCachedTasks(prefs, merged.values.toList());
  }

  static Future<List<Task>> _mergeRemoteTasks(List<Task> remoteTasks) async {
    final prefs = await SharedPreferences.getInstance();
    final deletedIds =
        (prefs.getStringList(_deletedTaskIdsKey) ?? const <String>[]).toSet();
    final merged = <String, Task>{};

    for (final task in remoteTasks) {
      if (!deletedIds.contains(task.id)) {
        merged[task.id] = task;
      }
    }
    for (final task in _readCachedTasks(prefs)) {
      if (!deletedIds.contains(task.id)) {
        merged[task.id] = task;
      }
    }

    final tasks = merged.values.toList();
    await _writeCachedTasks(prefs, tasks);
    return tasks;
  }

  static Future<void> _deleteTaskFromCache(String id) async {
    final prefs = await SharedPreferences.getInstance();
    final deletedIds =
        (prefs.getStringList(_deletedTaskIdsKey) ?? const <String>[]).toSet()
          ..add(id);
    await prefs.setStringList(_deletedTaskIdsKey, deletedIds.toList());

    final tasks = _readCachedTasks(prefs)..removeWhere((task) => task.id == id);
    await _writeCachedTasks(prefs, tasks);
  }

  static List<Task> _readCachedTasks(SharedPreferences prefs) {
    final raw = prefs.getString(_cacheKey);
    if (raw == null || raw.isEmpty) return [];

    final decoded = jsonDecode(raw);
    if (decoded is! List<dynamic>) {
      throw const FormatException('Cache tasks harus berupa daftar.');
    }

    return decoded.map((item) {
      if (item is! Map<String, dynamic>) {
        throw const FormatException('Data task di cache tidak valid.');
      }
      return Task.fromJson(item);
    }).toList();
  }

  static Future<void> _writeCachedTasks(
    SharedPreferences prefs,
    List<Task> tasks,
  ) async {
    await prefs.setString(
      _cacheKey,
      jsonEncode(tasks.map((task) => task.toJson()).toList()),
    );
  }
}
