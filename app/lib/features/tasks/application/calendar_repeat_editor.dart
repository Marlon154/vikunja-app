import 'package:flutter/foundation.dart';
import 'package:vikunja_domain/vikunja_domain.dart';

/// The repeat section's state on a server with calendar repeats: every
/// [amount] [unit]s, for weeks on [weekdays]. [amount] and the rest are kept
/// while the task never repeats, so that switching back restores them.
@immutable
final class CalendarRepeatSetting {
  const new({
    this.unit,
    this.amount = 1,
    this.weekdays,
    this.fromCompletion = false,
    this.subtasks = RepeatSubtasks.byDefault,
  });

  factory fromTask(Task task) => CalendarRepeatSetting.fromRule(
    task.calendarRepeat ??
        _ruleOf(task.repeatAfter, task.repeatMode, repeats: task.repeats),
  );

  factory fromRule(CalendarRepeat? rule) {
    if (rule == null) return never;
    final onWeekdays = rule.unit == CalendarRepeatUnit.weekday;
    return CalendarRepeatSetting(
      unit: onWeekdays ? CalendarRepeatUnit.week : rule.unit,
      amount: rule.interval,
      weekdays: onWeekdays ? rule.weekdays : null,
      fromCompletion: rule.fromCompletion,
      subtasks: rule.subtasks,
    );
  }

  /// Of a repeat set before the server sent rules, or set offline in the old
  /// editor: in the largest unit that divides it evenly.
  static CalendarRepeat? _ruleOf(
    Duration after,
    RepeatMode mode, {
    required bool repeats,
  }) {
    if (!repeats) return null;
    if (mode == RepeatMode.monthly) return const CalendarRepeat(unit: .month);
    final unit = const <CalendarRepeatUnit>[.week, .day, .hour, .minute]
        .firstWhere(
          (unit) =>
              after.inSeconds %
                  CalendarRepeat.approximateLength(unit).inSeconds ==
              0,
          orElse: () => .second,
        );
    return CalendarRepeat(
      unit: unit,
      interval:
          after.inSeconds ~/ CalendarRepeat.approximateLength(unit).inSeconds,
      fromCompletion: mode == RepeatMode.fromCurrentDate,
    );
  }

  static const never = CalendarRepeatSetting();

  /// The units the editor offers; a rule set elsewhere can have another.
  static const units = <CalendarRepeatUnit>[.hour, .day, .week, .month, .year];

  /// Null when the task never repeats. Never [CalendarRepeatUnit.weekday]:
  /// that is weeks with [weekdays].
  final CalendarRepeatUnit? unit;
  final int amount;

  /// For weeks: the days as in [CalendarRepeat.weekdays], where 0 stands for
  /// the creator's work days. Null is the weekday of the task's own date.
  final int? weekdays;
  final bool fromCompletion;
  final RepeatSubtasks subtasks;

  bool get repeats => unit != null;

  bool get tooLong => switch (unit) {
    final unit? => amount > CalendarRepeat.maxInterval(unit),
    null => false,
  };

  bool get isValid => !repeats || (amount > 0 && !tooLong);

  bool get onWorkDays => unit == CalendarRepeatUnit.week && weekdays == 0;

  /// [weekday] from 0 for Sunday to 6 for Saturday.
  bool isOn(int weekday) =>
      unit == CalendarRepeatUnit.week &&
      (weekdays ?? 0) & (1 << (weekday % 7)) != 0;

  /// What the server gets; null for never.
  CalendarRepeat? get rule {
    final unit = this.unit;
    if (unit == null) return null;
    final days = unit == CalendarRepeatUnit.week ? weekdays : null;
    return CalendarRepeat(
      unit: days == null ? unit : CalendarRepeatUnit.weekday,
      interval: amount,
      weekdays: days ?? 0,
      fromCompletion: fromCompletion,
      subtasks: subtasks,
    );
  }

  CalendarRepeatSetting withUnit(CalendarRepeatUnit? unit) =>
      _with(unit: unit, weekdays: weekdays);

  CalendarRepeatSetting withAmount(int amount) =>
      _with(unit: unit, weekdays: weekdays, amount: amount);

  /// Switches one day; the last one taken away leaves the weekday of the
  /// task's date.
  CalendarRepeatSetting withDayToggled(int weekday) {
    final days = (weekdays ?? 0) ^ (1 << (weekday % 7));
    return _with(unit: unit, weekdays: days == 0 ? null : days);
  }

  CalendarRepeatSetting withWorkDays({required bool on}) =>
      _with(unit: unit, weekdays: on ? 0 : null);

  CalendarRepeatSetting withFromCompletion({required bool on}) =>
      _with(unit: unit, weekdays: weekdays, fromCompletion: on);

  CalendarRepeatSetting withSubtasks(RepeatSubtasks subtasks) =>
      _with(unit: unit, weekdays: weekdays, subtasks: subtasks);

  CalendarRepeatSetting _with({
    required CalendarRepeatUnit? unit,
    required int? weekdays,
    int? amount,
    bool? fromCompletion,
    RepeatSubtasks? subtasks,
  }) => CalendarRepeatSetting(
    unit: unit,
    amount: amount ?? this.amount,
    weekdays: weekdays,
    fromCompletion: fromCompletion ?? this.fromCompletion,
    subtasks: subtasks ?? this.subtasks,
  );

  @override
  bool operator ==(Object other) =>
      other is CalendarRepeatSetting &&
      other.unit == unit &&
      other.amount == amount &&
      other.weekdays == weekdays &&
      other.fromCompletion == fromCompletion &&
      other.subtasks == subtasks;

  @override
  int get hashCode =>
      Object.hash(unit, amount, weekdays, fromCompletion, subtasks);

  @override
  String toString() => 'CalendarRepeatSetting($rule)';
}
