import 'package:flutter/foundation.dart';

import '../models/task.dart';
import '../services/auth_service.dart';
import '../services/task_service.dart';

enum TaskFilter { all, active, done }

/// ViewModel untuk HomeView: mengelola state daftar task, filter, dan CRUD API.
class HomeViewModel extends ChangeNotifier {
  List<Task> _tasks = [];
  String _userName = '';
  String _userRole = 'user';
  int _userId = 1;
  String? _accessToken;
  bool _loading = true;
  TaskFilter _filter = TaskFilter.all;

  List<Task> get tasks => _tasks;
  String get userName => _userName;
  String get userRole => _userRole;
  int get userId => _userId;
  String? get accessToken => _accessToken;
  bool get loading => _loading;
  TaskFilter get filter => _filter;

  bool get isAdmin => _userRole.toLowerCase() == 'admin';
  int get totalCount => _tasks.length;
  int get doneCount => _tasks.where((t) => t.isDone).length;
  int get pendingCount => totalCount - doneCount;
  int get overdueCount => _tasks.where((t) => t.isOverdue).length;
  double get progress => totalCount == 0 ? 0.0 : doneCount / totalCount;

  List<Task> get visibleTasks {
    final list = _tasks.where((t) {
      switch (_filter) {
        case TaskFilter.all:
          return true;
        case TaskFilter.active:
          return !t.isDone;
        case TaskFilter.done:
          return t.isDone;
      }
    }).toList();

    list.sort((a, b) {
      if (a.isDone != b.isDone) return a.isDone ? 1 : -1;
      if (a.dueDate == null && b.dueDate == null) return 0;
      if (a.dueDate == null) return 1;
      if (b.dueDate == null) return -1;
      return a.dueDate!.compareTo(b.dueDate!);
    });
    return list;
  }

  void setFilter(TaskFilter filter) {
    _filter = filter;
    notifyListeners();
  }

  Future<String?> init() async {
    _loading = true;
    notifyListeners();

    String name = 'User';
    String role = 'user';
    int userId = 1;
    String? token;

    try {
      token = await TaskService.getAccessToken();
      if (token != null && token.isNotEmpty) {
        final me = await TaskService.fetchCurrentUser(token);
        if (me != null) {
          userId = (me['id'] as num?)?.toInt() ?? 1;
          role = (me['role'] as String?) ?? 'user';
          final first = (me['firstName'] as String?) ?? '';
          final last = (me['lastName'] as String?) ?? '';
          final fullName = '$first $last'.trim();
          name = fullName.isNotEmpty
              ? fullName
              : ((me['username'] as String?) ?? 'User');
        }
      } else {
        name = (await AuthService.getUserName()) ?? 'User';
      }

      final fetched = await TaskService.fetchTodos(
        userId: userId,
        isAdmin: role.toLowerCase() == 'admin',
        accessToken: token,
      );

      _accessToken = token;
      _userId = userId;
      _userRole = role;
      _userName = name;
      _tasks = fetched;
      _loading = false;
      notifyListeners();
      return null;
    } catch (_) {
      final cached = await TaskService.loadTasks(
        userId: userId,
        isAdmin: role.toLowerCase() == 'admin',
      );
      _accessToken = token;
      _userId = userId;
      _userRole = role;
      _userName = name;
      _tasks = cached;
      _loading = false;
      notifyListeners();
      return 'Gagal memuat API, menampilkan cache lokal.';
    }
  }

  Future<String> saveTask({required Task result, required bool isEdit}) async {
    if (!isEdit) {
      final created = await TaskService.addTodo(
        task: result,
        accessToken: _accessToken,
      );
      _tasks.insert(0, created);
      await TaskService.saveTasks(_tasks);
      notifyListeners();
      return 'Task ditambahkan dan tersimpan bersama';
    } else {
      final updated = await TaskService.updateTodo(
        task: result,
        accessToken: _accessToken,
      );
      final index = _tasks.indexWhere((t) => t.id == result.id);
      if (index >= 0) _tasks[index] = updated;
      await TaskService.saveTasks(_tasks);
      notifyListeners();
      return 'Todo diperbarui';
    }
  }

  Future<bool> toggleDone(Task task) async {
    final toggled = task.copyWith(isDone: !task.isDone);
    final index = _tasks.indexWhere((t) => t.id == task.id);
    if (index >= 0) {
      _tasks[index] = toggled;
      notifyListeners();
    }

    try {
      await TaskService.updateTodo(task: toggled, accessToken: _accessToken);
      await TaskService.saveTasks(_tasks);
      return true;
    } catch (_) {
      if (index >= 0) {
        _tasks[index] = task;
        notifyListeners();
      }
      return false;
    }
  }

  Future<bool> deleteTask(Task task) async {
    final removedIndex = _tasks.indexWhere((t) => t.id == task.id);
    _tasks.removeWhere((t) => t.id == task.id);
    notifyListeners();

    try {
      await TaskService.deleteTodo(id: task.id, accessToken: _accessToken);
      await TaskService.saveTasks(_tasks);
      return true;
    } catch (_) {
      if (removedIndex >= 0) {
        _tasks.insert(removedIndex, task);
        notifyListeners();
      }
      return false;
    }
  }
}
