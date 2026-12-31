@Tags(['contract'])
@Timeout(Duration(minutes: 2))
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:vikunja_api/vikunja_api.dart';
import 'package:vikunja_domain/vikunja_domain.dart';

import 'helpers.dart';

// Against the fork's own server, which CI does not start: build it from the
// `prod` branch of Marlon154/vikunja and run it on the port of the contract
// tests, with the environment of test_servers/docker-compose.yaml.
final String? _skip =
    contractSkip ??
    (Platform.environment['VIKUNJA_CONTRACT_FORK'] == '1'
        ? null
        : "Set VIKUNJA_CONTRACT_FORK=1 and start the fork's server");

void main() {
  group("the fork's server", skip: _skip, () {
    late ServerConnection connection;
    late VikunjaWriteClient writes;
    late int projectId;

    setUpAll(() async {
      final dio = contractDio();
      connection = await DioServerConnector(dio)
          .connect('http://localhost:$contractPort');
      final user = await registerAndLogin(dio, connection);
      writes = createWriteClient(
        dio: createAuthenticatedDio(
          base: dio,
          connection: connection,
          tokens: StaticJwt(user.jwt),
        ),
        connection: connection,
      );
      projectId =
          (await seedRequest<Map<String, Object?>>(
                dio,
                connection,
                user.jwt,
                'POST',
                '/projects',
                data: {'title': 'Fork'},
              )).data!['id']!
              as int;
    });

    test('names what the app asks for', () {
      expect(
        [
          Capability.calendarRepeats,
          Capability.taskDuration,
          Capability.plannerViews,
          Capability.places,
        ].where((capability) => !connection.capabilities.has(capability)),
        isEmpty,
      );
    });

    TaskChanges repeating(CalendarRepeat rule) => TaskChanges(
      repeatAfter: rule.approximateAfter,
      repeatMode: rule.approximateMode,
      calendarRepeat: rule,
    );

    test('keeps every rule the editor makes, and fills in the approximation '
        'the app expects', () async {
      final task = await writes.tasks.create(
        NewTask(projectId: projectId, title: 'Gym'),
      );
      for (final rule in const [
        CalendarRepeat(unit: .hour, interval: 6),
        CalendarRepeat(unit: .day, interval: 3, fromCompletion: true),
        CalendarRepeat(unit: .week, interval: 2),
        CalendarRepeat(unit: .weekday),
        CalendarRepeat(unit: .weekday, interval: 2, weekdays: 0x2a),
        CalendarRepeat(unit: .weekday, interval: 2, weekdays: 0x20),
        CalendarRepeat(unit: .month),
        CalendarRepeat(unit: .month, interval: 3),
        CalendarRepeat(unit: .month, fromCompletion: true),
        CalendarRepeat(unit: .year, interval: 10),
      ]) {
        final stored = await writes.tasks.update(task.id, repeating(rule));
        expect(stored.calendarRepeat, rule);
        expect(stored.repeatAfter, rule.approximateAfter, reason: '$rule');
        expect(stored.repeatMode, rule.approximateMode, reason: '$rule');
      }
    });

    test('keeps a choice for the subtasks when a later rule makes none, and '
        'removes a repeat through the old fields', () async {
      final task = await writes.tasks.create(
        const CalendarRepeat(
          unit: .month,
          subtasks: .keep,
        ).asNewTask(projectId),
      );
      expect(task.calendarRepeat?.subtasks, RepeatSubtasks.keep);

      final weekly = await writes.tasks.update(
        task.id,
        repeating(const CalendarRepeat(unit: .weekday, weekdays: 0x22)),
      );
      expect(
        weekly.calendarRepeat,
        const CalendarRepeat(unit: .weekday, weekdays: 0x22, subtasks: .keep),
      );

      final removed = await writes.tasks.update(
        task.id,
        const TaskChanges(
          repeatAfter: Duration.zero,
          repeatMode: RepeatMode.afterAmount,
        ),
      );
      expect(removed.calendarRepeat, isNull);
      expect(removed.repeats, isFalse);
    });

    test('refuses more than ten years', () async {
      final task = await writes.tasks.create(
        NewTask(projectId: projectId, title: 'Comet'),
      );
      await writes.tasks.update(
        task.id,
        repeating(
          CalendarRepeat(
            unit: .month,
            interval: CalendarRepeat.maxInterval(.month),
          ),
        ),
      );
      await expectLater(
        writes.tasks.update(
          task.id,
          repeating(
            CalendarRepeat(
              unit: .month,
              interval: CalendarRepeat.maxInterval(.month) + 1,
            ),
          ),
        ),
        throwsA(isA<VikunjaFailure>().having((f) => f.code, 'code', 4047)),
      );
    });

    test('keeps a duration beside the dates and clears it with 0', () async {
      final start = DateTime.utc(2027, 1, 4, 9);
      final task = await writes.tasks.create(
        NewTask(
          projectId: projectId,
          title: 'Report',
          startDate: start,
          duration: const Duration(minutes: 90),
        ),
      );
      expect(task.duration, const Duration(minutes: 90));
      expect(task.endDate, isNull);

      final renamed = await writes.tasks.update(
        task.id,
        const TaskChanges(title: 'Report 2'),
      );
      expect(renamed.duration, const Duration(minutes: 90));

      final cleared = await writes.tasks.update(
        task.id,
        const TaskChanges(duration: Duration.zero),
      );
      expect(cleared.duration, Duration.zero);
      expect(cleared.startDate, start);
    });
  });
}

extension on CalendarRepeat {
  NewTask asNewTask(int projectId) => NewTask(
    projectId: projectId,
    title: 'Clean the kitchen',
    repeatAfter: approximateAfter,
    repeatMode: approximateMode,
    calendarRepeat: this,
  );
}
