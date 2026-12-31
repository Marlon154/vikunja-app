import 'dart:math' as math;

import 'package:meta/meta.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/src/lists/task_day.dart';

const int _minutesPerDay = 24 * 60;

/// The tasks of one local calendar day as the planner shows them: what is
/// due, what takes the whole day, and what has a time.
@immutable
final class PlannerDay {
  const new({
    required this.day,
    this.deadlines = const [],
    this.allDay = const [],
    this.slots = const [],
  });

  /// A slot takes the room of at least [minMinutes], so that a short one can
  /// still be read and tapped; those that would then cover each other are
  /// side by side.
  factory of(Iterable<Task> tasks, DateTime day, {int minMinutes = 30}) {
    final local = day.toLocal();
    final first = DateTime(local.year, local.month, local.day);
    final next = DateTime(local.year, local.month, local.day + 1);
    final deadlines = <Task>[];
    final allDay = <Task>[];
    final placed = <_Placed>[];
    for (final task in tasks) {
      final due = task.dueDate?.toLocal();
      if (due != null && !due.isBefore(first) && due.isBefore(next)) {
        deadlines.add(task);
      }
      final plan = TaskPlan.of(task);
      if (plan == null ||
          plan.firstDay.isAfter(first) ||
          plan.lastDay.isBefore(first)) {
        continue;
      }
      final startsBefore = plan.start.isBefore(first);
      final endsAfter = plan.end.isAfter(next);
      if (plan.isAllDay || startsBefore && !plan.end.isBefore(next)) {
        allDay.add(task);
      } else {
        placed.add(
          _Placed(
            task: task,
            plan: plan,
            start: startsBefore ? 0 : _minuteOf(plan.start),
            end: plan.end.isBefore(next) ? _minuteOf(plan.end) : _minutesPerDay,
            startsBefore: startsBefore,
            endsAfter: endsAfter,
            minMinutes: minMinutes,
          ),
        );
      }
    }
    deadlines.sort((a, b) => a.dueDate!.compareTo(b.dueDate!));
    return PlannerDay(
      day: first,
      deadlines: List.unmodifiable(deadlines),
      allDay: List.unmodifiable(allDay),
      slots: List.unmodifiable(_sideBySide(placed)),
    );
  }

  /// Local midnight.
  final DateTime day;

  /// The tasks due on the day, the earliest first.
  final List<Task> deadlines;

  /// The tasks planned for the whole day.
  final List<Task> allDay;

  /// By their start.
  final List<PlannerSlot> slots;

  /// The time that is taken: slots at the same time count once.
  Duration get planned {
    var minutes = 0;
    var until = 0;
    for (final slot in slots) {
      minutes += math.max(0, slot.end - math.max(slot.start, until));
      until = math.max(until, slot.end);
    }
    return Duration(minutes: minutes);
  }

  /// The minute at which the next [minutes] are free, from [from] and up to
  /// [until], in steps of [step]; null where nothing is that long. Done
  /// tasks take no time.
  int? freeFrom(
    int from, {
    required int minutes,
    required int until,
    int step = 1,
  }) {
    int stepped(int minute) => (minute / step).ceil() * step;
    var start = stepped(from);
    for (final slot in slots) {
      if (slot.task.done || slot.end <= start) continue;
      if (slot.start >= start + minutes) break;
      start = stepped(slot.end);
    }
    return start + minutes <= until ? start : null;
  }
}

/// A task at its time of a day, in minutes since midnight by the clock.
@immutable
final class PlannerSlot {
  const new({
    required this.task,
    required this.plan,
    required this.start,
    required this.end,
    required this.top,
    required this.bottom,
    required this.column,
    required this.columns,
    required this.startsBefore,
    required this.endsAfter,
  });

  final Task task;
  final TaskPlan plan;

  /// The part of the plan on this day.
  final int start;
  final int end;

  /// The room it takes, at least the least a slot is given.
  final int top;
  final int bottom;

  /// Its place among [columns] side by side.
  final int column;
  final int columns;

  /// The plan began on an earlier day, or runs into the next one.
  final bool startsBefore;
  final bool endsAfter;
}

final class _Placed {
  new({
    required this.task,
    required this.plan,
    required this.start,
    required this.end,
    required this.startsBefore,
    required this.endsAfter,
    required int minMinutes,
  }) : top = math.min(start, _minutesPerDay - minMinutes),
       bottom = math.max(
         end,
         math.min(start, _minutesPerDay - minMinutes) + minMinutes,
       );

  final Task task;
  final TaskPlan plan;
  final int start;
  final int end;
  final int top;
  final int bottom;
  final bool startsBefore;
  final bool endsAfter;
  int column = 0;
}

/// Gives slots that touch the same time columns of their own; each group of
/// them shares the width evenly.
List<PlannerSlot> _sideBySide(List<_Placed> placed) {
  placed.sort((a, b) {
    final byTop = a.top.compareTo(b.top);
    if (byTop != 0) return byTop;
    final longerFirst = b.bottom.compareTo(a.bottom);
    return longerFirst != 0 ? longerFirst : a.task.id.compareTo(b.task.id);
  });
  final slots = <PlannerSlot>[];
  var group = <_Placed>[];
  final columnEnds = <int>[];
  void close() {
    for (final entry in group) {
      slots.add(
        PlannerSlot(
          task: entry.task,
          plan: entry.plan,
          start: entry.start,
          end: entry.end,
          top: entry.top,
          bottom: entry.bottom,
          column: entry.column,
          columns: columnEnds.length,
          startsBefore: entry.startsBefore,
          endsAfter: entry.endsAfter,
        ),
      );
    }
    group = [];
    columnEnds.clear();
  }

  for (final entry in placed) {
    if (columnEnds.isNotEmpty && columnEnds.every((end) => end <= entry.top)) {
      close();
    }
    final free = columnEnds.indexWhere((end) => end <= entry.top);
    if (free == -1) {
      entry.column = columnEnds.length;
      columnEnds.add(entry.bottom);
    } else {
      entry.column = free;
      columnEnds[free] = entry.bottom;
    }
    group.add(entry);
  }
  close();
  return slots;
}

int _minuteOf(DateTime moment) {
  final local = moment.toLocal();
  return local.hour * 60 + local.minute;
}
