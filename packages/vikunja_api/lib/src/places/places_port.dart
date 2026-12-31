import 'package:dio/dio.dart';
import 'package:vikunja_api/src/places/places_api.dart';
import 'package:vikunja_domain/vikunja_domain.dart';

/// The fork's places, on `/api/v2` only: ask it only of a server with
/// `Capability.places`. A place is its owner's alone: anyone else's is a
/// `NotFound` code 21001, as is one that is gone. Link shares have none.
abstract interface class PlacesPort {
  /// The user's own places, every page.
  Future<List<Place>> list();

  /// Not idempotent; the server allows places of the same title. Values it
  /// refuses are a `ValidationFailed` or a `DomainError` code 21002.
  Future<Place> create(String title, List<PlaceSpot> spots);

  /// Replaces the title and all spots.
  Future<Place> update(int id, String title, List<PlaceSpot> spots);

  /// Takes it off its tasks as well. One already gone is no failure.
  Future<void> delete(int id);

  /// Puts the user's own place on a task they can write. One already on it
  /// is no failure.
  Future<void> attach(int taskId, int placeId);

  /// Takes a place off a task the user can write, also someone else's. One
  /// not on it is no failure.
  Future<void> detach(int taskId, int placeId);

  /// The addresses matching [query] (3 to 200 characters), best first. The
  /// server passes the text to the geocoder its administrator chose; only
  /// with `Capability.placeSearch`.
  Future<List<PlaceMatch>> search(String query);
}

/// Over [dio] and [connection] like `createTeamsPort`.
PlacesPort createPlacesPort({
  required Dio dio,
  required ServerConnection connection,
}) => PlacesApi(dio: dio, connection: connection);
