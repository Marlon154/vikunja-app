import 'package:flutter_test/flutter_test.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/vikunja_logic.dart';

void main() {
  const here = Coordinates(49.44, 7.75);

  /// A spot [metres] north of [here].
  PlaceSpot north(double metres, {int radius = 200}) => PlaceSpot(
    latitude: here.latitude + metres / 111195,
    longitude: here.longitude,
    radius: radius,
  );
  final market = Place(
    id: 1,
    title: 'Supermarket',
    spots: [north(5000), north(150), north(-180)],
  );
  final work = Place(id: 2, title: 'Work', spots: [north(100)]);
  final far = Place(id: 3, title: 'Far', spots: [north(260)]);
  final nowhere = Place(id: 4, title: 'Nowhere');
  final places = [market, work, far, nowhere];

  List<int> ids(List<NearbyPlace> near) => [
    for (final nearby in near) nearby.place.id,
  ];

  test('the places whose radius reaches the user, the nearest first, by '
      'their nearest spot', () {
    final near = placesNear(here, places);
    expect(ids(near), [2, 1]);
    expect(near.last.spot, market.spots[1]);
    expect(near.last.distance, closeTo(150, 1));
    expect(placesNear(const Coordinates(0, 0), places), isEmpty);
  });

  test("an inexact position counts in the user's favour, up to 100 m", () {
    expect(ids(placesNear(here, places, accuracy: 50)), [2, 1]);
    expect(ids(placesNear(here, places, accuracy: 70)), [2, 1, 3]);
    final further = Place(id: 5, title: 'Further', spots: [north(320)]);
    expect(ids(placesNear(here, [further], accuracy: 5000)), isEmpty);
  });

  test('the tasks of each place near, places without one left out', () {
    Task task(int id, List<Place> at) => Task(
      id: id,
      title: 'Task $id',
      projectId: 1,
      places: [for (final place in at) place.reference],
    );
    final grouped = tasksNear(placesNear(here, places), [
      task(10, [market]),
      task(11, [market, far]),
      task(12, []),
      // Someone else's place.
      task(13, [Place(id: 99, title: 'Theirs')]),
    ]);
    expect(
      [
        for (final (:nearby, :tasks) in grouped)
          '${nearby.place.title}: ${[for (final task in tasks) task.id]}',
      ],
      ['Supermarket: [10, 11]'],
    );
  });

  test('distances as people say them', () {
    expect(roundedDistance(0), (metres: 0, kilometres: null));
    expect(roundedDistance(148), (metres: 150, kilometres: null));
    expect(roundedDistance(994), (metres: 990, kilometres: null));
    expect(roundedDistance(996), (metres: null, kilometres: 1.0));
    expect(roundedDistance(1249), (metres: null, kilometres: 1.2));
    expect(roundedDistance(12400), (metres: null, kilometres: 12.0));
  });
}
