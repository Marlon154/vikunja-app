import 'package:meta/meta.dart';
import 'package:vikunja_domain/vikunja_domain.dart';

enum QuickAddRepeatUnit { hours, days, weeks, months, years }

/// A repeat phrase such as `every 2 weeks` or `monthly`.
@immutable
final class QuickAddRepeat {
  const new({required this.amount, required this.unit, this.weekday});

  final int amount;
  final QuickAddRepeatUnit unit;

  /// The day of the week a repeat in weeks starts on (`jeden Montag`), as
  /// [DateTime.weekday]; only from the fork's grammar.
  final int? weekday;

  /// How the task stores it. One month is the server's monthly mode; other
  /// month and year amounts become days (30 per month, 365 per year), a
  /// deliberate fix of the web, which drops them (QA-1).
  ({Duration repeatAfter, RepeatMode mode}) toTaskRepeat() {
    if (unit == QuickAddRepeatUnit.months && amount == 1) {
      return (repeatAfter: Duration.zero, mode: RepeatMode.monthly);
    }
    final repeatAfter = switch (unit) {
      QuickAddRepeatUnit.hours => Duration(hours: amount),
      QuickAddRepeatUnit.days => Duration(days: amount),
      QuickAddRepeatUnit.weeks => Duration(days: 7 * amount),
      QuickAddRepeatUnit.months => Duration(days: 30 * amount),
      QuickAddRepeatUnit.years => Duration(days: 365 * amount),
    };
    return (repeatAfter: repeatAfter, mode: RepeatMode.afterAmount);
  }

  @override
  bool operator ==(Object other) =>
      other is QuickAddRepeat &&
      other.amount == amount &&
      other.unit == unit &&
      other.weekday == weekday;

  @override
  int get hashCode => Object.hash(amount, unit, weekday);

  @override
  String toString() =>
      'QuickAddRepeat($amount ${unit.name}'
      '${weekday == null ? '' : ' on day $weekday'})';
}

/// What Quick Add Magic found in a title. [text] is the title with every
/// recognised part removed and trimmed, except the assignees, which stay
/// until they are resolved to users.
@immutable
final class ParsedTaskText {
  const new({
    required this.text,
    this.date,
    this.labels = const [],
    this.project,
    this.priority,
    this.assignees = const [],
    this.repeats,
    this.calendarRepeat,
    this.duration,
    this.datePhrases = const [],
    this.repeatPhrase,
    this.durationPhrase,
    this.tooLongRepeatPhrase,
  });

  final String text;

  /// Local wall-clock time.
  final DateTime? date;
  final List<String> labels;
  final String? project;

  /// 0..5.
  final int? priority;
  final List<String> assignees;
  final QuickAddRepeat? repeats;

  /// The fork's: the repeat by the calendar, instead of [repeats].
  final CalendarRepeat? calendarRepeat;

  /// The fork's: how long the task takes.
  final Duration? duration;

  /// The phrases [date] was read from, as typed and in the order they were
  /// found: the date (`tomorrow`, `17th`, `9/11`), a month word that went
  /// with an ordinal day (`sep`) and the time (`at 9:00`). Every occurrence
  /// of each was removed from [text].
  final List<String> datePhrases;

  /// The phrase [repeats] or [calendarRepeat] was read from, as typed
  /// (`every 2 weeks`).
  final String? repeatPhrase;

  /// The phrase [duration] was read from, as typed (`for 2h`).
  final String? durationPhrase;

  /// A repeat phrase longer than [Task.maxRepeatAfter], as typed (`every 11
  /// years`), which stays in [text] and sets no [repeats] (QA-21).
  final String? tooLongRepeatPhrase;

  @override
  bool operator ==(Object other) =>
      other is ParsedTaskText &&
      other.text == text &&
      other.date == date &&
      _sameItems(other.labels, labels) &&
      other.project == project &&
      other.priority == priority &&
      _sameItems(other.assignees, assignees) &&
      other.repeats == repeats &&
      other.calendarRepeat == calendarRepeat &&
      other.duration == duration &&
      _sameItems(other.datePhrases, datePhrases) &&
      other.repeatPhrase == repeatPhrase &&
      other.durationPhrase == durationPhrase &&
      other.tooLongRepeatPhrase == tooLongRepeatPhrase;

  @override
  int get hashCode => Object.hash(
    text,
    date,
    Object.hashAll(labels),
    project,
    priority,
    Object.hashAll(assignees),
    repeats,
    calendarRepeat,
    duration,
    Object.hashAll(datePhrases),
    repeatPhrase,
    durationPhrase,
    tooLongRepeatPhrase,
  );

  static bool _sameItems(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  String toString() =>
      'ParsedTaskText(text: $text, date: $date, labels: $labels, '
      'project: $project, priority: $priority, assignees: $assignees, '
      'repeats: $repeats, calendarRepeat: $calendarRepeat, '
      'duration: $duration, datePhrases: $datePhrases, '
      'repeatPhrase: $repeatPhrase, durationPhrase: $durationPhrase, '
      'tooLongRepeatPhrase: $tooLongRepeatPhrase)';
}
