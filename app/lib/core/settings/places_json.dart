import 'dart:convert';

import 'package:vikunja_domain/vikunja_domain.dart';

/// The user's own places as `sync_state` keeps them.
String encodePlaces(List<Place> places) => jsonEncode([
  for (final place in places)
    {
      'id': place.id,
      'title': place.title,
      'spots': [
        for (final spot in place.spots)
          [spot.latitude, spot.longitude, spot.radius, spot.address],
      ],
    },
]);

/// Never fails: what this version cannot read is as if it had never been
/// stored.
List<Place>? decodePlaces(String? stored) {
  if (stored == null) return null;
  final Object? json;
  try {
    json = jsonDecode(stored);
  } on FormatException {
    return null;
  }
  if (json is! List<Object?>) return null;
  return List.unmodifiable([
    for (final place in json)
      if (place case {
        'id': final int id,
        'title': final String title,
        'spots': final List<Object?> spots,
      })
        Place(
          id: id,
          title: title,
          spots: [
            for (final spot in spots)
              if (spot case [
                final num latitude,
                final num longitude,
                final int radius,
                final String address,
              ])
                PlaceSpot(
                  latitude: latitude.toDouble(),
                  longitude: longitude.toDouble(),
                  radius: radius,
                  address: address,
                ),
          ],
        ),
  ]);
}
