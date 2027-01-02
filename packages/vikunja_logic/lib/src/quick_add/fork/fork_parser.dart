import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/src/quick_add/fork/date_parser.dart';
import 'package:vikunja_logic/src/quick_add/fork/duration_parser.dart';
import 'package:vikunja_logic/src/quick_add/fork/quick_add_syntax.dart';
import 'package:vikunja_logic/src/quick_add/fork/repeat_parser.dart';
import 'package:vikunja_logic/src/quick_add/parsed_task_text.dart';
import 'package:vikunja_logic/src/quick_add/quick_add_parser.dart';

/// Quick add as the fork's web app reads it: labels, project, priority and
/// people as [parseTaskText], then a duration (`for 2h`), a repeat by the
/// calendar (`every mon and thu`) and the due date, in every language of
/// [syntax]. What the server can't keep stays in the title, or becomes the
/// plain repeat that says the same.
ParsedTaskText parseForkTaskText(
  String text, {
  required DateTime now,
  required QuickAddSyntax syntax,
  ClockTime? defaultTime,
}) {
  if (isQuotedLine(text)) {
    return ParsedTaskText(text: text.substring(1, text.length - 1));
  }
  final prefixes = syntax.prefixes;
  if (prefixes == null) return ParsedTaskText(text: text);

  final (:rest, :items, :clean) = takePrefixedItems(text, prefixes);
  final duration = parseDuration(
    rest,
    syntax.durations ? syntax.languages : const {},
  );
  final repeat = parseCalendarRepeat(
    duration.text,
    syntax.languages,
    keeps: syntax.calendarRepeats ? null : (rule) => plainRepeat(rule) != null,
  );
  final date = parseForkDate(
    repeat.text,
    now.toLocal(),
    syntax: syntax,
    defaultTime: defaultTime,
  );
  return ParsedTaskText(
    text: clean(date.text).trim(),
    date: date.date,
    labels: items.labels,
    project: items.project,
    priority: items.priority,
    assignees: items.assignees,
    repeats: switch (repeat.repeat) {
      final rule? when !syntax.calendarRepeats => plainRepeat(rule),
      _ => null,
    },
    calendarRepeat: syntax.calendarRepeats ? repeat.repeat : null,
    duration: duration.duration,
    datePhrases: date.phrases,
    repeatPhrase: repeat.phrase,
    durationPhrase: duration.phrase,
    tooLongRepeatPhrase: repeat.tooLong,
  );
}
