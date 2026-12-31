@Tags(['contract'])
@Timeout(Duration(minutes: 2))
library;

import 'dart:io';

import 'package:dio/dio.dart';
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
    late PlacesPort places;
    late int projectId;
    late Dio dio;
    late String jwt;

    setUpAll(() async {
      dio = contractDio();
      connection = await DioServerConnector(dio)
          .connect('http://localhost:$contractPort');
      final user = await registerAndLogin(dio, connection);
      jwt = user.jwt;
      final authenticated = createAuthenticatedDio(
        base: dio,
        connection: connection,
        tokens: StaticJwt(user.jwt),
      );
      writes = createWriteClient(dio: authenticated, connection: connection);
      places = createPlacesPort(dio: authenticated, connection: connection);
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

    test('keeps planner views, also what a view shows of other projects '
        'while the app renames it', () async {
      Future<Map<String, Object?>> request(
        String method,
        String path, {
        Object? data,
      }) async => (await seedRequest<Map<String, Object?>>(
        dio,
        connection,
        jwt,
        method,
        path,
        data: data,
        contentType: data == null ? null : 'application/merge-patch+json',
      )).data!;

      final view = await writes.views.create(
        projectId,
        const ViewDraft(title: 'My week', kind: ProjectViewKind.planner),
      );
      expect(view.kind, ProjectViewKind.planner);

      final path = '/projects/$projectId/views/${view.id}';
      await request('PATCH', path, data: {'planner_show_busy': true});
      final renamed = await writes.views.update(
        projectId,
        view.id,
        const ViewDraft(title: 'My days', kind: ProjectViewKind.planner),
      );
      expect(renamed.title, 'My days');
      expect(renamed.kind, ProjectViewKind.planner);
      expect((await request('GET', path))['planner_show_busy'], isTrue);
    });

    test('keeps places, and puts them on tasks and takes them off', () async {
      const spot = PlaceSpot(
        latitude: 49.44009,
        longitude: 7.74913,
        address: 'Main street 1',
        radius: 500,
      );
      final market = await places.create('Market', const [spot]);
      final office = await places.create('Office', const []);
      expect(market.spots, const [spot]);
      final renamed = await places.update(market.id, 'Supermarket', const [
        spot,
        PlaceSpot(latitude: -33.9, longitude: 151.2),
      ]);
      expect(renamed.spots, hasLength(2));
      expect(await places.list(), containsAll([renamed, office]));

      final task = await writes.tasks.create(
        NewTask(projectId: projectId, title: 'Milk'),
      );
      expect(task.places, isEmpty);
      for (final place in [renamed, office, renamed]) {
        await places.attach(task.id, place.id);
      }
      // The change's own answer leaves the places out.
      final changed = await writes.tasks.update(
        task.id,
        const TaskChanges(title: 'Milk and bread'),
      );
      expect(changed.title, 'Milk and bread');
      expect(
        changed.places,
        unorderedEquals([renamed.reference, office.reference]),
      );

      await places.detach(task.id, office.id);
      await places.detach(task.id, office.id);
      await places.delete(market.id);
      await places.delete(market.id);
      final left = await writes.tasks.update(
        task.id,
        const TaskChanges(title: 'Milk'),
      );
      expect(left.places, isEmpty);
      await expectLater(
        places.update(market.id, 'Gone', const []),
        throwsA(isA<VikunjaFailure>().having((e) => e.code, 'code', 21001)),
      );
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
