import 'package:intl/intl.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_mobile/app/l10n/l10n.dart';

String priorityLabel(AppLocalizations l10n, TaskPriority priority) =>
    switch (priority) {
      TaskPriority.unset => l10n.priorityUnset,
      TaskPriority.low => l10n.priorityLow,
      TaskPriority.medium => l10n.priorityMedium,
      TaskPriority.high => l10n.priorityHigh,
      TaskPriority.urgent => l10n.priorityUrgent,
      TaskPriority.doNow => l10n.priorityDoNow,
    };

String relationKindLabel(AppLocalizations l10n, TaskRelationKind kind) =>
    switch (kind) {
      TaskRelationKind.subtask => l10n.taskRelationSubtask,
      TaskRelationKind.parentTask => l10n.taskRelationParentTask,
      TaskRelationKind.related => l10n.taskRelationRelated,
      TaskRelationKind.duplicateOf => l10n.taskRelationDuplicateOf,
      TaskRelationKind.duplicates => l10n.taskRelationDuplicates,
      TaskRelationKind.blocking => l10n.taskRelationBlocking,
      TaskRelationKind.blocked => l10n.taskRelationBlocked,
      TaskRelationKind.precedes => l10n.taskRelationPrecedes,
      TaskRelationKind.follows => l10n.taskRelationFollows,
      TaskRelationKind.copiedFrom => l10n.taskRelationCopiedFrom,
      TaskRelationKind.copiedTo => l10n.taskRelationCopiedTo,
    };

enum _PeriodUnit { weeks, days, hours, minutes, seconds }

/// The web's `secondsToPeriod`: the largest unit that divides evenly.
(_PeriodUnit, int) _wholeUnits(Duration period) {
  final seconds = period.abs().inSeconds;
  const week = Duration.secondsPerDay * 7;
  if (seconds > 0 && seconds % week == 0) {
    return (_PeriodUnit.weeks, seconds ~/ week);
  }
  if (seconds > 0 && seconds % Duration.secondsPerDay == 0) {
    return (_PeriodUnit.days, seconds ~/ Duration.secondsPerDay);
  }
  if (seconds > 0 && seconds % Duration.secondsPerHour == 0) {
    return (_PeriodUnit.hours, seconds ~/ Duration.secondsPerHour);
  }
  if (seconds > 0 && seconds % Duration.secondsPerMinute == 0) {
    return (_PeriodUnit.minutes, seconds ~/ Duration.secondsPerMinute);
  }
  return (_PeriodUnit.seconds, seconds);
}

String formatPeriod(AppLocalizations l10n, Duration period) =>
    switch (_wholeUnits(period)) {
      (_PeriodUnit.weeks, final count) => l10n.periodWeeks(count),
      (_PeriodUnit.days, final count) => l10n.periodDays(count),
      (_PeriodUnit.hours, final count) => l10n.periodHours(count),
      (_PeriodUnit.minutes, final count) => l10n.periodMinutes(count),
      (_PeriodUnit.seconds, final count) => l10n.periodSeconds(count),
    };

/// "1 h 30 min", in whole minutes: how long a task takes.
String formatDuration(AppLocalizations l10n, Duration duration) {
  final minutes = (duration.inSeconds / Duration.secondsPerMinute).ceil();
  return switch ((minutes ~/ 60, minutes % 60)) {
    (0, final minutes) => l10n.forkDurationMinutes(minutes),
    (final hours, 0) => l10n.forkDurationHours(hours),
    (final hours, final minutes) => l10n.forkDurationHoursMinutes(
      hours,
      minutes,
    ),
  };
}

/// "Every day", "Every 2 weeks": one phrase per unit, so that German can
/// decline it. A single unit has its own phrase, since some languages use a
/// plural's one form for 21 or 31 too.
String formatRepeatInterval(AppLocalizations l10n, Duration period) =>
    switch (_wholeUnits(period)) {
      (_PeriodUnit.weeks, 1) => l10n.repeatEveryWeek,
      (_PeriodUnit.weeks, final count) => l10n.repeatEveryWeeks(count),
      (_PeriodUnit.days, 1) => l10n.repeatEveryDay,
      (_PeriodUnit.days, final count) => l10n.repeatEveryDays(count),
      (_PeriodUnit.hours, 1) => l10n.repeatEveryHour,
      (_PeriodUnit.hours, final count) => l10n.repeatEveryHours(count),
      (_PeriodUnit.minutes, 1) => l10n.repeatEveryMinute,
      (_PeriodUnit.minutes, final count) => l10n.repeatEveryMinutes(count),
      (_PeriodUnit.seconds, 1) => l10n.repeatEverySecond,
      (_PeriodUnit.seconds, final count) => l10n.repeatEverySeconds(count),
    };

