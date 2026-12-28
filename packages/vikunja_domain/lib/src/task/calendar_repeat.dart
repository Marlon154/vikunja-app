import 'package:meta/meta.dart';
import 'package:vikunja_domain/src/task/task.dart';

enum CalendarRepeatUnit {
  second,
  minute,
  hour,
  day,
  week,
  month,
  year,
  weekday,
}

/// The exact rule a server with calendar repeats sends beside
/// [Task.repeatAfter] and [Task.repeatMode], which only approximate it: a
/// task repeating on Mondays and Fridays arrives there as "every day". Such a
/// server takes a changed approximation as the new rule, so one that does not
/// [fitsRepeatFields] must never be sent back.
@immutable
final class CalendarRepeat {
  const new({
    required this.unit,
    this.interval = 1,
    this.weekdays = 0,
    this.fromCompletion = false,
  });

  /// From the task's own fields, or null where it has no such rule: on a
  /// server without calendar repeats, for a task that does not repeat, and
  /// for a unit this client does not know.
  static CalendarRepeat? fromWire(Map<String, Object?> json) {
    final unit = CalendarRepeatUnit.values.asNameMap()[json['repeat_unit']];
    if (unit == null) return null;
    final interval = json['repeat_interval'];
    final weekdays = json['repeat_weekdays'];
    return CalendarRepeat(
      unit: unit,
      interval: interval is int && interval > 0 ? interval : 1,
      weekdays: weekdays is int ? weekdays & everyWeekday : 0,
      fromCompletion: json['repeat_from_completion'] == true,
    );
  }

  Map<String, Object?> toWire() => {
    'repeat_unit': unit.name,
    'repeat_interval': interval,
    'repeat_weekdays': weekdays,
    'repeat_from_completion': fromCompletion,
  };

  static const everyWeekday = 0x7f;

  final CalendarRepeatUnit unit;

  /// Every this many units; for [CalendarRepeatUnit.weekday] weeks.
  final int interval;

  /// For [CalendarRepeatUnit.weekday]: bit 0 is Sunday, bit 6 Saturday; 0
  /// means the work days of the task's creator.
  final int weekdays;

  /// Counted from when the task is marked done.
  final bool fromCompletion;

  bool repeatsOn(int weekday) => weekdays & (1 << (weekday % 7)) != 0;

  /// Whether [Task.repeatAfter] and [Task.repeatMode] say the same, in the
  /// units the app can edit.
  bool get fitsRepeatFields => switch (unit) {
    .hour || .day || .week => true,
    .month => interval == 1 && !fromCompletion,
    .second || .minute || .year || .weekday => false,
  };

  @override
  bool operator ==(Object other) =>
      other is CalendarRepeat &&
      other.unit == unit &&
      other.interval == interval &&
      other.weekdays == weekdays &&
      other.fromCompletion == fromCompletion;

  @override
  int get hashCode => Object.hash(unit, interval, weekdays, fromCompletion);

  @override
  String toString() => 'CalendarRepeat(${toWire()})';
}
