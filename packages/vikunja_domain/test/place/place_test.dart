import 'package:flutter_test/flutter_test.dart';
import 'package:vikunja_domain/vikunja_domain.dart';

void main() {
  const spot = PlaceSpot(latitude: 49.4, longitude: 7.7, address: 'Main 1');

  test('places are equal by their values, spots and their order included', () {
    Place place({List<PlaceSpot> spots = const [spot]}) =>
        Place(id: 1, title: 'Market', spots: spots);

    expect(place(), place());
    expect(place().hashCode, place().hashCode);
    expect(place(), isNot(place(spots: const [])));
    expect(place(), isNot(place(spots: [spot.copyWith(radius: 500)])));
    expect(
      place(
        spots: [
          spot,
          spot.copyWith(address: 'Mill 3'),
        ],
      ),
      isNot(
        place(
          spots: [
            spot.copyWith(address: 'Mill 3'),
            spot,
          ],
        ),
      ),
    );
  });

  test('the location stays out of what a log may print', () {
    final texts = [
      '$spot',
      '${Place(id: 1, title: 'Market', spots: const [spot])}',
      '${const TaskPlace(id: 1, title: 'Market')}',
      '${const PlaceMatch(address: 'Main 1', latitude: 49.4, longitude: 7.7)}',
    ];

    for (final text in texts) {
      expect(text, isNot(anyOf(contains('49'), contains('Main'))));
      expect(text, isNot(contains('Market')));
    }
  });

  test('a task differs by its places', () {
    const task = Task(id: 1, projectId: 1, title: 'Milk');
    final placed = task.copyWith(
      places: const [TaskPlace(id: 1, title: 'Market')],
    );

    expect(deepTaskEquals(task, placed), isFalse);
    expect(deepTaskEquals(placed, placed.copyWith(title: 'Milk')), isTrue);
    expect(placed.copyWith(title: 'Bread').places, placed.places);
  });
}
