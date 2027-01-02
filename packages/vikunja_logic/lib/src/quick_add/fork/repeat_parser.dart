// The parts of a pattern follow each other without a space.
// ignore_for_file: missing_whitespace_between_adjacent_strings

import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/src/quick_add/amounts.dart';
import 'package:vikunja_logic/src/quick_add/fork/duration_parser.dart';
import 'package:vikunja_logic/src/quick_add/fork/quick_add_syntax.dart';
import 'package:vikunja_logic/src/quick_add/fork/title_phrase.dart';
import 'package:vikunja_logic/src/quick_add/fork/weekday_names.dart';
import 'package:vikunja_logic/src/quick_add/parsed_task_text.dart';

typedef FoundRepeat = ({
  String text,
  CalendarRepeat? repeat,
  String? phrase,

  /// A repeat longer than the server takes, which stays in the text.
  String? tooLong,
});

typedef _RepeatOf = CalendarRepeat? Function(RegExpMatch match);

// A repeat word also ends before punctuation, but not before a hyphen or
// slash that joins it to another (`weekly-report`).
const _end = '(?=\$|\\s|[.,;:!?\u2026)\\]}]+(?!\\S))';

// Quotes, commas and "and" between the days of a list.
final String _englishList =
    '(?:$englishWeekday)(?:(?:, and |, | and | ?& ?)(?:$englishWeekday))*';

String _germanListOf(String day) =>
    '(?:$day)(?:(?:, und |, | und | ?& ?| bis | ?[-\u2013] ?)(?:$day))*';

final String _germanList = _germanListOf(germanWeekday);
final String _germanAdverbs = _germanListOf('(?:$germanFullWeekday)s');

const CalendarRepeat _workDays = CalendarRepeat(
  unit: CalendarRepeatUnit.weekday,
);

const Map<String, CalendarRepeatUnit> _englishUnits = {
  'hour': CalendarRepeatUnit.hour,
  'day': CalendarRepeatUnit.day,
  'week': CalendarRepeatUnit.week,
  'month': CalendarRepeatUnit.month,
  'year': CalendarRepeatUnit.year,
};

const _englishAdverbs = <String, CalendarRepeat>{
  'hourly': CalendarRepeat(unit: CalendarRepeatUnit.hour),
  'daily': CalendarRepeat(unit: CalendarRepeatUnit.day),
  'weekly': CalendarRepeat(unit: CalendarRepeatUnit.week),
  'monthly': CalendarRepeat(unit: CalendarRepeatUnit.month),
  'biannually': CalendarRepeat(unit: CalendarRepeatUnit.month, interval: 6),
  'semiannually': CalendarRepeat(unit: CalendarRepeatUnit.month, interval: 6),
  'yearly': CalendarRepeat(unit: CalendarRepeatUnit.year),
  'annually': CalendarRepeat(unit: CalendarRepeatUnit.year),
  'biennially': CalendarRepeat(unit: CalendarRepeatUnit.year, interval: 2),
};

final List<(RegExp, _RepeatOf)> _english = [
  (
    phrasePattern(
      '(?:every|each) (?:workday|weekday|work day|business day)'
      '|(?:weekly )?on (?:workdays|weekdays)',
      end: _end,
    ),
    (_) => _workDays,
  ),
  (
    phrasePattern(
      '(?:every|each) (?:(?<amount>[0-9]+|$amountWordsPattern) )?'
      '(?<unit>${anyOf(_englishUnits.keys)})s?(?: on (?<days>$_englishList))?',
      end: _end,
    ),
    (match) => _every(
      unit: _englishUnits[match.namedGroup('unit')!.toLowerCase()]!,
      amount: switch (match.namedGroup('amount')) {
        final amount? => parseQuickAddAmount(amount) ?? _tooMany,
        null => 1,
      },
      days: switch (match.namedGroup('days')) {
        final days? => weekdaysOf(days, englishWeekdays),
        null => null,
      },
    ),
  ),
  (
    phrasePattern('(?:every|each) (?<days>$_englishList)', end: _end),
    (match) => _on(weekdaysOf(match.namedGroup('days')!, englishWeekdays)),
  ),
  (
    phrasePattern('weekly on (?<days>$_englishList)', end: _end),
    (match) => _on(weekdaysOf(match.namedGroup('days')!, englishWeekdays)),
  ),
  (
    phrasePattern(anyOf(_englishAdverbs.keys), end: _end),
    (match) => _englishAdverbs[match[0]!.toLowerCase()],
  ),
];

