import 'package:meta/meta.dart';
import 'package:vikunja_domain/vikunja_domain.dart';

/// When the user means to work on a task: its start and end, the one not set
/// worked out with the duration. The due date is the deadline and no part of
/// it.
@immutable
final class TaskPlan {
  const new({required this.start, required this.end});

  /// Null for a task without a start and an end. An end before the start
  /// counts as the start.
  static TaskPlan? of(Task task) => switch ((task.startDate, task.endDate)) {
    (null, null) => null,
    (final start?, null) => TaskPlan(
      start: start,
      end: start.add(task.duration),
    ),
    (null, final end?) => TaskPlan(
      start: end.subtract(task.duration),
      end: end,
    ),
    (final start?, final end?) => TaskPlan(
      start: start,
      end: end.isBefore(start) ? start : end,
    ),
  };

  final DateTime start;
  final DateTime end;

  /// Local midnight.
  DateTime get firstDay => _dayOf(start);

  /// Local midnight; an end at midnight closes the day before it.
  DateTime get lastDay {
    final last = _dayOf(end);
    final closesDayBefore =
        last.isAfter(firstDay) && last.isAtSameMomentAs(end);
    return closesDayBefore
        ? DateTime(last.year, last.month, last.day - 1)
        : last;
  }

  /// Days without a time: from a midnight to a midnight, as the planner
  /// stores them, or to the last minute of a day, as the Gantt view does.
  bool get isAllDay {
    final last = end.toLocal();
    return firstDay.isAtSameMomentAs(start) &&
        (_dayOf(end).isAtSameMomentAs(end) ||
            (last.hour == 23 && last.minute == 59));
  }

  /// The moment that lists an open task by this plan: its start, or today
  /// once it began on an earlier day.
  DateTime listedAt(DateTime now) {
    final today = _dayOf(now);
    return firstDay.isBefore(today) ? today : start;
  }

  /// Whether its last day has passed. A plan of earlier today has not: the
  /// task is still one for today.
  bool isMissed(DateTime now) => lastDay.isBefore(_dayOf(now));

  @override
  bool operator ==(Object other) =>
      other is TaskPlan && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => 'TaskPlan($start, $end)';
}

/// Whether [task] is planned to end after it is due. A plan for whole days
/// counts by its last day, and so does a deadline without a time.
bool planEndsAfterDeadline(Task task) {
  final deadline = task.overdueFrom;
  final plan = TaskPlan.of(task);
  if (deadline == null || plan == null) return false;
  return plan.isAllDay
      ? plan.lastDay.isAfter(_dayOf(task.dueDate!))
      : plan.end.isAfter(deadline);
}

/// The deadline of [task] moved to the day its plan ends: at its own time of
/// day, or with the end of the plan where that is later. Null without both.
DateTime? deadlineForPlan(Task task) {
  final due = task.dueDate?.toLocal();
  final plan = TaskPlan.of(task);
  if (due == null || plan == null) return null;
  final day = plan.lastDay;
  final moved = DateTime(day.year, day.month, day.day, due.hour, due.minute);
  return plan.isAllDay || task.isDueAllDay || !plan.end.isAfter(moved)
      ? moved
      : plan.end.toLocal();
}

enum TaskDayReason {
  /// The deadline has passed; nothing else makes a task overdue.
  overdue,

  /// The plan's days have passed and the task is still open.
  missedPlan,

  /// The plan is for that day, or runs on it.
  planned,

  /// The deadline is on that day.
  due,

  /// The task has no date at all.
  none,
}

/// Where a list by date puts an open task, so that each task is in it once
/// and every list says the same: by the deadline once it has passed; today
/// if the plan runs now or was missed; else on the earlier of the deadline
/// and the planned start.
@immutable
final class TaskDay {
  const new(this.reason, this.at);

  factory of(Task task, DateTime now) {
    final due = task.dueDate;
    if (due != null && !task.overdueFrom!.isAfter(now)) {
      return TaskDay(TaskDayReason.overdue, due);
    }
    if (TaskPlan.of(task) case final plan?) {
      if (plan.isMissed(now)) {
        return TaskDay(TaskDayReason.missedPlan, plan.listedAt(now));
      }
      if (due == null ||
          !due.isBefore(plan.start) ||
          !plan.firstDay.isAfter(_dayOf(now))) {
        return TaskDay(TaskDayReason.planned, plan.listedAt(now));
      }
    }
    return due == null
        ? const TaskDay(TaskDayReason.none, null)
        : TaskDay(TaskDayReason.due, due);
  }

  final TaskDayReason reason;

  /// The moment the task is sorted by; null only for [TaskDayReason.none].
  final DateTime? at;

  /// Local midnight of the day the task is listed on.
  DateTime? get day => switch (at) {
    final at? => _dayOf(at),
    null => null,
  };

  bool get isByPlan =>
      reason == TaskDayReason.planned || reason == TaskDayReason.missedPlan;

  @override
  bool operator ==(Object other) =>
      other is TaskDay && other.reason == reason && other.at == at;

  @override
  int get hashCode => Object.hash(reason, at);

  @override
  String toString() => 'TaskDay(${reason.name}, $at)';
}

DateTime _dayOf(DateTime moment) {
  final local = moment.toLocal();
  return DateTime(local.year, local.month, local.day);
}
