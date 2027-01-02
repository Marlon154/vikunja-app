import 'package:meta/meta.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/src/lists/task_day.dart';
import 'package:vikunja_logic/src/lists/task_order.dart';
import 'package:vikunja_logic/src/time/date_range_preset.dart';

/// What Upcoming shows, each part ordered like the web's request
/// ([compareByDueDate]), a task listed by its plan by that date.
@immutable
final class UpcomingSelection {
  const new({
    this.overdue = const [],
    this.inRange = const [],
    this.withoutDueDate = const [],
    this.plannedAt = const {},
  });

  /// The overdue open tasks; empty unless asked for. A task here
  /// is never repeated in [inRange].
  final List<Task> overdue;

  /// Open tasks due inside the range ([DateRange.contains]) or planned on
  /// one of its days.
  final List<Task> inRange;

  /// Open tasks without a due date and a plan; empty unless asked for.
  final List<Task> withoutDueDate;

  /// By task id, the moment that lists a task of [inRange] by its plan
  /// ([TaskDay]); the others are there by their due date.
  final Map<int, DateTime> plannedAt;

  /// The moment that lists [task], which is in [overdue] or [inRange].
  DateTime dateOf(Task task) => plannedAt[task.id] ?? task.dueDate!;
}

/// The web's Upcoming filter (`done = false && due_date < to && due_date >
/// from`, include-nulls for tasks without a date) evaluated on [tasks],
/// with three differences: with [showOverdue] every overdue open task goes
/// to the pinned overdue part instead of the web's dropped lower bound, a
/// range that [DateRange.includesFrom] holds a task due at its start, and a
/// task also shows on the day it is planned for ([TaskDay]), then not again
/// on the one it is due. A due date without a time counts for its whole day.
/// Done tasks are ignored; [tasks] may hold them.
UpcomingSelection selectUpcoming(
  Iterable<Task> tasks, {
  required DateRange range,
  required DateTime now,
  required bool showOverdue,
  required bool showWithoutDueDate,
}) {
  final overdue = <Task>[];
  final inRange = <Task>[];
  final withoutDueDate = <Task>[];
  final plannedAt = <int, DateTime>{};
  for (final task in tasks) {
    if (task.done) continue;
    final day = TaskDay.of(task, now);
    if (day.reason == TaskDayReason.none) {
      if (showWithoutDueDate) withoutDueDate.add(task);
      continue;
    }
    if (day.reason == TaskDayReason.overdue && showOverdue) {
      overdue.add(task);
      continue;
    }
    final due = task.dueDate;
    final isDue =
        due != null &&
        (range.contains(due) || task.isDueAllDay && _reaches(range, due));
    final planned = TaskPlan.of(task)?.listedAt(now);
    final isPlanned = planned != null && _reaches(range, planned);
    if (isPlanned && (day.isByPlan || !isDue)) {
      plannedAt[task.id] = planned;
      inRange.add(task);
    } else if (isDue) {
      inRange.add(task);
    }
  }
  List<Task> sorted(List<Task> part) => List.unmodifiable(
    part..sort(
      (a, b) => compareByDate(
        a,
        plannedAt[a.id] ?? a.dueDate,
        b,
        plannedAt[b.id] ?? b.dueDate,
      ),
    ),
  );
  return UpcomingSelection(
    overdue: sorted(overdue),
    inRange: sorted(inRange),
    withoutDueDate: sorted(withoutDueDate),
    plannedAt: Map.unmodifiable(plannedAt),
  );
}

/// Whether [range] ends after [at] and starts before its day is over: what
/// was planned for this morning is still in a range that starts now.
bool _reaches(DateRange range, DateTime at) {
  final local = at.toLocal();
  final nextDay = DateTime(local.year, local.month, local.day + 1);
  return at.isBefore(range.to) && range.from.isBefore(nextDay);
}
