import 'package:flutter/material.dart';

import '../models/task.dart';
import '../theme/app_theme.dart';
import '../viewmodels/calendar_viewmodel.dart';
import 'task_form_view.dart';

class CalendarView extends StatefulWidget {
  const CalendarView({super.key});

  @override
  State<CalendarView> createState() => _CalendarViewState();
}

class _CalendarViewState extends State<CalendarView> {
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

  final CalendarViewModel _viewModel = CalendarViewModel();

  @override
  void initState() {
    super.initState();
    _viewModel.init();
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted || message.isEmpty) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppTheme.danger : AppTheme.snackDark,
      ),
    );
  }

  String _formatDate(DateTime d) =>
      '${d.day} ${_months[d.month - 1]} ${d.year}';

  Future<void> _toggleDone(Task task) async {
    final msg = await _viewModel.toggleDone(task);
    _showSnack(msg);
  }

  Future<void> _openTaskForm(Task task) async {
    final result = await Navigator.push<Task>(
      context,
      MaterialPageRoute(
        builder: (_) => TaskFormView(
          task: task,
          userId: _viewModel.userId ?? task.userId,
          isAdmin: _viewModel.isAdmin,
        ),
      ),
    );

    if (result == null) return;
    final msg = await _viewModel.saveEditedTask(result);
    _showSnack(msg);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final selectedTasks = _viewModel.tasksOn(_viewModel.selected);
        final noDeadlineTasks = _viewModel.tasksWithoutDeadline;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Kalender'),
            actions: [
              IconButton(
                tooltip: 'Muat ulang',
                onPressed: _viewModel.init,
                icon: const Icon(Icons.refresh_rounded),
              ),
              IconButton(
                tooltip: 'Hari ini',
                onPressed: _viewModel.goToday,
                icon: const Icon(Icons.today_outlined),
              ),
            ],
          ),
          body: SafeArea(
            child: _viewModel.loading
                ? const Center(
                    child: CircularProgressIndicator(color: AppTheme.navy),
                  )
                : Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 600),
                      child: RefreshIndicator(
                        onRefresh: _viewModel.init,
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
                                    _formatDate(_viewModel.selected),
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
      },
    );
  }

  Widget _buildNoDeadlineSection(List<Task> tasks) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: _viewModel.toggleShowNoDeadline,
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
                  _viewModel.showNoDeadline
                      ? Icons.keyboard_arrow_up_rounded
                      : Icons.keyboard_arrow_down_rounded,
                  color: AppTheme.textSecondary,
                ),
              ],
            ),
          ),
        ),
        if (_viewModel.showNoDeadline) ...[
          const SizedBox(height: 10),
          ...tasks.map(_buildTaskTile),
        ],
      ],
    );
  }

  Widget _buildCalendarCard() {
    final month = _viewModel.month;
    final firstWeekday = DateTime(month.year, month.month, 1).weekday;
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final leading = firstWeekday - 1;
    final today = DateTime.now();

    final cells = <Widget>[];

    for (var i = 0; i < leading; i++) {
      cells.add(const SizedBox.shrink());
    }

    for (var d = 1; d <= daysInMonth; d++) {
      final day = DateTime(month.year, month.month, d);
      final isSelected = _viewModel.sameDay(day, _viewModel.selected);
      final isToday = _viewModel.sameDay(day, today);
      final marker = _viewModel.markerColor(day);

      cells.add(
        GestureDetector(
          onTap: () => _viewModel.selectDay(day),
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
                onPressed: () => _viewModel.changeMonth(-1),
                icon: const Icon(Icons.chevron_left_rounded),
                color: AppTheme.textPrimary,
              ),
              Expanded(
                child: Text(
                  '${_months[month.month - 1]} ${month.year}',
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
                onPressed: () => _viewModel.changeMonth(1),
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
                    if (task.dueDate != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Jam ${task.dueDate!.hour.toString().padLeft(2, '0')}:${task.dueDate!.minute.toString().padLeft(2, '0')}${task.isOverdue ? ' • Terlambat' : ''}',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: task.isOverdue
                              ? AppTheme.danger
                              : AppTheme.textSecondary,
                        ),
                      ),
                    ],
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
