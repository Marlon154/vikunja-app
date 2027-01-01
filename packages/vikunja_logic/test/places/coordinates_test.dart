import 'package:flutter_test/flutter_test.dart';
import 'package:vikunja_logic/vikunja_logic.dart';

void main() {
  const kaiserslautern = Coordinates(49.4401, 7.7491);

  group('parseCoordinates reads', () {
    for (final text in [
      '49.4401, 7.7491',
      ' 49.4401 7.7491 ',
      '49.4401;7.7491',
      '49,4401 7,7491',
      '49,4401; 7,7491',
      'geo:49.4401,7.7491',
      'geo:49.4401,7.7491;u=35',
      'geo:0,0?q=49.4401,7.7491(Supermarket)',
      'geo:0,0?q=49.4401%2C7.7491(Supermarket)',
      'geo:0,0?q=49.4401,%207.7491',
      'geo:49.4401,7.7491?q=Supermarket',
      'geo:49,7?z=11&q=49.4401,7.7491',
      'https://www.openstreetmap.org/?mlat=49.4401&mlon=7.7491#map=19/49/7',
      'https://www.openstreetmap.org/#map=19/49.4401/7.7491',
      'https://www.google.com/maps/@49.4401,7.7491,15z',
      'https://www.google.com/maps/place/Shop/@49.1,7.1,17z/data=!3d49.4401!4d7.7491',
      'https://www.google.com/maps/search/?api=1&query=49.4401%2C7.7491',
      'https://maps.google.com/?q=49.4401,7.7491',
      'https://maps.apple.com/?ll=49.4401,7.7491&q=Shop',
      'https://example.org/map?lat=49.4401&lon=7.7491&zoom=3',
    ]) {
      test(text, () => expect(parseCoordinates(text), kaiserslautern));
    }

    test('points in the south and west', () {
      expect(
        parseCoordinates('-33.8568, -151.2153'),
        const Coordinates(-33.8568, -151.2153),
      );
      expect(parseCoordinates('0, 0'), const Coordinates(0, 0));
    });
  });

  group('parseCoordinates leaves', () {
    for (final text in [
      '',
      'Hauptstr. 1',
      'Hauptstr. 1, 67655 Kaiserslautern',
      '49.4401',
      '91, 7',
      '49, 181',
      'geo:',
      'geo:49.4401',
      'geo:0,0?q=Hauptstr.%201',
      'geo:0,0?q=5,7%20Hauptstr.',
      'geo:0,0?q=%E0%A4%A',
      'geo:0,0?q=%E0%A4',
      'https://maps.app.goo.gl/AbCdEf',
      'https://example.org/?q=%E0%A4%A',
      'https://example.org/?q=%E0%A4',
      'https://www.google.com/maps?q=Supermarket',
      'ftp://example.org/?lat=49&lon=7',
    ]) {
      test('"$text"', () => expect(parseCoordinates(text), isNull));
    }
  });

  test('a point goes to the map app with a pin and comes back', () {
    final uri = geoUri(kaiserslautern, name: 'Market (big & near)');
    expect(uri.scheme, 'geo');
    expect(uri.toString(), startsWith('geo:49.4401,7.7491?q='));
    expect(uri.queryParameters, {'q': '49.4401,7.7491(Market big & near)'});
    expect(parseCoordinates(uri.toString()), kaiserslautern);
    expect(
      geoUri(const Coordinates(0.00000012, -0.000000001)).toString(),
      'geo:0.0000001,0?q=0.0000001%2C0',
    );
  });

  test('distances along the surface', () {
    expect(kaiserslautern.distanceTo(kaiserslautern), 0);
    // One degree of latitude is 111.2 km everywhere.
    expect(
      const Coordinates(10, 5).distanceTo(const Coordinates(11, 5)),
      closeTo(111195, 5),
    );
    // Berlin to Munich, across the antimeridian and pole to pole.
    expect(
      const Coordinates(
        52.52,
        13.405,
      ).distanceTo(const Coordinates(48.137, 11.575)),
      closeTo(504000, 1500),
    );
    expect(
      const Coordinates(0, 179.9).distanceTo(const Coordinates(0, -179.9)),
      closeTo(22239, 5),
    );
    expect(
      const Coordinates(90, 0).distanceTo(const Coordinates(-90, 0)),
      closeTo(20015115, 5),
    );
  });
}
