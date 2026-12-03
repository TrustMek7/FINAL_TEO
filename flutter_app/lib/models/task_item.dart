class TaskItem {
  const TaskItem({
    required this.id,
    required this.title,
    required this.course,
    required this.status,
    required this.minutesSpent,
    required this.minutesThisWeek,
    required this.createdAt,
    this.notes,
    this.dueDate,
    this.estimatedMinutes,
  });

  final String id;
  final String title;
  final String course;
  final String status;
  final int minutesSpent;
  final int minutesThisWeek;
  final DateTime createdAt;
  final String? notes;
  final DateTime? dueDate;
  final int? estimatedMinutes;

  bool get isCompleted => status == 'completed';

  /// Pending task whose due calendar day is before [now]'s calendar day.
  /// A task due today is not overdue, regardless of the time of day.
  bool isOverdueAt(DateTime now) {
    final due = dueDate;
    if (isCompleted || due == null) return false;
    final today = DateTime(now.year, now.month, now.day);
    return DateTime(due.year, due.month, due.day).isBefore(today);
  }

  factory TaskItem.fromMap(Map<String, dynamic> map) {
    final entries = (map['task_time_entries'] as List<dynamic>? ?? const []);
    final monday = DateTime.now().toLocal();
    final weekStart = DateTime(
      monday.year,
      monday.month,
      monday.day,
    ).subtract(Duration(days: monday.weekday - 1));
    var totalMinutes = 0;
    var weekMinutes = 0;
    for (final rawEntry in entries) {
      final entry = rawEntry as Map<String, dynamic>;
      final minutes = entry['minutes'] as int? ?? 0;
      totalMinutes += minutes;
      final loggedAt = DateTime.tryParse(entry['logged_at'] as String? ?? '')
          ?.toLocal();
      if (loggedAt != null && !loggedAt.isBefore(weekStart)) {
        weekMinutes += minutes;
      }
    }

    return TaskItem(
      id: map['id'] as String,
      title: map['title'] as String,
      course: map['course'] as String,
      status: map['status'] as String? ?? 'pending',
      minutesSpent: totalMinutes,
      minutesThisWeek: weekMinutes,
      createdAt: DateTime.parse(map['created_at'] as String),
      notes: map['notes'] as String?,
      dueDate: map['due_date'] == null
          ? null
          : DateTime.tryParse(map['due_date'] as String),
      estimatedMinutes: map['estimated_minutes'] as int?,
    );
  }
}
