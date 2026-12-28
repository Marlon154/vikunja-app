import 'package:timezone/timezone.dart';
import 'package:vikunja_logic/src/time/wall_clock.dart';

/// [moment] moved by as much as the calendar and the clock show between
/// [from] and [to], so that 11:00 stays 11:00 when a move by days crosses a
/// clock change. In [location], or else in the device's zone.
DateTime shiftWallClock(
  DateTime moment, {
  required DateTime from,
  required DateTime to,
  Location? location,
}) {
  final clock = WallClock.of(moment.toLocal(), location: location);
  // As if in UTC, where every day has 24 hours.
  DateTime shown(DateTime instant) {
    final wall = clock.present(instant);
    return DateTime.utc(
      wall.year,
      wall.month,
      wall.day,
      wall.hour,
      wall.minute,
      wall.second,
      wall.millisecond,
      wall.microsecond,
    );
  }

  final moved = shown(moment).add(shown(to).difference(shown(from)));
  return clock.fromFields(
        moved.year,
        moved.month,
        moved.day,
        moved.hour,
        moved.minute,
        moved.second,
        moved.millisecond,
        moved.microsecond,
      ) ??
      moment;
}
