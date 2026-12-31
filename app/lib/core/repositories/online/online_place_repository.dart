import 'package:vikunja_api/vikunja_api.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_mobile/core/db/app_database.dart';
import 'package:vikunja_mobile/core/repositories/place_repository.dart';
import 'package:vikunja_mobile/core/settings/places_json.dart';
import 'package:vikunja_mobile/core/sync/sync_checkpoint.dart';

final class OnlinePlaceRepository implements PlaceRepository {
  new(this._db, this._port);

  final AppDatabase _db;
  final PlacesPort _port;

  @override
  Stream<List<Place>?> watchAll() => _db.syncStateDao
      .watchValue(SyncStateKeys.places)
      .distinct()
      .map(decodePlaces);

  @override
  Future<List<Place>> refresh() async {
    final places = _sorted(await _port.list());
    final titles = {for (final place in places) place.id: place.title};
    await _db.transaction(() async {
      await _store(places);
      await _db.tasksDao.changePlaces(
        (onTask) => [
          for (final place in onTask)
            TaskPlace(id: place.id, title: titles[place.id] ?? place.title),
        ],
      );
    });
    return places;
  }

  @override
  Future<Place> create(String title, List<PlaceSpot> spots) async {
    final created = await _port.create(_checked(title, spots), spots);
    await _replace(created.id, created);
    return created;
  }

  @override
  Future<Place> update(int id, String title, List<PlaceSpot> spots) async {
    final updated = await _port.update(id, _checked(title, spots), spots);
    await _replace(id, updated);
    return updated;
  }

  @override
  Future<void> delete(int id) async {
    await _port.delete(id);
    await _replace(id, null);
  }

  @override
  Future<void> attach(int taskId, Place place) async {
    await _port.attach(taskId, place.id);
    await _db.tasksDao.changePlaces(
      taskId: taskId,
      (places) => [
        for (final other in places)
          if (other.id != place.id) other,
        place.reference,
      ],
    );
  }

  @override
  Future<void> detach(int taskId, int placeId) async {
    await _port.detach(taskId, placeId);
    await _db.tasksDao.changePlaces(
      taskId: taskId,
      (places) => [
        for (final place in places)
          if (place.id != placeId) place,
      ],
    );
  }

  @override
  Future<List<PlaceMatch>> search(String query) => _port.search(query);

  static String _checked(String title, List<PlaceSpot> spots) {
    if (!isPlaceTitle(title)) {
      throw ArgumentError.value(title, 'title', 'is no title of a place');
    }
    if (spots.length > Place.maxSpots) {
      throw ArgumentError.value(spots.length, 'spots', 'are too many');
    }
    return title.trim();
  }

  /// Stores [place] in place of the one with [id], null for none, in the
  /// list and on the tasks here.
  Future<void> _replace(int id, Place? place) => _db.transaction(() async {
    final stored = decodePlaces(
      (await _db.syncStateDao.readAll())[SyncStateKeys.places],
    );
    // Before the first read, one place would pass for the whole list.
    if (stored != null) {
      await _store(
        _sorted([
          for (final other in stored)
            if (other.id != id) other,
          ?place,
        ]),
      );
    }
    await _db.tasksDao.changePlaces(
      (places) => [
        for (final onTask in places)
          if (onTask.id != id) onTask else ?place?.reference,
      ],
    );
  });

  Future<void> _store(List<Place> places) =>
      _db.syncStateDao.write({SyncStateKeys.places: encodePlaces(places)});

  static List<Place> _sorted(List<Place> places) => [...places]
    ..sort((a, b) {
      final byTitle = a.title.toLowerCase().compareTo(b.title.toLowerCase());
      return byTitle != 0 ? byTitle : a.id.compareTo(b.id);
    });
}
