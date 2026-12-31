import 'package:flutter_test/flutter_test.dart';
import 'package:vikunja_mobile/features/projects/application/board_subtasks.dart';

import '../../helpers/sample_data.dart';

void main() {
  // 1 ─ 2 ─ 3, 4 beside them; 9 is in another column.
  final tasks = [
    sampleTask(id: 1, title: 'Parent', subtaskIds: [2, 9]),
    sampleTask(id: 2, title: 'Child', subtaskIds: [3]),
    sampleTask(id: 3, title: 'Grandchild'),
    sampleTask(id: 4, title: 'Other', subtaskIds: [9]),
  ];

  test('only a card with a subtask in the column can hide any', () {
    final subtasks = columnSubtasks(tasks, const {});

    expect(subtasks.parents, {1, 2});
    expect(subtasks.hidden, isEmpty);
  });

  test('a collapsed card hides everything below it', () {
    expect(columnSubtasks(tasks, const {1}).hidden, {2, 3});
    expect(columnSubtasks(tasks, const {2}).hidden, {3});
    expect(columnSubtasks(tasks, const {3, 4, 9}).hidden, isEmpty);
  });

  test('a card with two parents stays while one of them shows it', () {
    final shared = [
      sampleTask(id: 1, title: 'A', subtaskIds: [3]),
      sampleTask(id: 2, title: 'B', subtaskIds: [3]),
      sampleTask(id: 3, title: 'Shared'),
    ];

    expect(columnSubtasks(shared, const {1}).hidden, isEmpty);
    expect(columnSubtasks(shared, const {1, 2}).hidden, {3});
  });

  test('tasks that are subtasks of each other all stay', () {
    final cycle = [
      sampleTask(id: 1, title: 'A', subtaskIds: [2]),
      sampleTask(id: 2, title: 'B', subtaskIds: [1]),
    ];

    expect(columnSubtasks(cycle, const {1, 2}).hidden, isEmpty);
  });
}
