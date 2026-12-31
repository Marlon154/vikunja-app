import 'package:flutter_test/flutter_test.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/vikunja_logic.dart';

Task _task(
  int id, {
  bool done = false,
  Map<TaskRelationKind, List<Task>> related = const {},
}) => Task(
  id: id,
  title: 'Task $id',
  projectId: 1,
  done: done,
  relatedTasks: related,
);

List<int> _ids(Iterable<Task> tasks) => [for (final task in tasks) task.id];

void main() {
  test('a task waits for the open tasks that block it or that it follows', () {
    final task = _task(
      1,
      related: {
        TaskRelationKind.blocked: [_task(2), _task(3, done: true)],
        TaskRelationKind.follows: [_task(4), _task(2)],
        TaskRelationKind.blocking: [_task(5)],
        TaskRelationKind.related: [_task(6)],
        TaskRelationKind.subtask: [_task(7)],
      },
    );

    expect(_ids(tasksWaitedFor(task)), [2, 4]);
    expect(_ids(tasksWaitingFor(task)), [5]);
  });

  test('a task does not wait for itself', () {
    final task = _task(
      1,
      related: {
        TaskRelationKind.blocked: [_task(1)],
        TaskRelationKind.precedes: [_task(1)],
      },
    );

    expect(tasksWaitedFor(task), isEmpty);
    expect(tasksWaitingFor(task), isEmpty);
  });

  test('waiting tasks go last, both parts in their order', () {
    Task waiting(int id, {bool otherDone = false}) => _task(
      id,
      related: {
        TaskRelationKind.blocked: [_task(9, done: otherDone)],
      },
    );

    expect(
      _ids(
        waitingTasksLast([
          waiting(1),
          _task(2),
          waiting(3, otherDone: true),
          waiting(4),
          _task(5),
        ]),
      ),
      [2, 3, 5, 1, 4],
    );
  });
}
