import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/vikunja_logic.dart';

void main() {
  /// A Wednesday.
  final now = DateTime(2026, 12, 16, 10, 5);

  Task task({
    int id = 1,
    TaskPriority priority = TaskPriority.unset,
    DateTime? due,
    DateTime? start,
    DateTime? end,
    bool? waitsForDone,
  }) => Task(
    id: id,
    projectId: 1,
    title: 'Task $id',
    priority: priority,
    dueDate: due?.toUtc(),
    startDate: start?.toUtc(),
    endDate: end?.toUtc(),
    relatedTasks: {
      if (waitsForDone != null)
        TaskRelationKind.blocked: [
          Task(id: 1000 + id, projectId: 1, title: 'First', done: waitsForDone),
        ],
    },
  );

  TaskImportance importance(Task task) => TaskImportance.of(task, now);

  test('DO NOW comes first, whatever the dates say', () {
    expect(importance(task(priority: .doNow)), TaskImportance.doNow);
    expect(
      importance(task(priority: .doNow, due: DateTime(2027))),
      TaskImportance.doNow,
    );
  });

  test('a deadline is overdue once its time has passed, or its day', () {
    expect(
      importance(task(due: DateTime(2026, 12, 15, 23, 59))),
      TaskImportance.overdue,
    );
    expect(
      importance(task(due: DateTime(2026, 12, 16, 10))),
      TaskImportance.overdue,
    );
    // Without a time it holds until the day ends.
    expect(importance(task(due: DateTime(2026, 12, 16))), TaskImportance.today);
    expect(
      importance(task(due: DateTime(2026, 12, 16, 23, 59))),
      TaskImportance.today,
    );
  });

  test('a plan for today and one that was missed count as today', () {
    expect(
      importance(task(start: DateTime(2026, 12, 16, 14))),
      TaskImportance.today,
    );
    expect(
      importance(
        task(
          start: DateTime(2026, 12, 14, 9),
          end: DateTime(2026, 12, 14, 10),
          due: DateTime(2026, 12, 30),
        ),
      ),
      TaskImportance.today,
    );
    expect(
      importance(task(start: DateTime(2026, 12, 17, 9))),
      TaskImportance.later,
    );
  });

  test('a deadline of the next days counts by how far it is', () {
    TaskImportance due(int day, [TaskPriority priority = .unset]) =>
        importance(task(due: DateTime(2026, 12, day, 9), priority: priority));

    expect(due(17), TaskImportance.soon);
    expect(due(18, .urgent), TaskImportance.soon);
    expect(due(19), TaskImportance.thisWeek);
    expect(due(19, .urgent), TaskImportance.urgent);
    expect(due(23), TaskImportance.thisWeek);
    expect(due(24), TaskImportance.later);
    expect(importance(task(priority: .urgent)), TaskImportance.urgent);
    expect(importance(task(priority: .high)), TaskImportance.later);
  });

  test('those that wait for an open task are a group of their own, last', () {
    final groups = groupByImportance([
      task(priority: .doNow, waitsForDone: false),
      task(id: 2),
      task(id: 3, priority: .doNow, waitsForDone: true),
    ], now);
    expect(
      [
        for (final group in groups)
          (group.importance, [for (final task in group.tasks) task.id]),
      ].toString(),
      [
        (TaskImportance.doNow, [3]),
        (TaskImportance.later, [2]),
        (null, [1]),
      ].toString(),
    );
  });

  // The orders the web's Focus gives these lists at the same moment, read
  // from it on 2026-12-31. They leave out plans that were missed or are for
  // a whole day: the web counts the first as overdue and not the second.
  test('orders like the web', () {
    final lists = jsonDecode(
      File('test/fixtures/focus_order.json').readAsStringSync(),
    ) as List<Object?>;
    expect(lists, isNotEmpty);
    DateTime? date(Object? value) => switch (value) {
      final String moment => DateTime.parse(moment),
      _ => null,
    };
    for (final (index, list) in lists.cast<Map<String, Object?>>().indexed) {
      final tasks = [
        for (final (index, json)
            in (list['tasks']! as List<Object?>)
                .cast<Map<String, Object?>>()
                .indexed)
          task(
            id: index + 1,
            priority: TaskPriority.fromValue(json['priority']! as int),
            due: date(json['due_date']),
            start: date(json['start_date']),
            end: date(json['end_date']),
            waitsForDone: json['waits_for_done'] as bool?,
          ),
      ];
      expect(
        [
          for (final group in groupByImportance(tasks, now))
            for (final task in group.tasks) task.id,
        ],
        list['order'],
        reason: 'list $index',
      );
    }
  });
}
