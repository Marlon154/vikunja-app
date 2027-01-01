import 'dart:math' as math;

import 'package:meta/meta.dart';

/// A point on the earth, in degrees.
@immutable
final class Coordinates {
  const new(this.latitude, this.longitude);

  final double latitude;
  final double longitude;

  static bool areValid(double latitude, double longitude) =>
      latitude.abs() <= 90 && longitude.abs() <= 180;

  /// In metres along the surface, by the haversine formula: off by up to
  /// 0.5 %, as the earth is no sphere.
  double distanceTo(Coordinates other) {
    const earthRadius = 6371008.8;
    double radians(double degrees) => degrees * math.pi / 180;
    double haversine(double angle) =>
        math.pow(math.sin(angle / 2), 2) as double;
    final a =
        haversine(radians(other.latitude - latitude)) +
        math.cos(radians(latitude)) *
            math.cos(radians(other.latitude)) *
            haversine(radians(other.longitude - longitude));
    return 2 * earthRadius * math.asin(math.sqrt(math.min(1, a)));
  }

  @override
  bool operator ==(Object other) =>
      other is Coordinates &&
      other.latitude == latitude &&
      other.longitude == longitude;

  @override
  int get hashCode => Object.hash(latitude, longitude);

  /// Without the point, which stays out of logs.
  @override
  String toString() => 'Coordinates()';
}

const _number = r'[-+]?\d{1,3}(?:\.\d+)?';

final _pair = RegExp('^($_number)\\s*[,;\\s]\\s*($_number)\$');
final _commaPair = RegExp(r'^([-+]?\d{1,3},\d+)\s*[;\s]\s*([-+]?\d{1,3},\d+)$');
final _googlePin = RegExp('!3d($_number)!4d($_number)');
final _googleView = RegExp('/@($_number),($_number)');
final _geoQuery = RegExp('^\\s*($_number)\\s*,\\s*($_number)\\s*(?:\\(|\$)');
final _brokenEscape = RegExp('%(?![0-9A-Fa-f]{2})');
final _osmView = RegExp('map=\\d+(?:\\.\\d+)?/($_number)/($_number)');

/// The point [text] names: two numbers ("49.44, 7.77", with decimal commas
/// "49,44 7,77"), a `geo:` address or a link of OpenStreetMap, Google Maps,
/// Apple Maps or any map that says `lat` and `lon`. A pin counts before the
/// middle of the map. Null for anything else, such as a short link, which
/// only its server can resolve.
Coordinates? parseCoordinates(String text) {
  final trimmed = text.trim();
  if (trimmed.isEmpty) return null;
  if (_of(_pair.firstMatch(trimmed)) case final point?) return point;
  if (_commaPair.firstMatch(trimmed) case final match?) {
    return _point(
      match[1]!.replaceAll(',', '.'),
      match[2]!.replaceAll(',', '.'),
    );
  }
  final uri = Uri.tryParse(trimmed);
  if (uri == null || !uri.hasScheme) return null;
  if (!const {'geo', 'http', 'https'}.contains(uri.scheme)) return null;
  // Decoding one is an Error, not an exception.
  if (_brokenEscape.hasMatch(trimmed)) return null;
  if (uri.scheme == 'geo') return _ofGeo(uri);

  final Map<String, String> query;
  final String address;
  try {
    query = uri.queryParameters;
    address = Uri.decodeFull(trimmed);
  } on FormatException {
    return null;
  }
  for (final (latitude, longitude) in [('mlat', 'mlon'), ('lat', 'lon')]) {
    if (_point(query[latitude], query[longitude]) case final point?) {
      return point;
    }
  }
  if (_of(_googlePin.firstMatch(address)) case final point?) return point;
  for (final name in ['ll', 'q', 'query', 'destination', 'coordinate']) {
    final value = query[name]?.trim();
    if (value == null) continue;
    if (_of(_pair.firstMatch(value)) case final point?) return point;
  }
  return _of(_osmView.firstMatch(address) ?? _googleView.firstMatch(address));
}

/// `geo:49.44,7.77;u=35`, or Android's `geo:0,0?q=49.44,7.77(Name)`. The
/// 0,0 says that the point is in the query, which may be only an address.
Coordinates? _ofGeo(Uri uri) {
  final String? query;
  try {
    query = uri.queryParameters['q'];
  } on FormatException {
    return null;
  }
  if (_of(_geoQuery.firstMatch(query ?? '')) case final point?) return point;
  final parts = uri.path.split(';').first.split(',');
  final point = parts.length < 2 ? null : _point(parts[0], parts[1]);
  return query != null && point == const Coordinates(0, 0) ? null : point;
}

Coordinates? _of(RegExpMatch? match) =>
    match == null ? null : _point(match[1], match[2]);

Coordinates? _point(String? latitude, String? longitude) {
  final lat = double.tryParse(latitude?.trim() ?? '');
  final lon = double.tryParse(longitude?.trim() ?? '');
  if (lat == null || lon == null || !Coordinates.areValid(lat, lon)) {
    return null;
  }
  return Coordinates(lat, lon);
}

/// The address that shows [point] in the map app of the device, with a pin
/// called [name]. Android's map apps take a pin only from the query.
Uri geoUri(Coordinates point, {String name = ''}) {
  final where = '${_decimal(point.latitude)},${_decimal(point.longitude)}';
  // Brackets around the name end it, so one in it would cut it short.
  final label = name.replaceAll(RegExp(r'[()\s]+'), ' ').trim();
  final pin = label.isEmpty ? where : '$where($label)';
  return Uri.parse('geo:$where?q=${Uri.encodeComponent(pin)}');
}

/// Seven decimals are a centimetre, and never written with an exponent.
String _decimal(double degrees) => degrees
    .toStringAsFixed(7)
    .replaceFirst(RegExp(r'\.?0+$'), '')
    .replaceFirst(RegExp(r'^-0$'), '0');
