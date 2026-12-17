import 'package:flutter/foundation.dart';

import '../models/task.dart';
import '../models/user_model.dart';
import '../services/auth_service.dart';
import '../services/preference_service.dart';
import '../services/task_service.dart';

/// ViewModel untuk ProfileView: mengelola data profil user, statistik task, dan logout.
class ProfileViewModel extends ChangeNotifier {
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

    final token = await PreferenceService.getAccessToken();

    if (token != null && token.isNotEmpty) {
      try {
        final user = await AuthService.getCurrentUser(token);
        final tasks = await TaskService.loadTasks(
          userId: user.id,
          isAdmin: user.isAdmin,
        );
        _applyUser(user, tasks: tasks, fromCache: false);
        return null;
      } on AuthException catch (error) {
        if (error.statusCode == 401 || error.statusCode == 403) {
          await AuthService.logout();
          return 'Sesi berakhir, silakan login kembali.';
        }
      } catch (_) {
        // Gagal memanggil API (mis. offline/timeout), lanjut ke fallback cache.
      }
    }

    final cachedUser = await PreferenceService.getCachedUser();
    if (cachedUser != null) {
      final tasks = await TaskService.loadTasks(
        userId: cachedUser.id,
        isAdmin: cachedUser.isAdmin,
      );
      _applyUser(cachedUser, tasks: tasks, fromCache: true);
      return null;
    }

    return 'Silakan login untuk melihat profil.';
  }

  void _applyUser(
    UserModel user, {
    required List<Task> tasks,
    required bool fromCache,
  }) {
    _fullName = user.fullName;
    _username = user.username.isNotEmpty ? user.username : '-';
    _email = user.email.isNotEmpty ? user.email : '-';
    _role = user.isAdmin ? 'ADMIN' : 'USER';
    _imageUrl = user.image;
    _tasks = tasks;
    _usingCache = fromCache;
    _loading = false;
    notifyListeners();
  }

  Future<void> logout() => AuthService.logout();
}
