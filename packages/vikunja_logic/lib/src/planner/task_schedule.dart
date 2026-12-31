import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/src/lists/task_day.dart';

/// When a task is planned and how long it takes. The deadline is no part of
/// it: planning never changes that.
typedef TaskSchedule = ({DateTime? start, DateTime? end, Duration duration});

TaskSchedule taskScheduleOf(Task task) =>
    (start: task.startDate, end: task.endDate, duration: task.duration);

/// How long [task] is planned for: the length of its time slot, else its
/// duration, else [fallback].
Duration plannedLength(Task task, {required Duration fallback}) {
  if (TaskPlan.of(task) case final plan? when !plan.isAllDay) {
    final length = plan.end.difference(plan.start);
    if (length > Duration.zero) return length;
  }
  return task.duration > Duration.zero ? task.duration : fallback;
}

/// A time slot from [start], in UTC. The duration follows, as for any slot
/// within a day; a longer one leaves [keptDuration].
TaskSchedule slotAt(
  DateTime start,
  Duration length, {
  Duration keptDuration = Duration.zero,
}) => (
  start: start.toUtc(),
  end: start.add(length).toUtc(),
  duration: length < const Duration(days: 1) ? length : keptDuration,
);

/// [task] without a plan; it keeps how long it takes.
TaskSchedule unplanned(Task task) =>
    (start: null, end: null, duration: task.duration);

/// The local moment [minute] minutes into [day] by the clock, also on a day
/// with a clock change.
DateTime momentAt(DateTime day, int minute) =>
    DateTime(day.year, day.month, day.day, 0, minute);

/// [minute] at the nearest step of [step] minutes, within the day.
int snapMinute(double minute, int step) =>
    ((minute / step).round() * step).clamp(0, 24 * 60);
