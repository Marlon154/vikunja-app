import 'package:vikunja_domain/vikunja_domain.dart';

/// The open tasks [task] waits for: those that block it and those it
/// follows, each once.
List<Task> tasksWaitedFor(Task task) =>
    _open(task, const [TaskRelationKind.blocked, TaskRelationKind.follows]);

/// The open tasks that wait for [task]: those it blocks and those that
/// follow it, each once.
List<Task> tasksWaitingFor(Task task) =>
    _open(task, const [TaskRelationKind.blocking, TaskRelationKind.precedes]);

List<Task> _open(Task task, List<TaskRelationKind> kinds) {
  final seen = {task.id};
  return [
    for (final kind in kinds)
      for (final other in task.relatedTasks[kind] ?? const <Task>[])
        if (!other.done && seen.add(other.id)) other,
  ];
}

/// [tasks] with those that wait for another one behind the rest, else in
/// their order.
List<Task> waitingTasksLast(Iterable<Task> tasks) {
  final ready = <Task>[];
  final waiting = <Task>[];
  for (final task in tasks) {
    (tasksWaitedFor(task).isEmpty ? ready : waiting).add(task);
  }
  return ready..addAll(waiting);
}
