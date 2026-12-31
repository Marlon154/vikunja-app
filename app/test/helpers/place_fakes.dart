import 'dart:async';

import 'package:vikunja_api/vikunja_api.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/vikunja_logic.dart';
import 'package:vikunja_mobile/core/links/map_opener.dart';
import 'package:vikunja_mobile/core/platform/device_position.dart';
import 'package:vikunja_mobile/core/repositories/place_repository.dart';

/// The server's places as both fakes hold them. Each call is added to
/// [calls] first (`list`, `create Market`, `attach 3 1`, …); [beforeCall] can
/// hold it, and the entry of [failures] for the method name is thrown instead
/// while set, with nothing changed.
mixin _Places {
  List<Place> places = [];
  List<PlaceMatch> matches = [];
  final Map<String, Object> failures = {};
  final List<String> calls = [];
  Future<void> Function(String call)? beforeCall;

  Future<void> call(String method, [Object detail = '']) async {
    calls.add('$method $detail'.trim());
    await beforeCall?.call(calls.last);
    if (failures[method] case final failure?) {
      Error.throwWithStackTrace(failure, StackTrace.current);
    }
  }

  Place added(String title, List<PlaceSpot> spots) {
    final ids = [0, for (final place in places) place.id]..sort();
    final place = Place(id: ids.last + 1, title: title, spots: spots);
    places = [...places, place];
    return place;
  }

  Place changed(int id, String title, List<PlaceSpot> spots) {
    final place = Place(id: id, title: title, spots: spots);
    places = [
      for (final other in places)
        if (other.id == id) place else other,
    ];
    return place;
  }

  void removed(int id) => places = [
    for (final place in places)
      if (place.id != id) place,
  ];
}

final class FakePlacesPort with _Places implements PlacesPort {
  @override
  Future<List<Place>> list() async {
    await call('list');
    return places;
  }

  @override
  Future<Place> create(String title, List<PlaceSpot> spots) async {
    await call('create', title);
    return added(title, spots);
  }

  @override
  Future<Place> update(int id, String title, List<PlaceSpot> spots) async {
    await call('update', '$id $title');
    return changed(id, title, spots);
  }

  @override
  Future<void> delete(int id) async {
    await call('delete', id);
    removed(id);
  }

  @override
  Future<void> attach(int taskId, int placeId) =>
      call('attach', '$taskId $placeId');

  @override
  Future<void> detach(int taskId, int placeId) =>
      call('detach', '$taskId $placeId');

  @override
  Future<List<PlaceMatch>> search(String query) async {
    await call('search', query);
    return matches;
  }
}

/// [stored] is what the device keeps, null until the first refresh.
final class FakePlaceRepository with _Places implements PlaceRepository {
  new({List<Place> places = const [], this.stored}) {
    this.places = places;
  }

  List<Place>? stored;
  final _changes = StreamController<void>.broadcast(sync: true);

  void _store() {
    stored = places;
    _changes.add(null);
  }

  @override
  Stream<List<Place>?> watchAll() => Stream.multi((listener) {
    listener.addSync(stored);
    final changes = _changes.stream.listen((_) => listener.addSync(stored));
    listener.onCancel = changes.cancel;
  });

  @override
  Future<List<Place>> refresh() async {
    await call('refresh');
    _store();
    return places;
  }

  @override
  Future<Place> create(String title, List<PlaceSpot> spots) async {
    await call('create', title);
    final place = added(title.trim(), spots);
    _store();
    return place;
  }

  @override
  Future<Place> update(int id, String title, List<PlaceSpot> spots) async {
    await call('update', '$id $title');
    final place = changed(id, title.trim(), spots);
    _store();
    return place;
  }

  @override
  Future<void> delete(int id) async {
    await call('delete', id);
    removed(id);
    _store();
  }

  @override
  Future<void> attach(int taskId, Place place) =>
      call('attach', '$taskId ${place.id}');

  @override
  Future<void> detach(int taskId, int placeId) =>
      call('detach', '$taskId $placeId');

  @override
  Future<List<PlaceMatch>> search(String query) async {
    await call('search', query);
    return matches;
  }
}

/// Answers with [position], or throws [problem] while set; [requests] counts
/// the questions.
final class FakePositionSource implements PositionSource {
  new({this.position, this.problem, this.allowed = true});

  DevicePosition? position;
  PositionProblem? problem;
  bool allowed;
  int requests = 0;
  Future<void> Function()? beforeAnswer;

  @override
  Future<bool> isAllowed() async => allowed;

  @override
  Future<DevicePosition> current() async {
    requests++;
    await beforeAnswer?.call();
    if (problem case final problem?) throw PositionFailure(problem);
    allowed = true;
    return position!;
  }
}

final class FakeMapOpener implements MapOpener {
  new({this.opens = true});

  bool opens;
  final List<(Coordinates, String)> opened = [];

  @override
  Future<bool> open(Coordinates point, {String name = ''}) async {
    opened.add((point, name));
    return opens;
  }
}

/// Metres apart along a meridian, for places around one position.
Coordinates north(Coordinates from, double metres) =>
    Coordinates(from.latitude + metres / 111195, from.longitude);

PlaceSpot spotAt(Coordinates point, {String address = '', int radius = 200}) =>
    PlaceSpot(
      latitude: point.latitude,
      longitude: point.longitude,
      address: address,
      radius: radius,
    );