const Map<String, CalendarRepeatUnit> _germanUnits = {
  'stunde': CalendarRepeatUnit.hour,
  'stunden': CalendarRepeatUnit.hour,
  'tag': CalendarRepeatUnit.day,
  'tage': CalendarRepeatUnit.day,
  'woche': CalendarRepeatUnit.week,
  'wochen': CalendarRepeatUnit.week,
  'monat': CalendarRepeatUnit.month,
  'monats': CalendarRepeatUnit.month,
  'monate': CalendarRepeatUnit.month,
  'jahr': CalendarRepeatUnit.year,
  'jahres': CalendarRepeatUnit.year,
  'jahre': CalendarRepeatUnit.year,
};

// The stems of `zweiten`, `dritte` and `vierter`.
const _germanOrdinals = {
  'zweite': 2,
  'dritte': 3,
  'vierte': 4,
  'fünfte': 5,
  'fuenfte': 5,
  'sechste': 6,
};

final _germanAdverbWords = <String, CalendarRepeat>{
  for (final (ae, oe) in [('ä', 'ö'), ('ae', 'oe')]) ...{
    't${ae}glich': const CalendarRepeat(unit: CalendarRepeatUnit.day),
    'w${oe}chentlich': const CalendarRepeat(unit: CalendarRepeatUnit.week),
    'zweiw${oe}chentlich': const CalendarRepeat(
      unit: CalendarRepeatUnit.week,
      interval: 2,
    ),
    '14-t${ae}gig': const CalendarRepeat(
      unit: CalendarRepeatUnit.week,
      interval: 2,
    ),
    '14-t${ae}glich': const CalendarRepeat(
      unit: CalendarRepeatUnit.week,
      interval: 2,
    ),
    'viertelj${ae}hrlich': const CalendarRepeat(
      unit: CalendarRepeatUnit.month,
      interval: 3,
    ),
    'halbj${ae}hrlich': const CalendarRepeat(
      unit: CalendarRepeatUnit.month,
      interval: 6,
    ),
    'j${ae}hrlich': const CalendarRepeat(unit: CalendarRepeatUnit.year),
  },
  'stündlich': const CalendarRepeat(unit: CalendarRepeatUnit.hour),
  'stuendlich': const CalendarRepeat(unit: CalendarRepeatUnit.hour),
  'monatlich': const CalendarRepeat(unit: CalendarRepeatUnit.month),
};

// `jeden zweiten Montag im Monat` is a rule the server does not have.
const _notOfMonth = '(?! im (?:monat|jahr|quartal)| des (?:monats|jahres))';

// `am Mo und Do`, `dienstags`.
final String _germanOnDays =
    '(?: am (?<days>$_germanList)| (?<adverbs>$_germanAdverbs))?';

final List<(RegExp, _RepeatOf)> _german = [
  (
    phrasePattern(
      '(?:jeden (?:werktag|arbeitstag)|werktags|wochentags'
      '|an (?:werk|arbeits|wochen)tagen)',
      end: _end,
    ),
    (_) => _workDays,
  ),
  (
    phrasePattern('jede[ns] (?:quartal|vierteljahr)s?', end: _end),
    (_) => const CalendarRepeat(unit: CalendarRepeatUnit.month, interval: 3),
  ),
  (
    phrasePattern('jedes halbe jahr|jedes halbjahr', end: _end),
    (_) => const CalendarRepeat(unit: CalendarRepeatUnit.month, interval: 6),
  ),
  (
    phrasePattern(
      r'(?:jede[nrs]? (?:(?<nth>[0-9]{1,2})\. |(?<ordinal>'
      '${anyOf(_germanOrdinals.keys)})[nrs]? )?'
      '(?<unit>stunde|tag|woche|monats?|jahr(?:es)?)'
      '|alle (?<amount>[0-9]+|${anyOf(germanAmounts.keys)}) '
      '(?<units>stunden|tage|wochen|monate|jahre))$_germanOnDays',
      end: _end,
    ),
    (match) => _every(
      unit:
          _germanUnits[(match.namedGroup('unit') ?? match.namedGroup('units'))!
              .toLowerCase()]!,
      amount: _germanAmount(match),
      days: _germanDays(match),
    ),
  ),
  (
    phrasePattern(
      r'jede[nrs]? (?:(?<nth>[0-9]{1,2})\. |(?<ordinal>'
      '${anyOf(_germanOrdinals.keys)})[nrs]? )?(?<days>$_germanList)'
      '$_notOfMonth',
      end: _end,
    ),
    (match) => _on(
      weekdaysOf(match.namedGroup('days')!, germanWeekdays),
      weeks: _germanAmount(match, digits: 'nth'),
    ),
  ),
  (
    phrasePattern(
      '(?<word>${anyOf(_germanAdverbWords.keys)})$_germanOnDays',
      end: _end,
    ),
    (match) {
      final rule = _germanAdverbWords[match.namedGroup('word')!.toLowerCase()]!;
      final days = _germanDays(match);
      if (days == null) return rule;
      return _every(unit: rule.unit, amount: rule.interval, days: days);
    },
  ),
  (
    phrasePattern('(?<adverbs>$_germanAdverbs)', end: _end),
    (match) => _on(_germanDays(match, list: false)),
  ),
];

