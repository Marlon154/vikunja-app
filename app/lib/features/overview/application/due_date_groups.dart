import 'package:flutter/foundation.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/vikunja_logic.dart';

enum DueGroup {
  overdue,
  today,
  nextSevenDays,
  later,
  noDate,

  // The sections of Focus.
  needsYou,
  comingUp,
  waiting,
}

@immutable
final class DueSection {
  const new(this.group, this.tasks);

  final DueGroup group;
  final List<Task> tasks;
}

/// Splits the open tasks into the overview's sections by the device's local
/// calendar at [now], each by its deadline or its plan ([TaskDay]). Only
/// sections with tasks are returned, in [DueGroup] order. [tasks] in the
/// order of their due dates, as [byDate] says, are in the order of the
/// dates that list them within a section, else they keep their order. A
/// done task, one marked done here while its Undo is offered, stays in the
/// section it had while open. With [waitingLast] the tasks that wait for
/// another one end each section ([tasksWaitedFor]).
List<DueSection> groupTasksByDate(
  List<Task> tasks,
  DateTime now, {
  bool byDate = false,
  bool waitingLast = false,
}) {
  final local = now.toLocal();
  final tomorrow = DateTime(local.year, local.month, local.day + 1);
  final afterSevenDays = DateTime(local.year, local.month, local.day + 8);
  final groups = {
    for (final group in DueGroup.values) group: <(Task, DateTime?)>[],
  };
  for (final task in tasks) {
    final TaskDay(:reason, :at) = TaskDay.of(task, now);
    final group = switch (reason) {
      TaskDayReason.none => DueGroup.noDate,
      TaskDayReason.overdue => DueGroup.overdue,
      _ when at!.isBefore(tomorrow) => DueGroup.today,
      _ when at.isBefore(afterSevenDays) => DueGroup.nextSevenDays,
      _ => DueGroup.later,
    };
    groups[group]!.add((task, at));
  }
  List<Task> tasksOf(List<(Task, DateTime?)> entries) {
    final ordered = [
      for (final (task, _) in byDate ? _inOrder(entries) : entries) task,
    ];
    return waitingLast ? waitingTasksLast(ordered) : ordered;
  }

  return [
    for (final MapEntry(key: group, value: entries) in groups.entries)
      if (entries.isNotEmpty) DueSection(group, tasksOf(entries)),
  ];
}

/// Splits the open tasks into the sections of Focus, each in the order of
/// [groupByImportance]: what needs the user today, what the next days bring,
/// the rest, and what waits for another task.
List<DueSection> groupTasksForFocus(List<Task> tasks, DateTime now) {
  final sections = <DueGroup, List<Task>>{};
  for (final (:importance, :tasks) in groupByImportance(tasks, now)) {
    final group = switch (importance) {
      .doNow || .overdue || .today => DueGroup.needsYou,
      .soon || .urgent || .thisWeek => DueGroup.comingUp,
      .later => DueGroup.later,
      null => DueGroup.waiting,
    };
    (sections[group] ??= []).addAll(tasks);
  }
  return [
    for (final MapEntry(key: group, value: tasks) in sections.entries)
      DueSection(group, tasks),
  ];
}

/// Stable, so that tasks of the same moment keep their order.
List<(Task, DateTime?)> _inOrder(List<(Task, DateTime?)> entries) {
  if (entries.first.$2 == null) return entries;
  final sorted = [...entries];
  mergeSort(sorted, compare: (a, b) => a.$2!.compareTo(b.$2!));
  return sorted;
}
