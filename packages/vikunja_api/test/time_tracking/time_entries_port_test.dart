import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vikunja_api/vikunja_api.dart';
import 'package:vikunja_domain/vikunja_domain.dart';

import '../helpers/fake_http_adapter.dart';
import '../helpers/server_connection.dart';

const _v2 = '$testServerRoot/api/v2';
const Map<String, Object?> _onTaskJson = {
  'id': 5,
  'user': {'id': 1, 'username': 'user1'},
  'task_id': 7,
  'task': {'id': 7, 'title': 'Write the report'},
  'project_id': 0,
  'start_time': '2027-01-02T09:00:00Z',
  'end_time': null,
  'comment': '',
};
final _onTask = TimeEntry(
  id: 5,
  start: DateTime.utc(2027, 1, 2, 9),
  taskId: 7,
  taskTitle: 'Write the report',
);

TimeEntriesPort _port(Dio dio) =>
    createTimeEntriesPort(dio: dio, connection: testConnection());

Map<String, Object?> _page(List<Object?> items) => {
  'items': items,
  'total': items.length,
  'page': 1,
  'per_page': 50,
  'total_pages': 1,
};

void main() {
  for (final (what, items, expected) in [
    ('the timer that runs', [_onTaskJson], _onTask),
    ('none', <Object?>[], null),
  ]) {
    test("reads the user's own: $what", () async {
      final url = Uri.parse('$_v2/time-entries').replace(
        queryParameters: {
          'filter': 'end_time = null && user_id = 1',
          'page': '1',
          'per_page': '50',
        },
      );
      final dio = fakeDio({'$url': json(_page(items))});
      expect(await _port(dio).running(1), expected);
    });
  }

  test("starts one by the server's clock on a task, on a project or on "
      'neither', () async {
    final dio = fakeDio({'$_v2/time-entries': json(_onTaskJson, status: 201)});
    expect(await _port(dio).start(taskId: 7), _onTask);
    await _port(dio).start(projectId: 4, comment: 'Mail');
    await _port(dio).start(comment: 'Mail');

    expect(adapterOf(dio).decodedBodies, [
      {'comment': '', 'task_id': 7},
      {'comment': 'Mail', 'project_id': 4},
      {'comment': 'Mail'},
    ]);
  });

  test('stops the one that runs; none running is no failure', () async {
    final dio = fakeDio({
      '$_v2/time-entries/timer/stop': json({
        'title': 'Not Found',
        'status': 404,
      }, status: 404),
    });
    await _port(dio).stop();
    expect(adapterOf(dio).requests.single.method, 'POST');
  });

  test('a refused start is a failure', () async {
    final dio = fakeDio({
      '$_v2/time-entries': json({
        'title': 'Forbidden',
        'status': 403,
      }, status: 403),
    });
    await expectLater(_port(dio).start(taskId: 7), throwsA(isA<Forbidden>()));
  });
}