/// Null when the task does not repeat. Named weekdays start with
/// [firstDayOfWeekIndex], where 0 is Sunday.
String? formatRepeat(
  AppLocalizations l10n,
  Task task, {
  int firstDayOfWeekIndex = 1,
}) {
  if (!task.repeats) return null;
  if (task.calendarRepeat case final rule?) {
    return formatCalendarRepeat(
      l10n,
      rule,
      firstDayOfWeekIndex: firstDayOfWeekIndex,
    );
  }
  return switch (task.repeatMode) {
    RepeatMode.monthly => l10n.repeatMonthly,
    RepeatMode.afterAmount => formatRepeatInterval(l10n, task.repeatAfter),
    RepeatMode.fromCurrentDate => l10n.repeatFromCompletion(
      formatRepeatInterval(l10n, task.repeatAfter),
    ),
  };
}

/// "Every 2 weeks on Mon, Thu", as [formatRepeat] says it for a task.
String formatCalendarRepeat(
  AppLocalizations l10n,
  CalendarRepeat rule, {
  int firstDayOfWeekIndex = 1,
}) {
  final repeat = _formatCalendarRepeat(l10n, rule, firstDayOfWeekIndex);
  return rule.fromCompletion ? l10n.repeatFromCompletion(repeat) : repeat;
}

String _formatCalendarRepeat(
  AppLocalizations l10n,
  CalendarRepeat rule,
  int firstDayOfWeekIndex,
) {
  final interval = rule.interval;
  return switch (rule.unit) {
    .second => formatRepeatInterval(l10n, Duration(seconds: interval)),
    .minute => formatRepeatInterval(l10n, Duration(minutes: interval)),
    .hour => formatRepeatInterval(l10n, Duration(hours: interval)),
    .day => formatRepeatInterval(l10n, Duration(days: interval)),
    .week => formatRepeatInterval(l10n, Duration(days: 7 * interval)),
    .month when interval == 1 => l10n.repeatMonthly,
    .month => l10n.forkRepeatEveryMonths(interval),
    .year when interval == 1 => l10n.forkRepeatEveryYear,
    .year => l10n.forkRepeatEveryYears(interval),
    .weekday when rule.weekdays == 0 && interval == 1 =>
      l10n.forkRepeatWorkdays,
    .weekday when rule.weekdays == 0 => l10n.forkRepeatWeeksOnWorkdays(
      interval,
    ),
    .weekday
        when rule.weekdays == CalendarRepeat.everyWeekday && interval == 1 =>
      l10n.repeatEveryDay,
    .weekday when interval == 1 => l10n.forkRepeatWeekOn(
      _weekdayNames(l10n, rule, firstDayOfWeekIndex),
    ),
    .weekday => l10n.forkRepeatWeeksOn(
      interval,
      _weekdayNames(l10n, rule, firstDayOfWeekIndex),
    ),
  };
}

/// "Monday", or "Mon, Wed, Fri" for more than one.
String _weekdayNames(
  AppLocalizations l10n,
  CalendarRepeat rule,
  int firstDayOfWeekIndex,
) {
  final days = [
    for (var i = 0; i < 7; i++)
      if (rule.repeatsOn(firstDayOfWeekIndex + i))
        (firstDayOfWeekIndex + i) % 7,
  ];
  final symbols = DateFormat.EEEE(l10n.localeName).dateSymbols;
  final names = days.length == 1
      ? symbols.STANDALONEWEEKDAYS
      : symbols.STANDALONESHORTWEEKDAYS;
  return [for (final day in days) names[day]].join(', ');
}

/// [formatAbsolute] renders the instant of an absolute reminder.
String formatReminder(
  AppLocalizations l10n,
  TaskReminder reminder, {
  required String Function(DateTime moment) formatAbsolute,
}) {
  final relativeTo = reminder.relativeTo;
  if (relativeTo == null) {
    final moment = reminder.reminder;
    return moment == null ? l10n.relativeNow : formatAbsolute(moment);
  }
  final reference = switch (relativeTo) {
    ReminderRelativeTo.dueDate => l10n.reminderReferenceDueDate,
    ReminderRelativeTo.startDate => l10n.reminderReferenceStartDate,
    ReminderRelativeTo.endDate => l10n.reminderReferenceEndDate,
  };
  final period = reminder.relativePeriod;
  if (period == Duration.zero) return l10n.reminderAtReference(reference);
  final amount = formatPeriod(l10n, period);
  return period.isNegative
      ? l10n.reminderBefore(amount, reference)
      : l10n.reminderAfter(amount, reference);
}
