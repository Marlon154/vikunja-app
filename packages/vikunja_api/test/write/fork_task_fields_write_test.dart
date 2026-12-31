import 'package:flutter_test/flutter_test.dart';
import 'package:vikunja_api/src/dto/task_codec.dart';
import 'package:vikunja_api/vikunja_api.dart';
import 'package:vikunja_domain/vikunja_domain.dart';

import '../helpers/fake_http_adapter.dart';
import '../helpers/server_connection.dart';
import '../helpers/task_json.dart';

void main() {
  const monWedFri = CalendarRepeat(
    unit: .weekday,
    weekdays: 0x2a,
    subtasks: .keep,
  );
  final change = TaskChanges(
    repeatAfter: monWedFri.approximateAfter,
    repeatMode: monWedFri.approximateMode,
    calendarRepeat: monWedFri,
    duration: const Duration(minutes: 90),
  );
  final newTask = NewTask(
    projectId: 1,
    title: 'Gym',
    repeatAfter: monWedFri.approximateAfter,
    repeatMode: monWedFri.approximateMode,
    calendarRepeat: monWedFri,
    duration: const Duration(minutes: 90),
  );
  const rule = {
    'repeat_unit': 'weekday',
    'repeat_interval': 1,
    'repeat_weekdays': 0x2a,
    'repeat_from_completion': false,
    'repeat_subtasks': 'keep',
  };

  Future<Map<String, Object?>> sent(
    Future<Object?> Function(VikunjaWriteClient client) write, {
    required ServerConnection connection,
  }) async {
    final answer = json(taskJson(42));
    final dio = fakeDio({
      for (final api in ['v1', 'v2'])
        for (final path in ['tasks/42', 'projects/1/tasks'])
          '$testServerRoot/api/$api/$path': answer,
    });
    await write(createWriteClient(dio: dio, connection: connection));
    return adapterOf(dio).decodedBodies.first! as Map<String, Object?>;
  }

  test('a server with calendar repeats and durations gets the exact rule '
      'without its approximation', () async {
    final fork = testConnection(
      version: const ServerVersion(2, 9, 1),
      forkFeatures: {'calendar_repeats', 'task_duration'},
    );

    expect(
      await sent((client) => client.tasks.update(42, change), connection: fork),
      {...rule, 'duration': 5400},
    );
    final created = await sent(
      (client) => client.tasks.create(newTask),
      connection: fork,
    );
    expect(created, containsPair('duration', 5400));
    expect({for (final key in rule.keys) key: created[key]}, rule);
    expect(created, isNot(contains('repeat_after')));
    expect(created, isNot(contains('repeat_mode')));
  });

  test('removing a repeat goes through the old fields, which such a server '
      'reads too', () async {
    expect(
      await sent(
        (client) => client.tasks.update(
          42,
          const TaskChanges(
            repeatAfter: Duration.zero,
            repeatMode: RepeatMode.afterAmount,
            duration: Duration.zero,
          ),
        ),
        connection: testConnection(
          forkFeatures: {'calendar_repeats', 'task_duration'},
        ),
      ),
      {'repeat_after': 0, 'repeat_mode': 0, 'duration': 0},
    );
  });

  for (final (name, connection) in [
    ('another server', testConnection()),
    (
      'the fork behind a proxy that hides /api/v2',
      testConnection(
        hasV2: false,
        forkFeatures: {'calendar_repeats', 'task_duration'},
      ),
    ),
  ]) {
    test('$name gets only the approximation, and no duration', () async {
      final created = await sent(
        (client) => client.tasks.create(newTask),
        connection: connection,
      );
      expect(created, containsPair('repeat_after', 86400));
      expect(created, containsPair('repeat_mode', 0));
      for (final field in [...rule.keys, 'duration']) {
        expect(created, isNot(contains(field)));
      }
    });
  }

  test('an update for another server leaves the duration out', () async {
    expect(
      await sent(
        (client) => client.tasks.update(42, change),
        connection: testConnection(),
      ),
      {'repeat_after': 86400, 'repeat_mode': 0},
    );
  });

  test('reads the duration, none being zero', () {
    expect(
      parseTask(taskJson(1, overrides: {'duration': 2700})).duration,
      const Duration(minutes: 45),
    );
    expect(parseTask(taskJson(1)).duration, Duration.zero);
  });
}