int _germanAmount(RegExpMatch match, {String digits = 'amount'}) {
  final names = match.groupNames;
  String? group(String name) =>
      names.contains(name) ? match.namedGroup(name) : null;
  if (group('nth') case final nth?) return int.parse(nth);
  if (group('ordinal') case final ordinal?) {
    return _germanOrdinals[ordinal.toLowerCase()]!;
  }
  if (group(digits) case final amount?) {
    return germanAmounts[amount.toLowerCase()] ??
        parseQuickAddAmount(amount) ??
        _tooMany;
  }
  return 1;
}

int? _germanDays(RegExpMatch match, {bool list = true}) {
  if (match.namedGroup('adverbs') case final adverbs?) {
    return weekdaysOf(adverbs, germanWeekdays, suffix: 's');
  }
  if (!list) return null;
  if (match.namedGroup('days') case final days?) {
    return weekdaysOf(days, germanWeekdays);
  }
  return null;
}

// More than the server takes in any unit.
const int _tooMany = 1 << 40;

CalendarRepeat? _on(int? days, {int weeks = 1}) => days == null || weeks == 0
    ? null
    : CalendarRepeat(
        unit: CalendarRepeatUnit.weekday,
        interval: weeks,
        weekdays: days,
      );

/// Every [amount] of [unit], on the [days] of the week where the phrase
/// names some, which only makes sense for weeks.
CalendarRepeat? _every({
  required CalendarRepeatUnit unit,
  required int amount,
  int? days,
}) {
  if (amount == 0) return null;
  if (days == null) return CalendarRepeat(unit: unit, interval: amount);
  return switch (unit) {
    CalendarRepeatUnit.week => _on(days, weeks: amount),
    CalendarRepeatUnit.day when amount % 7 == 0 => _on(
      days,
      weeks: amount ~/ 7,
    ),
    _ => null,
  };
}

/// [repeat] for a server without calendar repeats: one on a single day of
/// the week is every week from that day on; null for several days, which it
/// can't keep.
QuickAddRepeat? plainRepeat(CalendarRepeat repeat) {
  final days = [
    for (var day = DateTime.monday; day <= DateTime.sunday; day++)
      if (repeat.repeatsOn(day)) day,
  ];
  final unit = switch (repeat.unit) {
    CalendarRepeatUnit.hour => QuickAddRepeatUnit.hours,
    CalendarRepeatUnit.day => QuickAddRepeatUnit.days,
    CalendarRepeatUnit.week => QuickAddRepeatUnit.weeks,
    CalendarRepeatUnit.weekday when days.length == 1 =>
      QuickAddRepeatUnit.weeks,
    CalendarRepeatUnit.month => QuickAddRepeatUnit.months,
    CalendarRepeatUnit.year => QuickAddRepeatUnit.years,
    CalendarRepeatUnit.weekday ||
    CalendarRepeatUnit.minute ||
    CalendarRepeatUnit.second => null,
  };
  return unit == null
      ? null
      : QuickAddRepeat(
          amount: repeat.interval,
          unit: unit,
          weekday: days.firstOrNull,
        );
}

/// The first repeat of [text] in one of [languages], removed from it.
/// German comes first, as German titles borrow English words (`Daily
/// vorbereiten jeden Montag`). One that the server doesn't take, as [keeps]
/// says, stays in the text.
FoundRepeat parseCalendarRepeat(
  String text,
  Set<QuickAddLanguage> languages, {
  bool Function(CalendarRepeat repeat)? keeps,
}) {
  String? tooLong;
  for (final (pattern, repeatOf) in [
    if (languages.contains(QuickAddLanguage.german)) ..._german,
    if (languages.contains(QuickAddLanguage.english)) ..._english,
  ]) {
    for (final match in pattern.allMatches(text)) {
      final repeat = repeatOf(match);
      if (repeat == null || !(keeps?.call(repeat) ?? true)) continue;
      if (repeat.interval > CalendarRepeat.maxInterval(repeat.unit)) {
        tooLong ??= match[0];
        continue;
      }
      return (
        text: withoutPhrase(text, match.start, match.end),
        repeat: repeat,
        phrase: match[0],
        tooLong: null,
      );
    }
  }
  return (text: text, repeat: null, phrase: null, tooLong: tooLong);
}
