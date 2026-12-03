import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/task_item.dart';

class TaskRepository {
  TaskRepository(this._client);

  final SupabaseClient _client;

  String get _userId {
    final id = _client.auth.currentUser?.id;
    if (id == null) throw const AuthException('Inicia sesión para continuar.');
    return id;
  }

  Future<List<TaskItem>> loadTasks() async {
    final rows = await _client
        .from('tasks')
        .select('*, task_time_entries(minutes, logged_at)')
        .order('created_at', ascending: false);
    return rows
        .map((row) => TaskItem.fromMap(Map<String, dynamic>.from(row)))
        .toList();
  }

  Future<void> createTask({
    required String title,
    required String course,
    required String? notes,
    required DateTime? dueDate,
    required int? estimatedMinutes,
  }) async {
    await _client.from('tasks').insert({
      'user_id': _userId,
      'title': title.trim(),
      'course': course.trim(),
      'notes': notes?.trim().isEmpty == true ? null : notes?.trim(),
      'due_date': dueDate == null ? null : _dateOnly(dueDate),
      'estimated_minutes': estimatedMinutes,
    });
  }

  Future<void> setCompleted(TaskItem task, bool completed) async {
    await _client
        .from('tasks')
        .update({'status': completed ? 'completed' : 'pending'})
        .eq('id', task.id);
  }

  Future<void> logTime({
    required String taskId,
    required int minutes,
    required String? note,
  }) async {
    await _client.from('task_time_entries').insert({
      'task_id': taskId,
      'user_id': _userId,
      'minutes': minutes,
      'note': note?.trim().isEmpty == true ? null : note?.trim(),
    });
  }

  Future<void> deleteTask(String id) async {
    await _client.from('tasks').delete().eq('id', id);
  }

  String _dateOnly(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
}
