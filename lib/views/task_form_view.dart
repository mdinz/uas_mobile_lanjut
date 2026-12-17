import 'package:flutter/material.dart';

import '../models/task.dart';
import '../theme/app_theme.dart';

class TaskFormView extends StatefulWidget {
  final Task? task;
  final int userId;
  final bool isAdmin;

  const TaskFormView({
    super.key,
    this.task,
    this.userId = 1,
    this.isAdmin = false,
  });

  @override
  State<TaskFormView> createState() => _TaskFormViewState();
}

class _TaskFormViewState extends State<TaskFormView> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _noteController;
  DateTime? _dueDate;
  late bool _isDone;
  late int _assignedUserId;

  bool get _isEdit => widget.task != null;

  List<int> get _assignableUserIds => {
    ...List<int>.generate(30, (index) => index + 1),
    widget.userId,
    if (widget.task != null) widget.task!.userId,
  }.toList()..sort();

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.task?.title ?? '');
    _noteController = TextEditingController(text: widget.task?.note ?? '');
    _dueDate = widget.task?.dueDate;
    _isDone = widget.task?.isDone ?? false;
    _assignedUserId = widget.task?.userId ?? widget.userId;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? now,
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 5),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppTheme.navy,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: AppTheme.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        final hour = _dueDate?.hour ?? 23;
        final minute = _dueDate?.minute ?? 59;
        _dueDate = DateTime(picked.year, picked.month, picked.day, hour, minute);
      });
    }
  }

  Future<void> _pickTime() async {
    final now = DateTime.now();
    final initialTime = _dueDate != null
        ? TimeOfDay(hour: _dueDate!.hour, minute: _dueDate!.minute)
        : const TimeOfDay(hour: 23, minute: 59);
    final picked = await showTimePicker(
      context: context,
      initialTime: initialTime,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: AppTheme.navy,
              onPrimary: Colors.white,
              surface: Colors.white,
              onSurface: AppTheme.textPrimary,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null) {
      setState(() {
        final base = _dueDate ?? now;
        _dueDate = DateTime(
          base.year,
          base.month,
          base.day,
          picked.hour,
          picked.minute,
        );
      });
    }
  }

  String _formatDeadline(DateTime d) {
    final hh = d.hour.toString().padLeft(2, '0');
    final mm = d.minute.toString().padLeft(2, '0');
    return '${d.day}/${d.month}/${d.year} • $hh:$mm';
  }

  void _submit() {
    if (!_formKey.currentState!.validate()) return;

    final task = _isEdit
        ? widget.task!.copyWith(
            title: _titleController.text.trim(),
            note: _noteController.text.trim(),
            dueDate: _dueDate,
            clearDueDate: _dueDate == null,
            isDone: _isDone,
            userId: widget.isAdmin ? _assignedUserId : widget.task!.userId,
          )
        : Task(
            id: DateTime.now().microsecondsSinceEpoch.toString(),
            title: _titleController.text.trim(),
            note: _noteController.text.trim(),
            dueDate: _dueDate,
            isDone: _isDone,
            userId: widget.isAdmin ? _assignedUserId : widget.userId,
          );

    Navigator.pop(context, task);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_isEdit ? 'Detail Task' : 'Task Baru')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 500),
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        vertical: 28,
                        horizontal: 20,
                      ),
                      decoration: BoxDecoration(
                        color: AppTheme.softSurface,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppTheme.border),
                      ),
                      child: Column(
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              color: _isDone
                                  ? AppTheme.tealSlate
                                  : AppTheme.navy,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              _isDone
                                  ? Icons.check_circle_outline_rounded
                                  : Icons.assignment_outlined,
                              color: Colors.white,
                              size: 32,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            _isEdit
                                ? (_isDone
                                      ? 'Status: Selesai'
                                      : 'Status: Aktif')
                                : 'Buat Task Baru',
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          if (_dueDate != null) ...[
                            const SizedBox(height: 4),
                            Text(
                              'Deadline: ${_formatDeadline(_dueDate!)}',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    const Text(
                      'Judul',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _titleController,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: AppTheme.inputDecoration(
                        hint: 'Masukkan judul task',
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Judul tidak boleh kosong'
                          : null,
                    ),
                    const SizedBox(height: 16),
                    const Text(
                      'Catatan',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _noteController,
                      maxLines: 4,
                      decoration: AppTheme.inputDecoration(
                        hint: 'Tambahkan catatan task (opsional)',
                      ),
                    ),
                    const SizedBox(height: 16),
                    if (widget.isAdmin) ...[
                      const Text(
                        'Tugaskan ke pengguna',
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.bold,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<int>(
                        initialValue: _assignedUserId,
                        decoration: AppTheme.inputDecoration(
                          hint: 'Pilih ID pengguna',
                        ),
                        items: _assignableUserIds
                            .map(
                              (id) => DropdownMenuItem<int>(
                                value: id,
                                child: Text('User #$id'),
                              ),
                            )
                            .toList(),
                        onChanged: (id) {
                          if (id != null) {
                            setState(() => _assignedUserId = id);
                          }
                        },
                      ),
                      const SizedBox(height: 16),
                    ],
                    const Text(
                      'Deadline',
                      style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.bold,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _pickDate,
                            icon: const Icon(Icons.event_outlined, size: 18),
                            label: Text(
                              _dueDate == null
                                  ? 'Pilih tanggal'
                                  : '${_dueDate!.day}/${_dueDate!.month}/${_dueDate!.year}',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _pickTime,
                            icon: const Icon(Icons.schedule_outlined, size: 18),
                            label: Text(
                              _dueDate == null
                                  ? 'Pilih jam'
                                  : '${_dueDate!.hour.toString().padLeft(2, '0')}:${_dueDate!.minute.toString().padLeft(2, '0')}',
                            ),
                          ),
                        ),
                        if (_dueDate != null) ...[
                          const SizedBox(width: 8),
                          Container(
                            height: 48,
                            decoration: AppTheme.cardDecoration,
                            child: IconButton(
                              tooltip: 'Hapus deadline',
                              onPressed: () => setState(() => _dueDate = null),
                              icon: const Icon(
                                Icons.close,
                                color: AppTheme.textSecondary,
                                size: 20,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (_isEdit) ...[
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        height: 48,
                        child: ElevatedButton.icon(
                          onPressed: () => setState(() => _isDone = !_isDone),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: _isDone
                                ? AppTheme.tealSlate
                                : AppTheme.navy,
                          ),
                          icon: Icon(
                            _isDone
                                ? Icons.check_circle_rounded
                                : Icons.check_circle_outline_rounded,
                            size: 19,
                          ),
                          label: Text(
                            _isDone
                                ? 'Sudah Selesai'
                                : 'Tandai Selesai',
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 48,
                      child: ElevatedButton.icon(
                        onPressed: _submit,
                        icon: Icon(
                          _isEdit
                              ? Icons.save_outlined
                              : Icons.add_task_rounded,
                          size: 19,
                        ),
                        label: Text(
                          _isEdit ? 'Simpan Perubahan' : 'Tambah Task',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
