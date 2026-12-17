import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:dashboard_mobile/models/task.dart';
import 'package:dashboard_mobile/models/user_model.dart';
import 'package:dashboard_mobile/services/preference_service.dart';
import 'package:dashboard_mobile/services/task_service.dart';
import 'package:dashboard_mobile/utils/date_formatter.dart';
import 'package:dashboard_mobile/viewmodels/home_viewmodel.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('HomeViewModel filter, reminder, and cached user filtering work', () async {
    final now = DateTime.now();
    const cachedUser = UserModel(
      id: 16,
      username: 'averyp',
      firstName: 'Avery',
      lastName: 'Perez',
      email: 'avery@example.com',
      image: '',
      role: 'user',
    );
    await PreferenceService.saveCachedUser(cachedUser);

    await TaskService.saveTasks([
      Task(
        id: '1',
        title: 'Tugas Telat',
        userId: 16,
        dueDate: now.subtract(const Duration(hours: 2)),
      ),
      Task(
        id: '2',
        title: 'Tugas Selesai',
        userId: 16,
        isDone: true,
        dueDate: now.add(const Duration(days: 1)),
      ),
      const Task(
        id: '3',
        title: 'Tugas Admin',
        userId: 1,
      ),
    ]);

    final prefs = await SharedPreferences.getInstance();
    final decoded = jsonDecode(prefs.getString('cached_user_profile')!)
        as Map<String, dynamic>;
    expect(decoded['id'], 16);

    final loaded = await TaskService.loadTasks(userId: 16, isAdmin: false);
    expect(loaded, hasLength(2));
    expect(loaded.where((t) => t.isOverdue), hasLength(1));
    expect(loaded.where((t) => t.isDone), hasLength(1));

    final vm = HomeViewModel();
    vm.setFilter(TaskFilter.active);
    expect(vm.filter, TaskFilter.active);
    vm.setSearchQuery('telat');
    expect(vm.searchQuery, 'telat');
    vm.setSelectedUserId(16);
    expect(vm.selectedUserId, 16);
    vm.dismissReminder();
    expect(vm.showReminder, isFalse);
  });

  test('DateFormatter formats dates and times consistently', () {
    final dt = DateTime(2026, 12, 17, 9, 5);
    expect(DateFormatter.formatTime(dt), '09:05');
    expect(DateFormatter.formatNumericDate(dt), '17/12/2026');
    expect(DateFormatter.formatNumericDateTime(dt), '17/12/2026 • 09:05');
    expect(DateFormatter.formatShortDateTime(dt), '17 Des 2026 • 09:05');
    expect(DateFormatter.formatFullDate(dt), '17 Desember 2026');
    expect(DateFormatter.formatMonthYear(dt), 'Desember 2026');
  });
}
