import 'package:vikunja_domain/vikunja_domain.dart';

/// How a column shows the subtasks among its cards.
typedef ColumnSubtasks = ({
  /// The cards with a subtask in the column, which can hide it.
  Set<int> parents,

  /// The cards below a collapsed one.
  Set<int> hidden,
});

/// Which cards of a column with [tasks] show while [collapsed] tasks hide
/// what is below them. A card stays while one of its parents in the column
/// shows it, and a cycle of subtasks hides none of its own.
ColumnSubtasks columnSubtasks(List<Task> tasks, Set<int> collapsed) {
  final ids = {for (final task in tasks) task.id};
  final below = {
    for (final task in tasks)
      task.id: [
        for (final subtask in task.subtasks)
          if (subtask.id != task.id && ids.contains(subtask.id)) subtask.id,
      ],
  };
  final nested = {for (final subtasks in below.values) ...subtasks};
  Set<int> reached({required bool throughCollapsed}) {
    final seen = ids.difference(nested);
    var next = seen.toList();
    while (next.isNotEmpty) {
      next = [
        for (final id in next)
          if (throughCollapsed || !collapsed.contains(id))
            for (final subtask in below[id]!)
              if (seen.add(subtask)) subtask,
      ];
    }
    return seen;
  }

  return (
    parents: {
      for (final MapEntry(key: id, value: subtasks) in below.entries)
        if (subtasks.isNotEmpty) id,
    },
    hidden: collapsed.any(below.containsKey)
        ? reached(throughCollapsed: true)
              .difference(reached(throughCollapsed: false))
        : const {},
  );
}
