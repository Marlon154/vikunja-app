import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/vikunja_logic.dart';
import 'package:vikunja_mobile/features/tasks/application/move_dates.dart';

/// What to write so that a task planned as [from] is planned as [to]; null
/// when that is the same to the minute. The duration only where the server
/// has [durations].
TaskChanges? scheduleChange(
  TaskSchedule from,
  TaskSchedule to, {
  required bool durations,
  List<TaskReminder>? reminders,
}) {
  final dates = datesChange(
    (due: null, start: from.start, end: from.end),
    (due: null, start: to.start, end: to.end),
    reminders: reminders,
  );
  final duration = durations && from.duration != to.duration
      ? to.duration
      : null;
  if (dates == null && duration == null) return null;
  return TaskChanges(
    startDate: dates?.startDate,
    endDate: dates?.endDate,
    duration: duration,
    reminders: reminders,
  );
}

/// The dates of [task] once it is planned as [to], for its reminders.
TaskDates datesPlannedAs(Task task, TaskSchedule to) =>
    (due: task.dueDate, start: to.start, end: to.end);
