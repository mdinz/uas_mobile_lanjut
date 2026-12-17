import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/task.dart';
import '../services/task_service.dart';
import '../theme/app_theme.dart';

/// ViewModel untuk CalendarView: mengelola state kalender dan jadwal task.
class CalendarViewModel extends ChangeNotifier {
  static const String _tokenKey = 'access_token';

  List<Task> _tasks = [];
  String? _accessToken;
  int? _userId;
  bool _isAdmin = false;
  bool _loading = true;
  bool _showNoDeadline = false;
  late DateTime _month;
  late DateTime _selected;

  CalendarViewModel() {
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
    _selected = DateTime(now.year, now.month, now.day);
  }

  List<Task> get tasks => _tasks;
  int? get userId => _userId;
  bool get isAdmin => _isAdmin;
  bool get loading => _loading;
  bool get showNoDeadline => _showNoDeadline;
  DateTime get month => _month;
  DateTime get selected => _selected;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_tokenKey);
    int? userId;
    var isAdmin = false;
    if (token != null && token.isNotEmpty) {
      final user = await TaskService.fetchCurrentUser(token);
      if (user != null) {
        userId = (user['id'] as num?)?.toInt();
        isAdmin = (user['role'] as String?)?.toLowerCase() == 'admin';
      }
    }
    final tasks = await TaskService.loadTasks(userId: userId, isAdmin: isAdmin);
    _accessToken = token;
    _userId = userId;
    _isAdmin = isAdmin;
    _tasks = tasks;
    _loading = false;
    notifyListeners();
  }

  bool sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  List<Task> tasksOn(DateTime day) {
    final list = _tasks
        .where((t) => t.dueDate != null && sameDay(t.dueDate!, day))
        .toList();
    list.sort((a, b) {
      if (a.isDone != b.isDone) return a.isDone ? 1 : -1;
      return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    });
    return list;
  }

  List<Task> get tasksWithoutDeadline {
    final list = _tasks.where((t) => t.dueDate == null).toList();
    list.sort((a, b) {
      if (a.isDone != b.isDone) return a.isDone ? 1 : -1;
      return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    });
    return list;
  }

  Color? markerColor(DateTime day) {
    final list = tasksOn(day);
    if (list.isEmpty) return null;
    if (list.any((t) => t.isOverdue)) return AppTheme.danger;
    if (list.any((t) => !t.isDone)) return AppTheme.navy;
    return AppTheme.tealSlate;
  }

  void selectDay(DateTime day) {
    _selected = day;
    notifyListeners();
  }

  void changeMonth(int delta) {
    _month = DateTime(_month.year, _month.month + delta);
    notifyListeners();
  }

  void goToday() {
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
    _selected = DateTime(now.year, now.month, now.day);
    notifyListeners();
  }

  void toggleShowNoDeadline() {
    _showNoDeadline = !_showNoDeadline;
    notifyListeners();
  }

  Future<String> toggleDone(Task task) async {
    final toggled = task.copyWith(isDone: !task.isDone);
    final index = _tasks.indexWhere((t) => t.id == task.id);
    if (index < 0) return '';

    _tasks[index] = toggled;
    notifyListeners();

    try {
      await TaskService.updateTodo(task: toggled, accessToken: _accessToken);
      await TaskService.saveTasks(_tasks);
      return toggled.isDone
          ? 'Task ditandai selesai'
          : 'Task dikembalikan ke aktif';
    } catch (_) {
      await TaskService.saveTasks(_tasks);
      return 'Perubahan disimpan ke cache lokal.';
    }
  }

  Future<String> saveEditedTask(Task result) async {
    try {
      final updated = await TaskService.updateTodo(
        task: result,
        accessToken: _accessToken,
      );
      final index = _tasks.indexWhere((t) => t.id == result.id);
      if (index >= 0) _tasks[index] = updated;
      await TaskService.saveTasks(_tasks);
      notifyListeners();
      return 'Task diperbarui';
    } catch (_) {
      final index = _tasks.indexWhere((t) => t.id == result.id);
      if (index >= 0) _tasks[index] = result;
      await TaskService.saveTasks(_tasks);
      notifyListeners();
      return 'Perubahan disimpan ke cache lokal.';
    }
  }
}
