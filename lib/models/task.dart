/// Model data untuk satu item Task / Todo (kompatibel dengan DummyJSON & cache lokal).
class Task {
  final String id;
  final String title;
  final String note;
  final DateTime? dueDate;
  final bool isDone;
  final int userId;

  const Task({
    required this.id,
    required this.title,
    this.note = '',
    this.dueDate,
    this.isDone = false,
    this.userId = 1,
  });

  Task copyWith({
    String? id,
    String? title,
    String? note,
    DateTime? dueDate,
    bool clearDueDate = false,
    bool? isDone,
    int? userId,
  }) {
    return Task(
      id: id ?? this.id,
      title: title ?? this.title,
      note: note ?? this.note,
      dueDate: clearDueDate ? null : (dueDate ?? this.dueDate),
      isDone: isDone ?? this.isDone,
      userId: userId ?? this.userId,
    );
  }

  bool get isOverdue {
    if (dueDate == null || isDone) return false;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return dueDate!.isBefore(today);
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'note': note,
        'dueDate': dueDate?.toIso8601String(),
        'isDone': isDone,
        'userId': userId,
      };

  /// Format payload untuk request POST/PUT ke DummyJSON (`/todos`).
  Map<String, dynamic> toDummyJson() => {
        'todo': title,
        'completed': isDone,
        'userId': userId,
      };

  factory Task.fromJson(Map<String, dynamic> json) => Task(
        id: (json['id'] ?? '').toString(),
        // DummyJSON memakai key 'todo', sedangkan cache lokal memakai 'title'.
        title: (json['todo'] ?? json['title'] ?? '') as String,
        note: (json['note'] as String?) ?? '',
        dueDate: json['dueDate'] == null
            ? null
            : DateTime.tryParse(json['dueDate'] as String),
        // DummyJSON memakai key 'completed', sedangkan cache lokal memakai 'isDone'.
        isDone: (json['completed'] ?? json['isDone'] ?? false) as bool,
        userId: (json['userId'] as num?)?.toInt() ?? 1,
      );
}
