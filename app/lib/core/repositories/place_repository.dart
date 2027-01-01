import 'package:vikunja_domain/vikunja_domain.dart';

/// The user's own places on the fork's server. Changes are online only and
/// throw their `VikunjaFailure` (offline a `NetworkFailure`); the list as
/// last read stays on the device, so that a place can be found on a map and
/// be near without a connection.
abstract interface class PlaceRepository {
  /// By title, as last read or changed here; null until the first [refresh].
  Stream<List<Place>?> watchAll();

  /// Reads the list again. Tasks here get the titles as they are now and lose
  /// the places deleted since the last read: neither changes a task for the
  /// sync.
  Future<List<Place>> refresh();

  /// A blank title, or one past `Place.maxTitleLength` code points, is an
  /// `ArgumentError`, as are more than `Place.maxSpots` spots.
  Future<Place> create(String title, List<PlaceSpot> spots);

  /// Replaces the title and all spots, checked as in [create].
  Future<Place> update(int id, String title, List<PlaceSpot> spots);

  /// Takes the place off every task as well.
  Future<void> delete(int id);

  /// Puts [place] on a task the server has.
  Future<void> attach(int taskId, Place place);

  Future<void> detach(int taskId, int placeId);

  /// The addresses matching [query], best first; only with
  /// `Capability.placeSearch`.
  Future<List<PlaceMatch>> search(String query);
}

/// Whether the server takes [title] for a place, spaces around it left out.
bool isPlaceTitle(String title) {
  final trimmed = title.trim();
  return trimmed.isNotEmpty && trimmed.runes.length <= Place.maxTitleLength;
}
