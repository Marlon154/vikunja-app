import 'package:dio/dio.dart';
import 'package:vikunja_api/src/dto/time_entry_codec.dart';
import 'package:vikunja_api/src/time_tracking/time_entries_port.dart';
import 'package:vikunja_api/src/transport/all_pages.dart';
import 'package:vikunja_api/src/write/write_transport.dart';
import 'package:vikunja_domain/vikunja_domain.dart';

final class TimeEntriesApi implements TimeEntriesPort {
  new({required Dio dio, required ServerConnection connection})
    : _transport = WriteTransport(dio, connection),
      _perPage = connection.info.maxItemsPerPage;

  final WriteTransport _transport;
  final int _perPage;

  @override
  Future<TimeEntry?> running(int userId) async {
    final entries = await readAllPages(
      _transport,
      '/time-entries',
      parseTimeEntry,
      idOf: (entry) => entry.id,
      perPage: _perPage,
      // The list holds the time of everyone in the user's projects.
      query: {'filter': 'end_time = null && user_id = $userId'},
    );
    return entries.where((entry) => entry.end == null).firstOrNull;
  }

  @override
  Future<TimeEntry> start({
    int? taskId,
    int? projectId,
    String comment = '',
  }) async => _transport.decode<TimeEntry>(
    await _transport.send(
      'POST',
      '/time-entries',
      body: {'comment': comment, 'task_id': ?taskId, 'project_id': ?projectId},
    ),
    parseTimeEntry,
  );

  @override
  Future<void> stop() async {
    try {
      await _transport.send('POST', '/time-entries/timer/stop');
    } on NotFound {
      // None runs, which is what was asked for.
    }
  }
}
