import 'package:vikunja_domain/vikunja_domain.dart';

/// What a timer books its time on.
typedef TimerTarget = ({int? taskId, int? projectId, String comment});

TimerTarget timerOnTask(int taskId) =>
    (taskId: taskId, projectId: null, comment: '');

/// The quick timers to offer on the page of [projectId], which then gets the
/// time: its own first, then those for any project, each title once. Without
/// a project all of them, except for those of a project that is not among
/// [projectIds], such as one in the bin.
List<TimerTarget> quickTimerTargets(
  List<QuickTimer> timers, {
  required Set<int> projectIds,
  int? projectId,
}) {
  if (projectId == null) {
    return [
      for (final timer in timers)
        if (timer.projectId == null || projectIds.contains(timer.projectId))
          (taskId: null, projectId: timer.projectId, comment: timer.title),
    ];
  }
  final titles = {
    for (final timer in timers)
      if (timer.projectId == projectId) timer.title,
    for (final timer in timers)
      if (timer.projectId == null) timer.title,
  };
  return [
    for (final title in titles)
      (taskId: null, projectId: projectId, comment: title),
  ];
}

/// Whether [running] is a timer on [target]. On a task its comment does not
/// matter: a task has one timer.
bool isTimerOn(TimeEntry? running, TimerTarget target) =>
    running != null &&
    running.taskId == target.taskId &&
    (target.taskId != null ||
        running.projectId == target.projectId &&
            running.comment == target.comment);
