import 'package:vikunja_api/src/dto/json_values.dart';
import 'package:vikunja_domain/vikunja_domain.dart';

TimeEntry parseTimeEntry(Object? json) {
  final map = objectOf(json, 'time entry');
  final start = dateOf(map['start_time']);
  if (start == null) throw const MalformedJson('a time entry has no start');
  return TimeEntry(
    id: requireInt(map, 'id', 'time entry'),
    start: start,
    end: dateOf(map['end_time']),
    taskId: _id(map['task_id']),
    taskTitle: switch (map['task']) {
      {'title': final String title} => title,
      _ => null,
    },
    projectId: _id(map['project_id']),
    comment: stringOr(map, 'comment', ''),
  );
}

int? _id(Object? value) => value is int && value > 0 ? value : null;
