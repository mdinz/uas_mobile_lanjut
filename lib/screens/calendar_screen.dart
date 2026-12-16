import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/task.dart';
import '../services/task_service.dart';
import '../theme/app_theme.dart';
import 'task_form_screen.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({super.key});

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  static const String _tokenKey = 'access_token';

  static const List<String> _months = [
    'Januari',
    'Februari',
    'Maret',
    'April',
    'Mei',
    'Juni',
    'Juli',
    'Agustus',
    'September',
    'Oktober',
    'November',
    'Desember',
  ];
  static const List<String> _weekdays = [
    'Sen',
    'Sel',
    'Rab',
    'Kam',
    'Jum',
    'Sab',
    'Min',
  ];

  List<Task> _tasks = [];
  String? _accessToken;
  int? _userId;
  bool _isAdmin = false;
  bool _loading = true;
  bool _showNoDeadline = false;
  late DateTime _month;
  late DateTime _selected;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _month = DateTime(now.year, now.month);
    _selected = DateTime(now.year, now.month, now.day);
    _init();
  }

  Future<void> _init() async {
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
    if (!mounted) return;
    setState(() {
      _accessToken = token;
      _userId = userId;
      _isAdmin = isAdmin;
      _tasks = tasks;
      _loading = false;
    });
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

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  List<Task> _tasksOn(DateTime day) {
    final list = _tasks
        .where((t) => t.dueDate != null && _sameDay(t.dueDate!, day))
        .toList();
    list.sort((a, b) {
      if (a.isDone != b.isDone) return a.isDone ? 1 : -1;
      return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    });
    return list;
  }

  List<Task> get _tasksWithoutDeadline {
    final list = _tasks.where((t) => t.dueDate == null).toList();
    list.sort((a, b) {
      if (a.isDone != b.isDone) return a.isDone ? 1 : -1;
      return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    });
    return list;
  }

  String _formatDate(DateTime d) {
    return '${d.day} ${_months[d.month - 1]} ${d.year}';
  }

  void _changeMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta);
    });
  }

  void _goToday() {
    final now = DateTime.now();
    setState(() {
      _month = DateTime(now.year, now.month);
      _selected = DateTime(now.year, now.month, now.day);
    });
  }

  Future<void> _toggleDone(Task task) async {
    final toggled = task.copyWith(isDone: !task.isDone);
    final index = _tasks.indexWhere((t) => t.id == task.id);
    if (index < 0) return;

    setState(() {
      _tasks[index] = toggled;
    });

    try {
      await TaskService.updateTodo(task: toggled, accessToken: _accessToken);
      await _persist();
      _showSnack(
        toggled.isDone ? 'Task ditandai selesai' : 'Task dikembalikan ke aktif',
      );
    } catch (_) {
      await _persist();
      _showSnack('Perubahan disimpan ke cache lokal.');
    }
  }

  Future<void> _openTaskForm(Task task) async {
    final result = await Navigator.push<Task>(
      context,
      MaterialPageRoute(
        builder: (_) => TaskFormScreen(
          task: task,
          userId: _userId ?? task.userId,
          isAdmin: _isAdmin,
        ),
      ),
    );

    if (result == null) return;

    try {
      final updated = await TaskService.updateTodo(
        task: result,
        accessToken: _accessToken,
      );
      if (!mounted) return;
      setState(() {
        final index = _tasks.indexWhere((t) => t.id == result.id);
        if (index >= 0) _tasks[index] = updated;
      });
      await _persist();
      _showSnack('Task diperbarui');
    } catch (_) {
      if (!mounted) return;
      setState(() {
        final index = _tasks.indexWhere((t) => t.id == result.id);
        if (index >= 0) _tasks[index] = result;
      });
      await _persist();
      _showSnack('Perubahan disimpan ke cache lokal.');
    }
  }

  // Warna penanda di bawah tanggal: merah = ada yang telat,
  // navy = ada yang masih aktif, tealSlate = semua selesai.
  Color? _markerColor(DateTime day) {
    final list = _tasksOn(day);
    if (list.isEmpty) return null;
    if (list.any((t) => t.isOverdue)) return AppTheme.danger;
    if (list.any((t) => !t.isDone)) return AppTheme.navy;
    return AppTheme.tealSlate;
  }

  @override
  Widget build(BuildContext context) {
    final selectedTasks = _tasksOn(_selected);
    final noDeadlineTasks = _tasksWithoutDeadline;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kalender'),
        actions: [
          IconButton(
            tooltip: 'Muat ulang',
            onPressed: _init,
            icon: const Icon(Icons.refresh_rounded),
          ),
          IconButton(
            tooltip: 'Hari ini',
            onPressed: _goToday,
            icon: const Icon(Icons.today_outlined),
          ),
        ],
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
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
                      children: [
                        _buildCalendarCard(),
                        const SizedBox(height: 20),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                _formatDate(_selected),
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: AppTheme.textPrimary,
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppTheme.softSurface,
                                borderRadius: BorderRadius.circular(6),
                              ),
                              child: Text(
                                '${selectedTasks.length} task',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppTheme.textSecondary,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        if (selectedTasks.isEmpty)
                          _buildEmpty()
                        else
                          ...selectedTasks.map(_buildTaskTile),
                        if (noDeadlineTasks.isNotEmpty) ...[
                          const SizedBox(height: 14),
                          _buildNoDeadlineSection(noDeadlineTasks),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
      ),
    );
  }

  Widget _buildNoDeadlineSection(List<Task> tasks) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => setState(() => _showNoDeadline = !_showNoDeadline),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: AppTheme.cardDecoration,
            child: Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: AppTheme.softSurface,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(
                    Icons.event_busy_outlined,
                    size: 18,
                    color: AppTheme.navy,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    '${tasks.length} task tanpa deadline',
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: AppTheme.textPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Icon(
                  _showNoDeadline
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  color: AppTheme.textSecondary,
                ),
              ],
            ),
          ),
        ),
        if (_showNoDeadline) ...[
          const SizedBox(height: 10),
          ...tasks.map(_buildTaskTile),
        ],
      ],
    );
  }

  Widget _buildCalendarCard() {
    final firstWeekday = DateTime(_month.year, _month.month, 1).weekday;
    final daysInMonth = DateTime(_month.year, _month.month + 1, 0).day;
    final leading = firstWeekday - 1;
    final today = DateTime.now();

    final cells = <Widget>[];

    for (var i = 0; i < leading; i++) {
      cells.add(const SizedBox.shrink());
    }

    for (var d = 1; d <= daysInMonth; d++) {
      final day = DateTime(_month.year, _month.month, d);
      final isSelected = _sameDay(day, _selected);
      final isToday = _sameDay(day, today);
      final marker = _markerColor(day);

      cells.add(
        GestureDetector(
          onTap: () => setState(() => _selected = day),
          child: Container(
            margin: const EdgeInsets.all(3),
            decoration: BoxDecoration(
              color: isSelected ? AppTheme.navy : Colors.transparent,
              borderRadius: BorderRadius.circular(8),
              border: (isToday && !isSelected)
                  ? Border.all(color: AppTheme.navy, width: 1.5)
                  : null,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '$d',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: (isSelected || isToday)
                        ? FontWeight.bold
                        : FontWeight.w500,
                    color: isSelected ? Colors.white : AppTheme.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: marker == null
                        ? Colors.transparent
                        : (isSelected ? Colors.white : marker),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 16),
      decoration: AppTheme.cardDecoration,
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: 'Bulan sebelumnya',
                onPressed: () => _changeMonth(-1),
                icon: const Icon(Icons.chevron_left_rounded),
                color: AppTheme.textPrimary,
              ),
              Expanded(
                child: Text(
                  '${_months[_month.month - 1]} ${_month.year}',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                    color: AppTheme.textPrimary,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Bulan berikutnya',
                onPressed: () => _changeMonth(1),
                icon: const Icon(Icons.chevron_right_rounded),
                color: AppTheme.textPrimary,
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: _weekdays
                .map(
                  (w) => Expanded(
                    child: Center(
                      child: Text(
                        w,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 6),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: cells,
          ),
        ],
      ),
    );
  }

  Widget _buildEmpty() {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 38, horizontal: 20),
      decoration: AppTheme.cardDecoration,
      child: Column(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: AppTheme.softSurface,
              borderRadius: BorderRadius.circular(10),
            ),
            child: const Icon(
              Icons.event_available_outlined,
              size: 28,
              color: AppTheme.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Tidak ada deadline di tanggal ini',
            style: TextStyle(color: AppTheme.textSecondary, fontSize: 13.5),
          ),
        ],
      ),
    );
  }

  Widget _buildTaskTile(Task task) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: AppTheme.cardDecoration,
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => _openTaskForm(task),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              GestureDetector(
                onTap: () => _toggleDone(task),
                child: Container(
                  width: 46,
                  height: 46,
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
                    size: 20,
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
                    if (task.note.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        task.note,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: AppTheme.textSecondary,
                        ),
                      ),
                    ],
                    if (task.isOverdue)
                      const Padding(
                        padding: EdgeInsets.only(top: 2),
                        child: Text(
                          'Terlambat',
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: AppTheme.danger,
                          ),
                        ),
                      ),
                  ],
                ),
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
    );
  }
}
