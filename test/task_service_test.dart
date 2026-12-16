import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:dashboard_mobile/models/task.dart';
import 'package:dashboard_mobile/services/task_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('saving one user task preserves other users tasks', () async {
    const adminTask = Task(id: 'admin-task', title: 'Admin task', userId: 1);
    const userTask = Task(id: 'user-task', title: 'User task', userId: 16);

    await TaskService.saveTasks([adminTask]);
    await TaskService.saveTasks([userTask]);

    final tasks = await TaskService.loadTasks();
    expect(tasks, hasLength(2));
    expect(
      tasks.map((task) => task.id),
      containsAll(['admin-task', 'user-task']),
    );
  });

  test(
    'saving an updated task preserves its assignment and other tasks',
    () async {
      const task = Task(id: 'shared-task', title: 'Before', userId: 16);
      const otherTask = Task(id: 'other-task', title: 'Other', userId: 17);

      await TaskService.saveTasks([task, otherTask]);
      await TaskService.saveTasks([task.copyWith(title: 'After')]);

      final userTasks = await TaskService.loadTasks(userId: 16, isAdmin: false);
      expect(userTasks, hasLength(1));
      expect(userTasks.single.title, 'After');
      expect(userTasks.single.userId, 16);
    },
  );
}
