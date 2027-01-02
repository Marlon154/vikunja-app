import 'package:meta/meta.dart';

/// Time someone tracked on a task, on a project or on neither.
@immutable
final class TimeEntry {
  const new({
    required this.id,
    required this.start,
    this.end,
    this.taskId,
    this.taskTitle,
    this.projectId,
    this.comment = '',
  });

  final int id;
  final DateTime start;

  /// Null while it is a running timer.
  final DateTime? end;
  final int? taskId;

  /// Null without a task, or for one the user may not read.
  final String? taskTitle;

  /// Only where the time is on the project itself, not on one of its tasks.
  final int? projectId;
  final String comment;

  @override
  bool operator ==(Object other) =>
      other is TimeEntry &&
      other.id == id &&
      other.start == start &&
      other.end == end &&
      other.taskId == taskId &&
      other.taskTitle == taskTitle &&
      other.projectId == projectId &&
      other.comment == comment;

  @override
  int get hashCode =>
      Object.hash(id, start, end, taskId, taskTitle, projectId, comment);

  @override
  String toString() =>
      'TimeEntry($id, $start - $end, task: $taskId, project: $projectId)';
}
