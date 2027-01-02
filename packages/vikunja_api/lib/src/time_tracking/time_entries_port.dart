import 'package:dio/dio.dart';
import 'package:vikunja_api/src/time_tracking/time_entries_api.dart';
import 'package:vikunja_domain/vikunja_domain.dart';

/// The user's running timer, on `/api/v2` only: ask it only of a server with
/// `Capability.timeTracking`. The server refuses a link share.
abstract interface class TimeEntriesPort {
  /// The timer of [userId], who is the signed-in user; null while none runs.
  Future<TimeEntry?> running(int userId);

  /// Starts a timer by the server's clock, which ends the one before. Not
  /// idempotent. At most one of [taskId] and [projectId].
  Future<TimeEntry> start({int? taskId, int? projectId, String comment = ''});

  /// Ends the running timer. None running is no failure.
  Future<void> stop();
}

/// Over [dio] and [connection] like `createTeamsPort`.
TimeEntriesPort createTimeEntriesPort({
  required Dio dio,
  required ServerConnection connection,
}) => TimeEntriesApi(dio: dio, connection: connection);
