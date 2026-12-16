import 'package:flutter/material.dart';

import '../models/task.dart';
import '../services/auth_service.dart';
import '../services/task_service.dart';
import '../theme/app_theme.dart';
import '../widgets/task_stats_row.dart';
import 'task_form_screen.dart';

enum TaskFilter { all, active, done }

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  List<Task> _tasks = [];
  String _userName = '';
  String _userRole = 'user';
  int _userId = 1;
  String? _accessToken;
  bool _loading = true;
  TaskFilter _filter = TaskFilter.all;

  bool get _isAdmin => _userRole.toLowerCase() == 'admin';

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    setState(() => _loading = true);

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

      final tasks = await TaskService.fetchTodos(
        userId: userId,
        isAdmin: role.toLowerCase() == 'admin',
        accessToken: token,
      );

      if (!mounted) return;
      setState(() {
        _accessToken = token;
        _userId = userId;
        _userRole = role;
        _userName = name;
        _tasks = tasks;
        _loading = false;
      });
    } catch (e) {
      final cached = await TaskService.loadTasks(
        userId: userId,
        isAdmin: role.toLowerCase() == 'admin',
      );
      if (!mounted) return;
      setState(() {
        _accessToken = token;
        _userId = userId;
        _userRole = role;
        _userName = name;
        _tasks = cached;
        _loading = false;
      });
      _showSnack('Gagal memuat API, menampilkan cache lokal.');
    }
  }

  Future<void> _persist() => TaskService.saveTasks(_tasks);

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppTheme.danger : AppTheme.snackDark,
      ),
    );
  }

  List<Task> get _visibleTasks {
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

  String _formatDate(DateTime d) {
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'Mei',
      'Jun',
      'Jul',
      'Agu',
      'Sep',
      'Okt',
      'Nov',
      'Des',
    ];
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 11) return 'Selamat pagi';
    if (h < 15) return 'Selamat siang';
    if (h < 18) return 'Selamat sore';
    return 'Selamat malam';
  }

  // ---------- Actions ----------

  Future<void> _openPage(String route) async {
    await Navigator.pushNamed(context, route);
    if (!mounted) return;
    await _init();
  }

  Future<void> _openTaskForm({Task? task}) async {
    final result = await Navigator.push<Task>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            TaskFormScreen(task: task, userId: _userId, isAdmin: _isAdmin),
      ),
    );

    if (result == null) return;

    try {
      if (task == null) {
        final created = await TaskService.addTodo(
          task: result,
          accessToken: _accessToken,
        );
        if (!mounted) return;
        setState(() => _tasks.insert(0, created));
        _showSnack('Task ditambahkan dan tersimpan bersama');
      } else {
        final updated = await TaskService.updateTodo(
          task: result,
          accessToken: _accessToken,
        );
        if (!mounted) return;
        setState(() {
          final index = _tasks.indexWhere((t) => t.id == result.id);
          if (index >= 0) _tasks[index] = updated;
        });
        _showSnack('Todo diperbarui');
      }
      await _persist();
    } catch (e) {
      _showSnack('Gagal menyimpan ke API: $e', isError: true);
    }
  }

  Future<void> _toggleDone(Task task) async {
    final toggled = task.copyWith(isDone: !task.isDone);
    setState(() {
      final index = _tasks.indexWhere((t) => t.id == task.id);
      if (index >= 0) _tasks[index] = toggled;
    });

    try {
      await TaskService.updateTodo(task: toggled, accessToken: _accessToken);
      await _persist();
      _showSnack(
        toggled.isDone ? 'Task ditandai selesai' : 'Task dikembalikan ke aktif',
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        final index = _tasks.indexWhere((t) => t.id == task.id);
        if (index >= 0) _tasks[index] = task;
      });
      _showSnack('Gagal memperbarui status todo', isError: true);
    }
  }

  Future<bool> _confirmDelete(Task task) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text(
          'Hapus task?',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
        ),
        content: Text(
          'Task "${task.title}" akan dihapus permanen.',
          style: const TextStyle(color: AppTheme.textSecondary, fontSize: 13.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text(
              'Batal',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Hapus',
              style: TextStyle(
                color: AppTheme.danger,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  Future<void> _deleteTask(Task task) async {
    final removedIndex = _tasks.indexWhere((t) => t.id == task.id);
    setState(() {
      _tasks.removeWhere((t) => t.id == task.id);
    });

    try {
      await TaskService.deleteTodo(id: task.id, accessToken: _accessToken);
      await _persist();
      _showSnack('Task dihapus');
    } catch (e) {
      if (!mounted) return;
      setState(() {
        if (removedIndex >= 0) _tasks.insert(removedIndex, task);
      });
      _showSnack('Gagal menghapus todo dari API', isError: true);
    }
  }

  // ---------- UI ----------

  @override
  Widget build(BuildContext context) {
    final total = _tasks.length;
    final done = _tasks.where((t) => t.isDone).length;
    final pending = total - done;
    final overdue = _tasks.where((t) => t.isOverdue).length;
    final progress = total == 0 ? 0.0 : done / total;
    final visible = _visibleTasks;

    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leadingWidth: 56,
        leading: Padding(
          padding: const EdgeInsets.only(left: 12),
          child: Center(
            child: InkWell(
              borderRadius: BorderRadius.circular(8),
              onTap: () => _openPage('/profile'),
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(8),
                ),
                alignment: Alignment.center,
                child: Text(
                  _userName.isEmpty ? '?' : _userName[0].toUpperCase(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
          ),
        ),
        title: const Text('TaskMate'),
        actions: [
          IconButton(
            tooltip: 'Muat Ulang',
            onPressed: _init,
            icon: const Icon(Icons.refresh_rounded),
          ),
          IconButton(
            tooltip: 'Kalender',
            onPressed: () => _openPage('/calendar'),
            icon: const Icon(Icons.calendar_month_outlined),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openTaskForm(),
        backgroundColor: AppTheme.navy,
        foregroundColor: Colors.white,
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        icon: const Icon(Icons.add, size: 20),
        label: const Text(
          'Task Baru',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
      ),
      body: SafeArea(
        child: _loading
            ? const Center(
                child: CircularProgressIndicator(color: AppTheme.navy),
              )
            : Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: RefreshIndicator(
                    onRefresh: _init,
                    color: AppTheme.navy,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                      children: [
                        _buildSummaryCard(progress, done, total),
                        const SizedBox(height: 12),
                        TaskStatsRow(
                          total: total,
                          active: pending,
                          done: done,
                          overdue: overdue,
                        ),
                        const SizedBox(height: 20),
                        _buildFilterHeader(),
                        const SizedBox(height: 12),
                        if (visible.isEmpty)
                          _buildEmpty()
                        else
                          ...visible.map(_buildTaskTile),
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildSummaryCard(double progress, int done, int total) {
    final pct = (progress * 100).round();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: AppTheme.cardDecoration,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: () => _openPage('/profile'),
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: AppTheme.softSurface,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    _userName.isEmpty ? '?' : _userName[0].toUpperCase(),
                    style: const TextStyle(
                      color: AppTheme.navy,
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _greeting(),
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      _userName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppTheme.textPrimary,
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: _isAdmin ? AppTheme.navy : AppTheme.tealSlate,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  _isAdmin ? 'ADMIN' : 'USER',
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Divider(height: 1, color: AppTheme.border),
          const SizedBox(height: 12),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _isAdmin ? 'Progress Semua Todos' : 'Progress Tugas',
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                total == 0 ? '0%' : '$done/$total ($pct%)',
                style: const TextStyle(
                  color: AppTheme.navy,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 7,
              backgroundColor: AppTheme.softSurface,
              valueColor: const AlwaysStoppedAnimation(AppTheme.navy),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterHeader() {
    Widget chip(String label, TaskFilter f) {
      final selected = _filter == f;
      return Padding(
        padding: const EdgeInsets.only(left: 6),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => setState(() => _filter = f),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: selected ? AppTheme.navy : AppTheme.surface,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: selected ? AppTheme.navy : AppTheme.border,
              ),
            ),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: selected ? Colors.white : AppTheme.textPrimary,
              ),
            ),
          ),
        ),
      );
    }

    return Row(
      children: [
        const Text(
          'All Tasks',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.bold,
            color: AppTheme.textPrimary,
          ),
        ),
        const Spacer(),
        chip('Semua', TaskFilter.all),
        chip('Aktif', TaskFilter.active),
        chip('Selesai', TaskFilter.done),
      ],
    );
  }

  Widget _buildEmpty() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 44, horizontal: 20),
      decoration: AppTheme.cardDecoration,
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppTheme.softSurface,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.inbox_outlined,
              size: 30,
              color: AppTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Belum ada task di sini',
            style: TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTaskTile(Task task) {
    final hasExtra = task.note.isNotEmpty || task.dueDate != null || _isAdmin;

    return Dismissible(
      key: ValueKey(task.id),
      direction: DismissDirection.endToStart,
      confirmDismiss: (_) => _confirmDelete(task),
      onDismissed: (_) => _deleteTask(task),
      background: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.only(right: 20),
        alignment: Alignment.centerRight,
        decoration: BoxDecoration(
          color: AppTheme.danger,
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Icon(Icons.delete_outline, color: Colors.white),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        decoration: AppTheme.cardDecoration,
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => _openTaskForm(task: task),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => _toggleDone(task),
                  child: Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: task.isDone
                          ? AppTheme.tealSlate
                          : AppTheme.softSurface,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      task.isDone
                          ? Icons.check_rounded
                          : Icons.assignment_outlined,
                      color: task.isDone ? Colors.white : AppTheme.navy,
                      size: 22,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        task.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: task.isDone
                              ? AppTheme.textSecondary
                              : AppTheme.textPrimary,
                          decoration: task.isDone
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                      if (hasExtra) ...[
                        const SizedBox(height: 3),
                        if (_isAdmin)
                          Text(
                            'User #${task.userId}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.navy,
                            ),
                          ),
                        if (task.note.isNotEmpty)
                          Text(
                            task.note,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        if (task.dueDate != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.event_outlined,
                                  size: 13,
                                  color: task.isOverdue
                                      ? AppTheme.danger
                                      : AppTheme.textSecondary,
                                ),
                                const SizedBox(width: 4),
                                Text(
                                  _formatDate(task.dueDate!) +
                                      (task.isOverdue ? ' • Terlambat' : ''),
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: task.isOverdue
                                        ? AppTheme.danger
                                        : AppTheme.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                      ] else ...[
                        const SizedBox(height: 2),
                        Text(
                          task.isDone ? 'Completed' : 'Tap to view detail',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Hapus',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(
                    Icons.delete_outline,
                    size: 19,
                    color: AppTheme.textMuted,
                  ),
                  onPressed: () async {
                    if (await _confirmDelete(task)) _deleteTask(task);
                  },
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppTheme.textSecondary,
                  size: 20,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
