import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/vikunja_logic.dart';
import 'package:vikunja_mobile/features/tasks/application/date_shortcuts.dart';
import 'package:vikunja_mobile/features/tasks/application/reminder_editing.dart';

/// [moment] without the seconds a due date from the server may have and
/// the pickers do not keep.
DateTime? toTheMinute(DateTime? moment) => moment?.subtract(
  Duration(
    seconds: moment.second,
    milliseconds: moment.millisecond,
    microseconds: moment.microsecond,
  ),
);

/// The moment that puts [task] on [day], for its due date or, when it has
/// only a plan, for the plan's start: that one keeps its time of day, also
/// one that has passed today, and a day without a time stays one.
DateTime moveTarget(
  Task task,
  DateTime day, {
  required DateTime now,
  required ClockTime? defaultTime,
}) {
  final planned = movedDateOf(task)?.toLocal();
  if (task.dueDate == null && planned != null) {
    return DateTime(day.year, day.month, day.day, planned.hour, planned.minute);
  }
  return shortcutDayWithTime(
    day,
    current: task.dueDate,
    now: now,
    defaultTime: defaultTime,
  );
}

/// The dates of [task] moved to [to] with its plan ([moveTask]), in UTC;
/// null takes the due date away and leaves the plan.
TaskDates movedDates(Task task, DateTime? to) {
  final (:due, :start, :end) = to == null
      ? (due: null, start: task.startDate, end: task.endDate)
      : moveTask(task, to: to);
  return (due: due?.toUtc(), start: start?.toUtc(), end: end?.toUtc());
}

/// Whether two of [task]'s reminders fall at one moment with [dates] where
/// they did not before; the server keeps only one of them.
bool datesMergeReminders(Task task, TaskDates dates) =>
    remindersCoincide(task.reminders, dates) &&
    !remindersCoincide(task.reminders, datesOf(task));

/// What to write so that a task with the dates [from] has [to]; null when
/// they are the same to the minute.
TaskChanges? datesChange(
  TaskDates from,
  TaskDates to, {
  List<TaskReminder>? reminders,
}) {
  DateChange? change(DateTime? before, DateTime? after) =>
      toTheMinute(before)?.toUtc() == toTheMinute(after)?.toUtc()
      ? null
      : after == null
      ? const DateChange.clear()
      : DateChange.set(after);
  final due = change(from.due, to.due);
  final start = change(from.start, to.start);
  final end = change(from.end, to.end);
  if (due == null && start == null && end == null) return null;
  return TaskChanges(
    dueDate: due,
    startDate: start,
    endDate: end,
    reminders: reminders,
  );
}
