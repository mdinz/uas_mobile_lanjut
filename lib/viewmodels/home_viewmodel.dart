import 'package:flutter/foundation.dart';

import '../models/task.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/preference_service.dart';
import '../services/task_service.dart';

enum TaskFilter { all, active, done }

/// ViewModel untuk HomeView: mengelola state daftar task, filter, dan CRUD API.
class HomeViewModel extends ChangeNotifier {
  List<Task> _tasks = [];
  String _userName = 'User';
  String _userRole = 'user';
  int _userId = 1;
  String? _accessToken;
  bool _loading = true;
  bool _reminderDismissed = false;
  TaskFilter _filter = TaskFilter.all;
  String _searchQuery = '';
  int? _selectedUserId;

  List<Task> get tasks => _tasks;
  String get userName => _userName;
  String get userRole => _userRole;
  int get userId => _userId;
  String? get accessToken => _accessToken;
  bool get loading => _loading;
  TaskFilter get filter => _filter;
  String get searchQuery => _searchQuery;
  int? get selectedUserId => _selectedUserId;

  List<int> get availableUserIds {
    final ids = _tasks.map((t) => t.userId).toSet().toList()..sort();
    return ids;
  }

  bool get isAdmin => _userRole.toLowerCase() == 'admin';
  int get totalCount => _tasks.length;
  int get doneCount => _tasks.where((t) => t.isDone).length;
  int get pendingCount => totalCount - doneCount;
  int get overdueCount => _tasks.where((t) => t.isOverdue).length;
  double get progress => totalCount == 0 ? 0.0 : doneCount / totalCount;

  List<Task> get overdueTasks =>
      _tasks.where((t) => t.isOverdue).toList();

  List<Task> get dueTodayTasks {
    final now = DateTime.now();
    return _tasks.where((t) {
      if (t.isDone || t.dueDate == null) return false;
      final d = t.dueDate!;
      return d.year == now.year && d.month == now.month && d.day == now.day;
    }).toList();
  }

  bool get showReminder =>
      !_reminderDismissed &&
      (overdueTasks.isNotEmpty || dueTodayTasks.isNotEmpty);

  void dismissReminder() {
    _reminderDismissed = true;
    notifyListeners();
  }

  List<Task> get visibleTasks {
    final query = _searchQuery.trim().toLowerCase();
    final list = _tasks.where((t) {
      if (isAdmin && _selectedUserId != null && t.userId != _selectedUserId) {
        return false;
      }
      if (query.isNotEmpty &&
          !t.title.toLowerCase().contains(query) &&
          !t.note.toLowerCase().contains(query)) {
        return false;
      }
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

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void setSelectedUserId(int? userId) {
    _selectedUserId = userId;
    notifyListeners();
  }

  Future<String?> init() async {
    _loading = true;
    notifyListeners();

    final cachedUser = await PreferenceService.getCachedUser();
    UserModel? activeUser = cachedUser;
    String? token;

    try {
      token = await PreferenceService.getAccessToken();
      if (token != null && token.isNotEmpty) {
        activeUser = await AuthService.getCurrentUser(token);
      }

      final userId = activeUser?.id ?? 1;
      final isAdmin = activeUser?.isAdmin ?? false;
      final fetched = await TaskService.fetchTodos(
        userId: userId,
        isAdmin: isAdmin,
        accessToken: token,
      );

      _accessToken = token;
      _userId = userId;
      _userRole = activeUser?.role ?? 'user';
      _userName = activeUser?.fullName ?? 'User';
      _tasks = fetched;
      _loading = false;
      notifyListeners();
      return null;
    } catch (_) {
      final userId = activeUser?.id ?? 1;
      final isAdmin = activeUser?.isAdmin ?? false;
      final cached = await TaskService.loadTasks(
        userId: userId,
        isAdmin: isAdmin,
      );
      _accessToken = token;
      _userId = userId;
      _userRole = activeUser?.role ?? 'user';
      _userName = activeUser?.fullName ?? 'User';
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
