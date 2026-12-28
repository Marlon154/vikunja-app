import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart';
import 'package:timezone/timezone.dart';
import 'package:vikunja_logic/vikunja_logic.dart';

void main() {
  initializeTimeZones();
  final berlin = getLocation('Europe/Berlin');

  DateTime at(int month, int day, int hour, [int minute = 0]) =>
      TZDateTime(berlin, 2026, month, day, hour, minute);

  DateTime shift(
    DateTime moment, {
    required DateTime from,
    required DateTime to,
  }) => shiftWallClock(moment, from: from, to: to, location: berlin);

  test('moves by days, hours and minutes, forward and back', () {
    expect(
      shift(at(6, 1, 11), from: at(6, 1, 9), to: at(6, 3, 10, 30)),
      at(6, 3, 12, 30),
    );
    expect(
      shift(at(6, 3, 12, 30), from: at(6, 3, 10, 30), to: at(6, 1, 9)),
      at(6, 1, 11),
    );
    expect(
      shift(at(1, 31, 18), from: at(1, 30, 9), to: at(2, 28, 9)),
      at(3, 1, 18),
    );
  });

  test('keeps the time of day across both clock changes', () {
    // The clocks go forward on March 29 and back on October 25.
    expect(
      shift(at(3, 28, 11), from: at(3, 28, 9), to: at(3, 30, 9)),
      at(3, 30, 11),
    );
    expect(
      shift(at(3, 30, 11), from: at(3, 28, 9), to: at(3, 29, 9)),
      at(3, 31, 11),
      reason: 'already spans the change',
    );
    expect(
      shift(at(10, 24, 11), from: at(10, 24, 9), to: at(10, 26, 9)),
      at(10, 26, 11),
    );
    expect(
      shift(at(10, 26, 11), from: at(10, 26, 9), to: at(10, 24, 9)),
      at(10, 24, 11),
    );
  });

  test('reads UTC instants on the clock of the zone', () {
    expect(
      shift(
        at(3, 28, 11).toUtc(),
        from: at(3, 28, 9).toUtc(),
        to: at(3, 30, 9).toUtc(),
      ),
      at(3, 30, 11),
    );
  });

  test("without a location it is the device's zone", () {
    expect(
      shiftWallClock(
        DateTime(2026, 3, 1, 11).toUtc(),
        from: DateTime(2026, 3, 1, 9).toUtc(),
        to: DateTime(2026, 11, 20, 9).toUtc(),
      ).toUtc(),
      DateTime(2026, 11, 20, 11).toUtc(),
    );
  });
}
