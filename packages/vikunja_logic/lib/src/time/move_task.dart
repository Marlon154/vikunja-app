import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/src/time/shift_wall_clock.dart';

typedef TaskDates = ({DateTime? due, DateTime? start, DateTime? end});

TaskDates datesOf(Task task) =>
    (due: task.dueDate, start: task.startDate, end: task.endDate);

/// What moving a task moves: its deadline, or without one its plan. Null for
/// a task without dates, which gets a deadline.
DateTime? movedDateOf(Task task) =>
    task.dueDate ?? task.startDate ?? task.endDate;

/// The dates of [task] moved as a whole, so that [movedDateOf] it becomes
/// [to]. Beside a deadline the plan moves by the same number of days and
/// keeps its times; without one the plan keeps its length.
TaskDates moveTask(Task task, {required DateTime to}) {
  final (:due, :start, :end) = datesOf(task);
  final moved = movedDateOf(task);
  if (moved == null) return (due: to, start: null, end: null);
  if (due != null) {
    DateTime day(DateTime moment) {
      final local = moment.toLocal();
      return DateTime(local.year, local.month, local.day);
    }

    DateTime? shift(DateTime? date) =>
        date == null ? null : shiftWallClock(date, from: day(due), to: day(to));
    return (due: to, start: shift(start), end: shift(end));
  }
  DateTime? shift(DateTime? date) =>
      date == null ? null : shiftWallClock(date, from: moved, to: to);
  return (due: null, start: shift(start), end: shift(end));
}
