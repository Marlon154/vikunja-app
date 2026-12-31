import 'package:vikunja_api/src/dto/json_values.dart';
import 'package:vikunja_domain/vikunja_domain.dart';

TaskPlace parseTaskPlace(Object? json) {
  final map = objectOf(json, 'place');
  return TaskPlace(
    id: requireInt(map, 'id', 'place'),
    title: stringOr(map, 'title', ''),
  );
}

Place parsePlace(Object? json) {
  final map = objectOf(json, 'place');
  return Place(
    id: requireInt(map, 'id', 'place'),
    title: stringOr(map, 'title', ''),
    spots: [...objectListOf(map['spots']).map(_parseSpot)],
  );
}

PlaceSpot _parseSpot(Map<String, Object?> map) => PlaceSpot(
  latitude: doubleOr(map, 'latitude', 0),
  longitude: doubleOr(map, 'longitude', 0),
  address: stringOr(map, 'address', ''),
  radius: intOr(map, 'radius', PlaceSpot.defaultRadius),
);

/// The whole place: the server has no way to change a part of one.
Map<String, Object?> encodePlace(String title, List<PlaceSpot> spots) => {
  'title': title,
  'spots': [
    for (final spot in spots)
      {
        'address': spot.address,
        'latitude': spot.latitude,
        'longitude': spot.longitude,
        'radius': spot.radius,
      },
  ],
};

PlaceMatch parsePlaceMatch(Object? json) {
  final map = objectOf(json, 'place match');
  return PlaceMatch(
    address: requireString(map, 'address', 'place match'),
    latitude: doubleOr(map, 'latitude', 0),
    longitude: doubleOr(map, 'longitude', 0),
  );
}
