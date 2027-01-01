import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/vikunja_logic.dart';
import 'package:vikunja_mobile/core/db/app_database.dart';
import 'package:vikunja_mobile/core/repositories/online/online_place_repository.dart';

import '../../helpers/place_fakes.dart';
import '../../helpers/sample_data.dart';
import '../../helpers/test_database.dart';

void main() {
  const market = TaskPlace(id: 1, title: 'Market');
  const theirs = TaskPlace(id: 9, title: 'Their cellar');
  late AppDatabase db;
  late FakePlacesPort port;
  late OnlinePlaceRepository repository;

  setUp(() async {
    db = testDatabase();
    port = FakePlacesPort()
      ..places = [
        Place(
          id: 1,
          title: 'Market',
          spots: [spotAt(const Coordinates(49.4, 7.7), address: 'Main street')],
        ),
        Place(id: 2, title: 'attic'),
      ];
    repository = OnlinePlaceRepository(db, port);
    await db.tasksDao.upsertAll([
      sampleTask(id: 1, title: 'Milk', places: const [market, theirs]),
      sampleTask(id: 2, title: 'Write'),
    ], syncRunId: 'run');
  });

  Future<List<TaskPlace>?> placesOf(int id) async =>
      (await db.tasksDao.find(id))?.places;

  test(
    'the list is unknown before the first read, then kept by title',
    () async {
      expect(await repository.watchAll().first, isNull);

      await repository.refresh();

      final stored = await repository.watchAll().first;
      expect([for (final place in stored!) place.title], ['attic', 'Market']);
      expect(stored.last, port.places.first);
      expect(
        await OnlinePlaceRepository(db, FakePlacesPort()).watchAll().first,
        stored,
      );
    },
  );

  test('a read failure keeps the list', () async {
    await repository.refresh();
    port.failures['list'] = const NetworkFailure(NetworkProblem.unreachable);

    await expectLater(repository.refresh(), throwsA(isA<NetworkFailure>()));
    expect(await repository.watchAll().first, hasLength(2));
  });

  test(
    "a renamed place renames it on the tasks, but not others' places",
    () async {
      port.places = [Place(id: 1, title: 'Supermarket')];

      await repository.refresh();
      expect(await placesOf(1), [
        const TaskPlace(id: 1, title: 'Supermarket'),
        theirs,
      ]);

      await repository.update(1, ' Shop ', const []);
      expect(port.calls.last, 'update 1 Shop');
      expect(await placesOf(1), [
        const TaskPlace(id: 1, title: 'Shop'),
        theirs,
      ]);
    },
  );

  test('a place deleted elsewhere leaves the tasks, one of someone else '
      'stays', () async {
    await repository.refresh();
    port.places = [Place(id: 2, title: 'attic')];

    await repository.refresh();

    expect(await placesOf(1), [theirs]);
  });

  test('a list asked for before a change does not undo it', () async {
    await repository.refresh();
    final before = port.places;
    var reads = 0;
    port.beforeCall = (call) async {
      if (call != 'list' || ++reads > 1) return;
      await repository.create('Bakery', const []);
      // The answer is from before.
      final now = port.places;
      port.places = before;
      scheduleMicrotask(() => port.places = now);
    };

    await repository.refresh();

    expect(reads, 2);
    expect(
      [for (final place in (await repository.watchAll().first)!) place.title],
      ['attic', 'Bakery', 'Market'],
    );
  });

  test('a new place joins the list, a deleted one leaves the tasks', () async {
    await repository.refresh();

    final created = await repository.create(' Bakery', const []);
    expect(created.title, 'Bakery');
    expect(
      [for (final place in (await repository.watchAll().first)!) place.title],
      ['attic', 'Bakery', 'Market'],
    );

    await repository.delete(1);
    expect(
      [for (final place in (await repository.watchAll().first)!) place.title],
      ['attic', 'Bakery'],
    );
    expect(await placesOf(1), [theirs]);
  });

  test(
    'a place created before the first read does not pass for the list',
    () async {
      await repository.create('Bakery', const []);

      expect(await repository.watchAll().first, isNull);
    },
  );

  test('attaching and detaching change the task once the server did', () async {
    await repository.attach(2, port.places.first);
    expect(await placesOf(2), [market]);
    await repository.attach(2, port.places.first);
    expect(await placesOf(2), [market]);
    await repository.detach(1, 9);
    expect(await placesOf(1), [market]);

    port.failures['detach'] = const Forbidden();
    await expectLater(repository.detach(1, 1), throwsA(isA<Forbidden>()));
    expect(await placesOf(1), [market]);
    expect(port.calls, [
      'attach 2 1',
      'attach 2 1',
      'detach 1 9',
      'detach 1 1',
    ]);
  });

  test('a title or spots the server would refuse are not sent', () async {
    final tooMany = List.filled(
      Place.maxSpots + 1,
      spotAt(const Coordinates(0, 0)),
    );

    await expectLater(repository.create('  ', const []), throwsArgumentError);
    await expectLater(
      repository.create('a' * (Place.maxTitleLength + 1), const []),
      throwsArgumentError,
    );
    await expectLater(repository.update(1, 'a', tooMany), throwsArgumentError);
    expect(port.calls, isEmpty);
  });

  test('a sync keeps the places the server sends', () async {
    await db.tasksDao.upsertAll([
      sampleTask(id: 1, title: 'Milk', places: const [market]),
    ], syncRunId: 'next');

    expect(await placesOf(1), [market]);
  });
}
