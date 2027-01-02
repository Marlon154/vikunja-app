import 'package:vikunja_api/vikunja_api.dart';
import 'package:vikunja_domain/vikunja_domain.dart';

/// The server's running timer. Each call is added to [calls]; [failure] is
/// thrown instead while set, with nothing changed.
final class FakeTimeEntriesPort implements TimeEntriesPort {
  TimeEntry? entry;
  Object? failure;
  final List<String> calls = [];

  /// When a timer started here begins, as the server's clock has it.
  DateTime startsAt = DateTime.utc(2027, 1, 2, 9);

  void _call(String call) {
    calls.add(call);
    if (failure case final failure?) {
      Error.throwWithStackTrace(failure, StackTrace.current);
    }
  }

  @override
  Future<TimeEntry?> running(int userId) async {
    _call('running');
    return entry;
  }

  @override
  Future<TimeEntry> start({
    int? taskId,
    int? projectId,
    String comment = '',
  }) async {
    _call('start task $taskId project $projectId $comment'.trim());
    return entry = TimeEntry(
      id: calls.length,
      start: startsAt,
      taskId: taskId,
      projectId: projectId,
      comment: comment,
    );
  }

  @override
  Future<void> stop() async {
    _call('stop');
    entry = null;
  }
}
