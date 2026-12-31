import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/src/lists/task_day.dart';
import 'package:vikunja_logic/src/lists/task_waiting.dart';

/// Why an open task matters, the most pressing first. A task has the first
/// one that is true for it.
enum TaskImportance {
  doNow,

  /// The deadline has passed. A plan that was missed is none.
  overdue,

  /// Due today, planned for today, or planned for a day that has passed.
  today,

  /// Due tomorrow or the day after.
  soon,
  urgent,

  /// Due within a week from today.
  thisWeek,
  later;

  factory of(Task task, DateTime now) {
    if (task.priority == TaskPriority.doNow) return doNow;
    final dueDays = _daysUntilDue(task, now);
    if (dueDays != null && dueDays < 0) return overdue;
    final plan = TaskPlan.of(task);
    if (dueDays == 0 || (plan != null && !plan.firstDay.isAfter(_dayOf(now)))) {
      return today;
    }
    if (dueDays != null && dueDays <= _soonDays) return soon;
    if (task.priority == TaskPriority.urgent) return urgent;
    if (dueDays != null && dueDays <= _weekDays) return thisWeek;
    return later;
  }

  static const _soonDays = 2;
  static const _weekDays = 7;

  /// Days from today to the deadline's; negative once it has passed, also
  /// if that was today. A deadline without a time, stored as a midnight or as
  /// the last minute, holds until its day ends.
  static int? _daysUntilDue(Task task, DateTime now) {
    final due = task.dueDate?.toLocal();
    if (due == null) return null;
    final days = _daysBetween(_dayOf(now), _dayOf(due));
    if (days != 0) return days;
    final wholeDay =
        due.hour == 0 && due.minute == 0 || due.hour == 23 && due.minute == 59;
    return due.isBefore(now) && !wholeDay ? -1 : 0;
  }
}

/// The tasks of one importance, or with null those that wait for another
/// one, whatever they would be without it.
typedef FocusGroup = ({TaskImportance? importance, List<Task> tasks});

/// [tasks], the open ones, by what to do first: by importance, then by
/// priority, where none counts as medium, then the earlier deadline, or the
/// planned start of a task without one, then the newer task. The waiting
/// ones are last. Groups without a task are left out.
List<FocusGroup> groupByImportance(Iterable<Task> tasks, DateTime now) {
  final groups = <TaskImportance?, List<Task>>{
    for (final importance in TaskImportance.values) importance: [],
    null: [],
  };
  final importances = <Task, TaskImportance>{};
  for (final task in tasks) {
    final importance = importances[task] = TaskImportance.of(task, now);
    groups[tasksWaitedFor(task).isEmpty ? importance : null]!.add(task);
  }
  int byWhatFirst(Task a, Task b) {
    final byImportance = importances[a]!.index.compareTo(importances[b]!.index);
    if (byImportance != 0) return byImportance;
    final byPriority = _weight(b).compareTo(_weight(a));
    if (byPriority != 0) return byPriority;
    final byDate = _earlierFirst(_dateOf(a), _dateOf(b));
    return byDate != 0 ? byDate : b.id.compareTo(a.id);
  }

  return [
    for (final MapEntry(key: importance, value: tasks) in groups.entries)
      if (tasks.isNotEmpty)
        (importance: importance, tasks: tasks..sort(byWhatFirst)),
  ];
}

int _weight(Task task) => switch (task.priority) {
  TaskPriority.unset => TaskPriority.medium.index,
  final priority => priority.index,
};

int _earlierFirst(DateTime? a, DateTime? b) => switch ((a, b)) {
  (null, null) => 0,
  (null, _) => 1,
  (_, null) => -1,
  (final a?, final b?) => a.compareTo(b),
};

/// The deadline, else the planned start. A deadline stored as a midnight
/// holds for that whole day, so it comes after those with a time on it.
DateTime? _dateOf(Task task) {
  final due = task.dueDate?.toLocal();
  if (due == null) return TaskPlan.of(task)?.start;
  return due.hour == 0 && due.minute == 0
      ? DateTime(due.year, due.month, due.day, 23, 59)
      : due;
}

DateTime _dayOf(DateTime moment) {
  final local = moment.toLocal();
  return DateTime(local.year, local.month, local.day);
}

/// In UTC, where every day has 24 hours.
int _daysBetween(DateTime from, DateTime to) => DateTime.utc(
  to.year,
  to.month,
  to.day,
).difference(DateTime.utc(from.year, from.month, from.day)).inDays;
