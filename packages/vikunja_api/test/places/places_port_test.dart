import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vikunja_api/src/dto/task_codec.dart';
import 'package:vikunja_api/vikunja_api.dart';
import 'package:vikunja_domain/vikunja_domain.dart';

import '../helpers/fake_http_adapter.dart';
import '../helpers/server_connection.dart';
import '../helpers/task_json.dart';

// The answers are those of the fork's server.
const _v2 = '$testServerRoot/api/v2';
const Map<String, Object> _supermarketJson = {
  'id': 1,
  'title': 'Supermarket',
  'spots': [
    {
      'address': 'Hauptstr. 1',
      'latitude': 49.4,
      'longitude': 7.7,
      'radius': 300,
    },
  ],
  'created': '2026-12-31T21:53:12Z',
  'updated': '2026-12-31T21:53:12Z',
};
const _spot = PlaceSpot(
  latitude: 49.4,
  longitude: 7.7,
  address: 'Hauptstr. 1',
  radius: 300,
);
final _supermarket = Place(id: 1, title: 'Supermarket', spots: const [_spot]);

final ServerConnection _fork = testConnection(forkFeatures: {'places'});

PlacesPort _port(Dio dio) => createPlacesPort(dio: dio, connection: _fork);

FakeRoute _byMethod(Map<String, FakeRoute> routes) =>
    (request) => (routes[request.method] ?? refused)(request);

FakeRoute _error(int status, [int? code]) =>
    json({'title': 'Error', 'status': status, 'code': ?code}, status: status);

List<String> _calls(Dio dio) => [
  for (final request in adapterOf(dio).requests)
    '${request.method} ${request.uri.path}',
];

void main() {
  test("the user's places come with their spots", () async {
    final dio = fakeDio({
      '$_v2/places?page=1&per_page=50': json({
        'items': [
          _supermarketJson,
          {'id': 2, 'title': 'Work', 'spots': <Object>[]},
        ],
        'total': 2,
        'page': 1,
        'per_page': 50,
        'total_pages': 1,
      }),
    });
    expect(await _port(dio).list(), [
      _supermarket,
      Place(id: 2, title: 'Work'),
    ]);
  });

  test('a new place and a change send the whole place', () async {
    final dio = fakeDio({
      '$_v2/places': json(_supermarketJson, status: 201),
      '$_v2/places/1': json(_supermarketJson),
    });
    expect(await _port(dio).create('Supermarket', const [_spot]), _supermarket);
    expect(await _port(dio).update(1, 'Market', const []), _supermarket);

    expect(_calls(dio), ['POST /api/v2/places', 'PUT /api/v2/places/1']);
    expect(adapterOf(dio).decodedBodies, [
      {'title': 'Supermarket', 'spots': _supermarketJson['spots']},
      {'title': 'Market', 'spots': <Object>[]},
    ]);
  });

  test('a place already gone is deleted', () async {
    final dio = fakeDio({'$_v2/places/1': _error(404, 21001)});
    await _port(dio).delete(1);
    expect(_calls(dio), ['DELETE /api/v2/places/1']);
  });

  test('a place already on the task is attached', () async {
    final dio = fakeDio({'$_v2/tasks/42/places': _error(400, 21003)});
    await _port(dio).attach(42, 1);
    expect(adapterOf(dio).decodedBodies, [
      {'place_id': 1},
    ]);

    final gone = fakeDio({'$_v2/tasks/42/places': _error(404, 21001)});
    await expectLater(_port(gone).attach(42, 1), throwsA(isA<NotFound>()));
  });

  test('a refused detach counts as done when the task is without the place, '
      'and as refused when not', () async {
    Dio answering(List<Object> places) => fakeDio({
      '$_v2/tasks/42/places/1': _error(403),
      '$_v2/tasks/42': json({...taskJson(42), 'places': places}),
    });
    await _port(answering(const [])).detach(42, 1);
    await expectLater(
      _port(
        answering(const [
          {'id': 1, 'title': 'Supermarket'},
        ]),
      ).detach(42, 1),
      throwsA(isA<Forbidden>()),
    );
  });

  test('the address search posts the text, which stays out of the address '
      'of the request', () async {
    final dio = fakeDio({
      '$_v2/places/search': json({
        'results': [
          {'address': 'Hauptstr. 1', 'latitude': 49.4, 'longitude': 7.7},
        ],
      }),
    });
    expect(await _port(dio).search('hauptstr'), const [
      PlaceMatch(address: 'Hauptstr. 1', latitude: 49.4, longitude: 7.7),
    ]);
    expect(adapterOf(dio).decodedBodies, [
      {'query': 'hauptstr'},
    ]);
  });

  test("a task's places are read by title, none without", () {
    expect(
      parseTask({
        ...taskJson(42),
        'places': [
          {'id': 1, 'title': 'Supermarket'},
        ],
      }).places,
      const [TaskPlace(id: 1, title: 'Supermarket')],
    );
    expect(parseTask(taskJson(42)).places, isEmpty);
    expect(parseTask({...taskJson(42), 'places': null}).places, isEmpty);
  });

  test("a server with places answers a task's change without them, so the "
      'task is read back', () async {
    Dio changing() => fakeDio({
      '$_v2/tasks/42': _byMethod({
        'PATCH': json(taskJson(42)),
        'GET': json({
          ...taskJson(42),
          'places': [
            {'id': 1, 'title': 'Supermarket'},
          ],
        }),
      }),
    });
    const change = TaskChanges(title: 'Milk');
    final dio = changing();
    final task = await createWriteClient(
      dio: dio,
      connection: _fork,
    ).tasks.update(42, change);
    expect(task.places, const [TaskPlace(id: 1, title: 'Supermarket')]);

    final upstream = changing();
    await createWriteClient(
      dio: upstream,
      connection: testConnection(),
    ).tasks.update(42, change);
    expect(_calls(upstream), ['PATCH /api/v2/tasks/42']);
  });
}
