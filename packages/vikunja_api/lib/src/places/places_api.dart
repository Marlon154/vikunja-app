import 'package:dio/dio.dart';
import 'package:vikunja_api/src/dto/json_values.dart';
import 'package:vikunja_api/src/dto/place_codec.dart';
import 'package:vikunja_api/src/dto/task_codec.dart';
import 'package:vikunja_api/src/places/places_port.dart';
import 'package:vikunja_api/src/transport/all_pages.dart';
import 'package:vikunja_api/src/write/write_transport.dart';
import 'package:vikunja_domain/vikunja_domain.dart';

const _placeAlreadyOnTask = 21003;

final class PlacesApi implements PlacesPort {
  new({required Dio dio, required ServerConnection connection})
    : _transport = WriteTransport(dio, connection),
      _perPage = connection.info.maxItemsPerPage;

  final WriteTransport _transport;
  final int _perPage;

  @override
  Future<List<Place>> list() => readAllPages(
    _transport,
    '/places',
    parsePlace,
    idOf: (place) => place.id,
    perPage: _perPage,
  );

  @override
  Future<Place> create(String title, List<PlaceSpot> spots) =>
      _send('POST', '/places', encodePlace(title, spots));

  @override
  Future<Place> update(int id, String title, List<PlaceSpot> spots) =>
      _send('PUT', '/places/$id', encodePlace(title, spots));

  Future<Place> _send(
    String method,
    String path,
    Map<String, Object?> body,
  ) async => _transport.decode<Place>(
    await _transport.send(method, path, body: body),
    parsePlace,
  );

  @override
  Future<void> delete(int id) async {
    try {
      await _transport.send('DELETE', '/places/$id');
    } on NotFound {
      // Gone, which is what was asked for.
    }
  }

  @override
  Future<void> attach(int taskId, int placeId) async {
    try {
      await _transport.send(
        'POST',
        '/tasks/$taskId/places',
        body: {'place_id': placeId},
      );
    } on DomainError catch (failure) {
      if (failure.code != _placeAlreadyOnTask) rethrow;
    }
  }

  @override
  Future<void> detach(int taskId, int placeId) async {
    try {
      await _transport.send('DELETE', '/tasks/$taskId/places/$placeId');
    } on Forbidden {
      // The server answers 403 as well for a place that is not on the task,
      // as after a remove whose answer was lost.
      final task = _transport.decode(
        await _transport.send('GET', '/tasks/$taskId'),
        parseTask,
      );
      if (task.places.any((place) => place.id == placeId)) rethrow;
    }
  }

  @override
  Future<List<PlaceMatch>> search(String query) async =>
      _transport.decode<List<PlaceMatch>>(
        await _transport.send('POST', '/places/search', body: {'query': query}),
        (json) => List.unmodifiable(
          objectListOf(objectOf(json, 'matches')['results'])
              .map(parsePlaceMatch),
        ),
      );
}
