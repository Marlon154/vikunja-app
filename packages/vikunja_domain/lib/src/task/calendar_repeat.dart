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

/// What happens to a task's subtasks when it repeats.
enum RepeatSubtasks {
  /// As the settings of the task's creator say. The server keeps another
  /// choice once made: none goes back to this one.
  byDefault(''),

  /// They open again, and their dates move along.
  reopen('reopen'),

  /// They stay as they are.
  keep('keep');

  new(this.wireName);

  final String wireName;

  static RepeatSubtasks fromWire(Object? value) =>
      values.where((choice) => choice.wireName == value).firstOrNull ??
      byDefault;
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
    this.subtasks = RepeatSubtasks.byDefault,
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
      subtasks: RepeatSubtasks.fromWire(json['repeat_subtasks']),
    );
  }

  Map<String, Object?> toWire() => {
    'repeat_unit': unit.name,
    'repeat_interval': interval,
    'repeat_weekdays': weekdays,
    'repeat_from_completion': fromCompletion,
    if (subtasks != RepeatSubtasks.byDefault)
      'repeat_subtasks': subtasks.wireName,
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

  final RepeatSubtasks subtasks;

  /// About how long one [interval] of [unit] is, which is what the server
  /// limits to [Task.maxRepeatAfter].
  static Duration approximateLength(CalendarRepeatUnit unit) => switch (unit) {
    .second => const Duration(seconds: 1),
    .minute => const Duration(minutes: 1),
    .hour => const Duration(hours: 1),
    .day => const Duration(days: 1),
    .week || .weekday => const Duration(days: 7),
    .month => const Duration(days: 30),
    .year => const Duration(days: 365),
  };

  /// The most [interval] the server takes for [unit].
  static int maxInterval(CalendarRepeatUnit unit) =>
      Task.maxRepeatAfter.inSeconds ~/ approximateLength(unit).inSeconds;

  /// [Task.repeatMode] and [Task.repeatAfter] for this rule, as the server
  /// fills them for clients that know only those.
  RepeatMode get approximateMode => fromCompletion
      ? RepeatMode.fromCurrentDate
      : unit == CalendarRepeatUnit.month && interval == 1
      ? RepeatMode.monthly
      : RepeatMode.afterAmount;

  Duration get approximateAfter => switch (unit) {
    _ when approximateMode == RepeatMode.monthly => Duration.zero,
    .weekday when !_onOneDay => const Duration(days: 1),
    _ => approximateLength(unit) * interval,
  };

  bool get _onOneDay => weekdays != 0 && weekdays & (weekdays - 1) == 0;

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
      other.fromCompletion == fromCompletion &&
      other.subtasks == subtasks;

  @override
  int get hashCode =>
      Object.hash(unit, interval, weekdays, fromCompletion, subtasks);

  @override
  String toString() => 'CalendarRepeat(${toWire()})';
}
