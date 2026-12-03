import 'package:flutter_test/flutter_test.dart';
import 'package:horas_y_tareas/models/task_item.dart';

TaskItem _task({String? dueDate, String status = 'pending'}) =>
    TaskItem.fromMap({
      'id': '1',
      'title': 'Informe',
      'course': 'Física',
      'status': status,
      'created_at': '2026-11-01T10:00:00Z',
      'due_date': dueDate,
    });

void main() {
  // Late in the day, so a time-based difference would disagree with the
  // calendar-day rule used by both the badge and the dashboard counter.
  final now = DateTime(2026, 12, 3, 23, 30);

  test('due yesterday is overdue', () {
    expect(_task(dueDate: '2026-12-02').isOverdueAt(now), isTrue);
  });

  test('due today is not overdue, even at night', () {
    expect(_task(dueDate: '2026-12-03').isOverdueAt(now), isFalse);
    expect(
      _task(dueDate: '2026-12-03').isOverdueAt(DateTime(2026, 12, 3)),
      isFalse,
    );
  });

  test('due yesterday is overdue just after midnight', () {
    expect(
      _task(dueDate: '2026-12-02').isOverdueAt(DateTime(2026, 12, 3, 0, 1)),
      isTrue,
    );
  });

  test('completed or undated tasks are never overdue', () {
    expect(
      _task(dueDate: '2026-11-01', status: 'completed').isOverdueAt(now),
      isFalse,
    );
    expect(_task().isOverdueAt(now), isFalse);
  });
}
