import 'package:flutter/material.dart';

import '../models/task.dart';
import '../theme/app_theme.dart';
import '../utils/date_formatter.dart';
import '../viewmodels/home_viewmodel.dart';
import '../widgets/task_stats_row.dart';
import 'task_form_view.dart';

class HomeView extends StatefulWidget {
  const HomeView({super.key});

  @override
  State<HomeView> createState() => _HomeViewState();
}

class _HomeViewState extends State<HomeView> {
  final HomeViewModel _viewModel = HomeViewModel();
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    final warning = await _viewModel.init();
    if (warning != null) _showSnack(warning);
  }

  void _showSnack(String message, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? AppTheme.danger : AppTheme.snackDark,
      ),
    );
  }

  String _greeting() {
    final h = DateTime.now().hour;
    if (h < 11) return 'Selamat pagi';
    if (h < 15) return 'Selamat siang';
    if (h < 18) return 'Selamat sore';
    return 'Selamat malam';
  }

  Future<void> _openPage(String route) async {
    await Navigator.pushNamed(context, route);
    if (!mounted) return;
    await _init();
  }

  Future<void> _openTaskForm({Task? task}) async {
    final result = await Navigator.push<Task>(
      context,
      MaterialPageRoute(
        builder: (_) => TaskFormView(
          task: task,
          userId: _viewModel.userId,
          isAdmin: _viewModel.isAdmin,
        ),
      ),
    );

    if (result == null) return;

    try {
      final message = await _viewModel.saveTask(
        result: result,
        isEdit: task != null,
      );
      _showSnack(message);
    } catch (e) {
      _showSnack('Gagal menyimpan ke API: $e', isError: true);
    }
  }

  Future<void> _toggleDone(Task task) async {
    final ok = await _viewModel.toggleDone(task);
    if (ok) {
      _showSnack(
        !task.isDone ? 'Task ditandai selesai' : 'Task dikembalikan ke aktif',
      );
    } else {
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
    final ok = await _viewModel.deleteTask(task);
    if (ok) {
      _showSnack('Task dihapus');
    } else {
      _showSnack('Gagal menghapus todo dari API', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final visible = _viewModel.visibleTasks;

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
                      _viewModel.userName.isEmpty
                          ? '?'
                          : _viewModel.userName[0].toUpperCase(),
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
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
            icon: const Icon(Icons.add, size: 20),
            label: const Text(
              'Task Baru',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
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
                        onRefresh: _init,
                        color: AppTheme.navy,
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                          children: [
                            _buildSummaryCard(),
                            const SizedBox(height: 12),
                            TaskStatsRow(
                              total: _viewModel.totalCount,
                              active: _viewModel.pendingCount,
                              done: _viewModel.doneCount,
                              overdue: _viewModel.overdueCount,
                            ),
                            if (_viewModel.showReminder) ...[
                              const SizedBox(height: 12),
                              _buildReminderBanner(),
                            ],
                            const SizedBox(height: 16),
                            _buildSearchAndUserFilter(),
                            const SizedBox(height: 14),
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
      },
    );
  }

  Widget _buildSummaryCard() {
    final pct = (_viewModel.progress * 100).round();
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
                    _viewModel.userName.isEmpty
                        ? '?'
                        : _viewModel.userName[0].toUpperCase(),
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
                      _viewModel.userName,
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
                  color: _viewModel.isAdmin
                      ? AppTheme.navy
                      : AppTheme.tealSlate,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  _viewModel.isAdmin ? 'ADMIN' : 'USER',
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
                _viewModel.isAdmin ? 'Progress Semua Todos' : 'Progress Tugas',
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
              Text(
                _viewModel.totalCount == 0
                    ? '0%'
                    : '${_viewModel.doneCount}/${_viewModel.totalCount} ($pct%)',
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
              value: _viewModel.progress,
              minHeight: 7,
              backgroundColor: AppTheme.softSurface,
              valueColor: const AlwaysStoppedAnimation(AppTheme.navy),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReminderBanner() {
    final overdue = _viewModel.overdueTasks;
    final dueToday = _viewModel.dueTodayTasks;
    final hasOverdue = overdue.isNotEmpty;
    final accent = hasOverdue ? AppTheme.danger : AppTheme.warning;

    final parts = <String>[];
    if (overdue.isNotEmpty) {
      parts.add('${overdue.length} task terlambat');
    }
    if (dueToday.isNotEmpty) {
      parts.add('${dueToday.length} task deadline hari ini');
    }
    final urgentTask = hasOverdue ? overdue.first : dueToday.first;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.14),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(
              Icons.notifications_active_outlined,
              color: accent,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: InkWell(
              onTap: () => _viewModel.setFilter(TaskFilter.active),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Pengingat Tugas: ${parts.join(' • ')}',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                      color: accent,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    'Prioritas: "${urgentTask.title}"',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 12.5,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          IconButton(
            tooltip: 'Tutup pengingat',
            visualDensity: VisualDensity.compact,
            onPressed: _viewModel.dismissReminder,
            icon: const Icon(
              Icons.close_rounded,
              size: 18,
              color: AppTheme.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchAndUserFilter() {
    final userIds = _viewModel.availableUserIds;
    final selectedUserId = userIds.contains(_viewModel.selectedUserId)
        ? _viewModel.selectedUserId
        : null;

    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: _searchController,
            onChanged: _viewModel.setSearchQuery,
            decoration: AppTheme.inputDecoration(
              hint: 'Cari tugas...',
              icon: Icons.search_rounded,
              suffixIcon: _viewModel.searchQuery.isNotEmpty
                  ? IconButton(
                      tooltip: 'Hapus pencarian',
                      onPressed: () {
                        _searchController.clear();
                        _viewModel.setSearchQuery('');
                      },
                      icon: const Icon(
                        Icons.close_rounded,
                        size: 18,
                        color: AppTheme.textSecondary,
                      ),
                    )
                  : null,
            ),
          ),
        ),
        if (_viewModel.isAdmin && userIds.isNotEmpty) ...[
          const SizedBox(width: 8),
          Container(
            height: 48,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: AppTheme.cardDecoration,
            child: DropdownButtonHideUnderline(
              child: DropdownButton<int?>(
                value: selectedUserId,
                icon: const Icon(
                  Icons.filter_list_rounded,
                  size: 18,
                  color: AppTheme.navy,
                ),
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.textPrimary,
                ),
                items: [
                  const DropdownMenuItem<int?>(
                    value: null,
                    child: Text('Semua User'),
                  ),
                  ...userIds.map(
                    (id) => DropdownMenuItem<int?>(
                      value: id,
                      child: Text('User #$id'),
                    ),
                  ),
                ],
                onChanged: _viewModel.setSelectedUserId,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildFilterHeader() {
    Widget chip(String label, TaskFilter f) {
      final selected = _viewModel.filter == f;
      return Padding(
        padding: const EdgeInsets.only(left: 6),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: () => _viewModel.setFilter(f),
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
          'Semua Tugas',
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
    final hasExtra =
        task.note.isNotEmpty || task.dueDate != null || _viewModel.isAdmin;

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
                        if (_viewModel.isAdmin)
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
                                  DateFormatter.formatShortDateTime(task.dueDate!) +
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
                          task.isDone ? 'Selesai' : 'Ketuk untuk lihat detail',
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
