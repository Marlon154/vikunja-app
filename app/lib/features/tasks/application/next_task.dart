import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/vikunja_logic.dart';
import 'package:vikunja_mobile/core/repositories/task_repository.dart';
import 'package:vikunja_mobile/features/inbox/application/local_task_lookup.dart';

/// The task that waited for [done] and now waits for nothing else, as this
/// device has it; null without one, and for a repeating task, which is open
/// again after its done.
Future<Task?> nextTaskAfter(TaskRepository repository, Task done) async {
  if (done.repeats) return null;
  for (final waiting in tasksWaitingFor(done)) {
    // The related task comes without relations of its own.
    final task = await findLocalTask(repository, waiting.id);
    if (task != null &&
        !task.done &&
        tasksWaitedFor(task).every((other) => other.id == done.id)) {
      return task;
    }
  }
  return null;
}
