import 'package:meta/meta.dart';

/// The fork's: a place as a task names it. Everyone who can see the task
/// gets this much; where the place is, only its owner.
@immutable
final class TaskPlace {
  const new({required this.id, required this.title});

  final int id;
  final String title;

  @override
  bool operator ==(Object other) =>
      other is TaskPlace && other.id == id && other.title == title;

  @override
  int get hashCode => Object.hash(id, title);

  @override
  String toString() => 'TaskPlace($id)';
}

/// One location of a [Place].
@immutable
final class PlaceSpot {
  const new({
    required this.latitude,
    required this.longitude,
    this.address = '',
    this.radius = defaultRadius,
  });

  /// The server's limits, the radius in metres.
  static const maxAddressLength = 500;
  static const minRadius = 25;
  static const maxRadius = 50000;
  static const defaultRadius = 200;

  final double latitude;
  final double longitude;

  /// As typed or found, may be empty.
  final String address;

  /// How far around it, in metres, the user is at the place.
  final int radius;

  PlaceSpot copyWith({String? address, int? radius}) => PlaceSpot(
    latitude: latitude,
    longitude: longitude,
    address: address ?? this.address,
    radius: radius ?? this.radius,
  );

  @override
  bool operator ==(Object other) =>
      other is PlaceSpot &&
      other.latitude == latitude &&
      other.longitude == longitude &&
      other.address == address &&
      other.radius == radius;

  @override
  int get hashCode => Object.hash(latitude, longitude, address, radius);

  /// Without the location, which stays out of logs.
  @override
  String toString() => 'PlaceSpot(radius: $radius)';
}

/// The fork's: one of the user's own places, such as "Supermarket", which
/// may be at several spots, or at none yet.
@immutable
final class Place {
  new({required this.id, required this.title, List<PlaceSpot> spots = const []})
    : spots = List.unmodifiable(spots);

  /// The server's limits, the title's in code points.
  static const maxTitleLength = 250;
  static const maxSpots = 50;

  final int id;
  final String title;
  final List<PlaceSpot> spots;

  TaskPlace get reference => TaskPlace(id: id, title: title);

  @override
  bool operator ==(Object other) {
    if (other is! Place || other.id != id || other.title != title) return false;
    if (other.spots.length != spots.length) return false;
    for (var i = 0; i < spots.length; i++) {
      if (other.spots[i] != spots[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(id, title, Object.hashAll(spots));

  @override
  String toString() => 'Place($id, ${spots.length} spots)';
}

/// An address the server's search found.
@immutable
final class PlaceMatch {
  const new({
    required this.address,
    required this.latitude,
    required this.longitude,
  });

  final String address;
  final double latitude;
  final double longitude;

  @override
  bool operator ==(Object other) =>
      other is PlaceMatch &&
      other.address == address &&
      other.latitude == latitude &&
      other.longitude == longitude;

  @override
  int get hashCode => Object.hash(address, latitude, longitude);

  @override
  String toString() => 'PlaceMatch()';
}
