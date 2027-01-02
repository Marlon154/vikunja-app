import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/vikunja_logic.dart';
import 'package:vikunja_mobile/features/tasks/application/move_dates.dart';

/// What to write so that a task planned as [from] is planned as [to]; null
/// when that is the same to the minute. The duration only where the server
/// has [durations]; the deadline only with a [due] that changes.
TaskChanges? scheduleChange(
  TaskSchedule from,
  TaskSchedule to, {
  required bool durations,
  ({DateTime? from, DateTime? to}) due = (from: null, to: null),
  List<TaskReminder>? reminders,
}) {
  final dates = datesChange(
    (due: due.from, start: from.start, end: from.end),
    (due: due.to, start: to.start, end: to.end),
    reminders: reminders,
  );
  final duration = durations && from.duration != to.duration
      ? to.duration
      : null;
  if (dates == null && duration == null) return null;
  return TaskChanges(
    dueDate: dates?.dueDate,
    startDate: dates?.startDate,
    endDate: dates?.endDate,
    duration: duration,
    reminders: reminders,
  );
}

/// [task] once it is planned as [to].
Task plannedAs(Task task, TaskSchedule to) =>
    task.copyWith(startDate: to.start, endDate: to.end, duration: to.duration);
