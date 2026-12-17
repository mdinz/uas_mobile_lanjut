import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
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

  test('fetchTodos parses DummyJSON response and filters by userId', () async {
    final mockClient = MockClient((request) async {
      expect(request.url.path, '/todos/user/16');
      return http.Response(
        jsonEncode({
          'todos': [
            {'id': 10, 'todo': 'Tugas User 16', 'completed': false, 'userId': 16},
            {'id': 11, 'todo': 'Tugas User 2', 'completed': true, 'userId': 2},
          ],
        }),
        200,
      );
    });

    final tasks = await TaskService.fetchTodos(
      userId: 16,
      isAdmin: false,
      client: mockClient,
    );

    expect(tasks, hasLength(1));
    expect(tasks.single.title, 'Tugas User 16');
    expect(tasks.single.userId, 16);
  });

  test('addTodo, updateTodo, and deleteTodo sync with cache', () async {
    final mockClient = MockClient((request) async {
      if (request.method == 'POST' && request.url.path == '/todos/add') {
        return http.Response(
          jsonEncode({'id': 999, 'todo': 'Baru', 'completed': false, 'userId': 1}),
          201,
        );
      }
      if (request.method == 'PUT' && request.url.path == '/todos/local-1') {
        return http.Response(jsonEncode({'message': 'Not found'}), 404);
      }
      if (request.method == 'DELETE' && request.url.path == '/todos/local-1') {
        return http.Response(jsonEncode({'isDeleted': true}), 200);
      }
      return http.Response('Unexpected', 500);
    });

    const newTask = Task(id: 'local-1', title: 'Baru', note: 'Catatan', userId: 1);
    final created = await TaskService.addTodo(task: newTask, client: mockClient);
    expect(created.id, 'local-1');
    expect(created.note, 'Catatan');

    final updated = await TaskService.updateTodo(
      task: created.copyWith(isDone: true),
      client: mockClient,
    );
    expect(updated.isDone, isTrue);

    await TaskService.deleteTodo(id: 'local-1', client: mockClient);
    final remaining = await TaskService.loadTasks();
    expect(remaining, isEmpty);
  });

  test('fetchTodos throws TaskException on server error', () async {
    final mockClient = MockClient(
      (_) async => http.Response('Internal Server Error', 500),
    );

    expect(
      () => TaskService.fetchTodos(isAdmin: true, client: mockClient),
      throwsA(isA<TaskException>()),
    );
  });
}
