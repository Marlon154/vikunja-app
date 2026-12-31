// The parts of a pattern follow each other without a space.
// ignore_for_file: missing_whitespace_between_adjacent_strings

import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/src/quick_add/amounts.dart';
import 'package:vikunja_logic/src/quick_add/date_parser.dart' as upstream;
import 'package:vikunja_logic/src/quick_add/fork/duration_parser.dart';
import 'package:vikunja_logic/src/quick_add/fork/quick_add_syntax.dart';
import 'package:vikunja_logic/src/quick_add/fork/title_phrase.dart';
import 'package:vikunja_logic/src/quick_add/fork/weekday_names.dart';
import 'package:vikunja_logic/src/time/day_interval.dart';
import 'package:vikunja_logic/src/time/default_time.dart';

typedef FoundDate = ({String text, DateTime? date, List<String> phrases});

/// A day, or with `exact` a moment, read from a title.
typedef _Day = ({int start, int end, DateTime day, bool exact, _DayPart? part});

typedef _Time = ({int start, int end, int hour, int minute});

/// A part of the day German names: `heute Abend`, `Montag früh`.
enum _DayPart {
  morning(9),
  noon(12),
  afternoon(15),
  evening(21),
  night(23);

  new(this.hour);

  final int hour;

  /// The clock hour [spoken] means then: `heute Abend um 8` is 20:00.
  /// Hours past midnight belong to the next day.
  ({int hour, int days}) at(int spoken) => switch (this) {
    night when spoken < 6 => (hour: spoken, days: 1),
    noon when spoken > 0 && spoken < 6 => (hour: spoken + 12, days: 0),
    afternoon ||
    evening ||
    night when spoken > 0 && spoken < 12 => (hour: spoken + 12, days: 0),
    _ => (hour: spoken, days: 0),
  };
}

const Map<String, _DayPart> _dayParts = {
  'früh': _DayPart.morning, //
  'frueh': _DayPart.morning,
  'morgen': _DayPart.morning,
  'morgens': _DayPart.morning,
  'vormittag': _DayPart.morning,
  'vormittags': _DayPart.morning,
  'mittag': _DayPart.noon,
  'mittags': _DayPart.noon,
  'nachmittag': _DayPart.afternoon,
  'nachmittags': _DayPart.afternoon,
  'abend': _DayPart.evening,
  'abends': _DayPart.evening,
  'nacht': _DayPart.night,
  'nachts': _DayPart.night,
};

const _months = {
  'januar': 1, 'jänner': 1, 'jan': 1, //
  'februar': 2, 'feb': 2,
  'märz': 3, 'maerz': 3, 'mär': 3, 'mrz': 3,
  'april': 4, 'apr': 4,
  'mai': 5,
  'juni': 6, 'jun': 6,
  'juli': 7, 'jul': 7,
  'august': 8, 'aug': 8,
  'september': 9, 'sept': 9, 'sep': 9,
  'oktober': 10, 'okt': 10,
  'november': 11, 'nov': 11,
  'dezember': 12, 'dez': 12,
};

// Words before a day or a time that make it something else than when the
// task is due: `Protokoll vom Montag`, `ab 14 Uhr`, `Den Dienstag`.
const _notDueAfter = {
  'vom', 'von', 'ab', 'seit', 'für', 'fuer', 'nach', 'vor', 'gegen', //
  'zwischen', 'statt', 'ohne', 'mit', 'im', 'halb', 'viertel', 'oder',
  'und', 'den', 'der', 'die', 'das', 'dem', 'des', 'ein', 'eine', 'einen',
  'einem', 'einer', 'jeden', 'jede', 'jedes', 'alle', 'guten',
};

// What German counts with a number and a dot: `am 1. Advent`.
const _counted = [
  'advent', 'geburtstag', 'jahrestag', 'hochzeitstag', 'todestag', //
  'weihnachtstag', 'weihnachtsfeiertag', 'ostertag', 'stock', 'etage', 'og',
  'mal', 'platz', 'rang', 'klasse', 'liga', 'semester', 'quartal', 'halbjahr',
  'halbzeit', 'spieltag', 'kapitel', 'teil', 'band', 'akt', 'satz', 'runde',
  'versuch', 'termin', 'treffen', 'tag', 'woche', 'monat', 'jahr',
  'jahrhundert', 'stelle', 'schritt', 'preis',
];

const _yearlessDay = r'[0-3]?[0-9]\. ?[01]?[0-9]\.?';
const _numericDate =
    '(?:[0-9]{4}[-/][01]?[0-9][-/][0-3]?[0-9]'
    '|[0-3]?[0-9]/[0-3]?[0-9](?:/[0-9]{2}(?:[0-9]{2})?)?'
    r'|[0-3]?[0-9]\. ?[01]?[0-9]\. ?[0-9]{4}\.?'
    r'|[0-3]?[0-9]\.[01]?[0-9]\.[0-9]{2}\.?'
    '|$_yearlessDay)';

final String _monthDate =
    r'[0-3]?[0-9]\.? '
    '(?:${anyOf(_months.keys)})(?:\\.(?! ?[0-9]{1,2}\\.))?(?: [0-9]{4})?';

const _clock = '[0-2]?[0-9](?:[:.][0-5][0-9])?(?: ?uhr)?';

const _rangeJoint = r'(?: ?[-\u2013/] ?| bis (?:zum )?| oder | und )';

/// Days and times that are two or more, which are a span or a choice and
/// no due date: `17.-19.12.`, `Montag oder Dienstag`, `14 bis 16 Uhr`.
final List<RegExp> _numericRanges = [
  RegExp(
    '$phraseStart(?:$_numericDate|[0-3]?[0-9]\\.)'
    '(?:$_rangeJoint(?:$_numericDate))+(?![0-9])',
    caseSensitive: false,
    unicode: true,
  ),
];

final List<RegExp> _germanRanges = [
  phrasePattern(r'(?:vom|von|ab|seit|nach|vor) [0-3]?[0-9]\.', end: ''),
  phrasePattern(
    '(?:$germanWeekday)'
    '(?:(?:, | ?[-\u2013/] ?| bis (?:zum )?| oder | und )(?:$germanWeekday))+',
  ),
  phrasePattern(
    '(?:$_monthDate|$_numericDate|[0-3]?[0-9]\\.)'
    '(?:$_rangeJoint(?:$_monthDate|[0-3]?[0-9]\\.(?! ?[0-9])))+',
  ),
  phrasePattern(
    '(?=[^a-z]*[0-9]+(?:[:.][0-9]+| uhr)?'
    '(?: ?[-\u2013] ?| bis | und | oder )[0-9]+(?:[:.][0-9]+| ?uhr))'
    '$_clock(?:(?: ?[-\u2013] ?| bis | und | oder )$_clock)+',
  ),
];

const _germanLead =
    '(?:bis (?:spätestens )?(?:am |zum )?|spätestens (?:bis )?(?:am |zum )?'
    // The `am` of `9 am 17.12.` belongs to the time.
    '|zum |(?<![0-9] )am |an )';

const String _next = 'nächste|naechste|kommende';
const String _afterNext = 'übernächste|uebernächste|uebernaechste';

final RegExp _keyword = phrasePattern(
  '(?:bis )?(?<day>heute|morgen|übermorgen|uebermorgen)'
  '(?:,? (?<part>${anyOf(_dayParts.keys)}))?',
);

final RegExp _weekend = phrasePattern(
  '(?:am |dieses |an diesem |bis (?:zum |dieses )?|zum '
  '|(?:am )?kommende[sn] )wochenende',
);

final RegExp _laterInWeek = phrasePattern(
  '(?:später|spaeter|ende) (?<week>diese[r]?|(?:$_next)[rn]?) woche',
);

final RegExp _week = phrasePattern(
  '(?:in der |bis )?(?<week>$_next|$_afterNext)n? woche'
  '(?: (?:am )?(?<weekday>$germanFullWeekday))?',
);

final RegExp _month = phrasePattern('(?:im |bis )?(?:$_next)n monat');

final RegExp _monthEnd = phrasePattern(
  '(?:bis |zum |bis zum |am )?(?:ende (?:des |dieses )?monats?|monatsende)',
);

final RegExp _inAmount = phrasePattern(
  'in (?<amount>[0-9]+|${anyOf(germanAmounts.keys)}) '
  '(?<unit>minuten?|stunden?|tag(?:en)?|wochen?|monat(?:en)?|jahr(?:en)?)',
);

final RegExp _weekday = phrasePattern(
  '(?<lead>$_germanLead)?'
  '(?:(?<which>$_next|$_afterNext|diese)[rsn]? )?'
  '(?:(?<name>$germanFullWeekday)(?: ?(?<part>${anyOf(_dayParts.keys)}))?'
  r'|(?<short>mo|di|mi|do|fr|sa|so)\.?)'
  '(?: (?<whose>$_next|$_afterNext)r woche'
  '| in (?<weeks>[0-9]{1,2}|${anyOf(germanAmounts.keys)}) wochen?)?',
);

final RegExp _namedMonth = phrasePattern(
  '$_germanLead?(?:(?:$germanWeekday)\\.?,? (?:den |der |am )?)?'
  '(?<date>(?<dayNumber>[0-3]?[0-9])\\.? (?<month>${anyOf(_months.keys)})'
  r'(?:\.(?![0-9]))?(?: (?<year>[0-9]{4}))?)',
);

final RegExp _dayNumber = phrasePattern(
  r'(?:(?:bis )?(?:spätestens )?(?:am|zum)) (?<dayNumber>[0-3]?[0-9])\.'
  '(?! ?[0-9]{1,2}\\.)(?! (?:${anyOf(_counted)}|$germanWeekday)'
  '(?![a-zäöüß]))',
  end: r'(?=\s|$|[,;:!?)])',
);

/// A day in numbers, which reads the same in every language but for the
/// order of `7/12`.
final RegExp _numbers = RegExp(
  '$phraseStart(?<lead>$_germanLead|on |by )?'
  '(?:(?:$germanWeekday)\\.?,? (?:den |der |am )?)?'
  '(?<date>'
  '(?<year1>[0-9]{4})[-/](?<month1>[01]?[0-9])[-/](?<day1>[0-3]?[0-9])'
  '|(?<first>[0-3]?[0-9])/(?<second>[0-3]?[0-9])'
  '(?:/(?<year2>[0-9]{4}|[0-9]{2}))?'
  r'|(?<day3>[0-3]?[0-9])\. ?(?<month3>[01]?[0-9])'
  r'(?:\. ?(?<year3>[0-9]{4})|\.(?<year4>[0-9]{2}))(?:\.(?!\S))?'
  r'|(?<day5>[0-3]?[0-9])\.(?<month5>[01]?[0-9])(?<dot>\.)?'
  r'|(?<day6>[0-3]?[0-9])\. (?<month6>[01]?[0-9])\.'
  r')(?![0-9]|\.[0-9]|[/-][0-9])',
  caseSensitive: false,
  unicode: true,
);

/// Any number a date could be made of, whether or not it is one.
final RegExp _looksNumeric = RegExp(
  '$phraseStart(?:$_numericDate)(?:\\.[0-9]+)*(?!\\S*[a-z])',
  caseSensitive: false,
  unicode: true,
);

final _versionWord = RegExp(
  r'(?:^|\s)(?:v|ver|version|release|rel|build|update|patch|rc|beta|alpha'
  r'|kapitel|abschnitt|seite|folie|teil|nr\.?) $',
  caseSensitive: false,
);

final RegExp _uhr = phrasePattern(
  r'(?:um |ca\.? |@ |(?:bis )?spätestens (?:um )?|bis (?:um |ca\.? )?)?'
  '(?<hour>[0-2]?[0-9])(?:[:.](?<minute>[0-5][0-9]))? ?uhr'
  '(?: (?<part>${anyOf(_dayParts.keys.where((part) => part != 'morgen'))}))?',
);

final RegExp _um = phrasePattern(
  'um (?<hour>[0-2]?[0-9])(?:[:.](?<minute>[0-5][0-9]))?',
  end: r'(?![\p{L}\p{N}:%]|\.[0-9]|-[0-9])',
);

// Right after a day a clock time needs no word: `morgen, 14:30`.
final _afterDay = RegExp(
  ',? (?:(?:um|bis|@|at) )?(?<hour>[0-2]?[0-9])[:.](?<minute>[0-5][0-9])'
  r'(?: ?uhr)?(?![\p{L}\p{N}:]|\.[0-9]| ?[-\u2013] ?[0-9]| bis [0-9])',
  caseSensitive: false,
  unicode: true,
);

final _atSign = RegExp(
  '$phraseStart(?<at>at|@) (?<hour>[0-9][0-9]?)(?::(?<minute>[0-9][0-9]))?'
  r'(?: ?(?<half>[ap])m)?(?![\w:])',
  caseSensitive: false,
);

// What `um 9` can mean besides a time: `um 9 prozent steigen`.
final _amountAfter = RegExp(
  '^ ?(?:%|€|euro|prozent|minuten?|stunden?|tagen?|wochen?|monaten?|jahren?'
  '|plätze|punkte|grad|meter|km|kg)',
  caseSensitive: false,
);

final _timeAhead = RegExp(
  '^,? (?:(?:um|at|@|ab|bis|gegen|von) )?[0-2]?[0-9]'
  '(?:[:.][0-5][0-9]|(?:[:.][0-5][0-9])? ?uhr|[-\u2013][0-9]+ ?uhr| ?[ap]m)'
  '|^,? (?:um|at|@|ab) [0-2]?[0-9](?![0-9])',
  caseSensitive: false,
);

// Punctuation or a person's prefix, which end what the date belongs to.
final _marked = RegExp(r'^\s*[,;:)@+]');

final _capital = RegExp(r'^\s+\p{Lu}', unicode: true);

/// The due date of [text] in the languages of [syntax], removed from it: a
/// day, a time or both, in German first, whose words a title mixes with
/// English ones (`Review tomorrow um 14 Uhr`). English words are read by
/// upstream's parser.
FoundDate parseForkDate(
  String text,
  DateTime now, {
  required QuickAddSyntax syntax,
  ClockTime? defaultTime,
}) {
  final german = syntax.languages.contains(QuickAddLanguage.german);
  final english = syntax.languages.contains(QuickAddLanguage.english);
  final spans = [
    for (final range in [..._numericRanges, if (german) ..._germanRanges])
      for (final match in range.allMatches(text)) (match.start, match.end),
  ];
  final days = <_Day>[];
  void consider(RegExpMatch match, _Day? Function(RegExpMatch match) dayOf) {
    final (start, end) = (match.start, match.end);
    if (spans.any((span) => start < span.$2 && span.$1 < end)) return;
    final day = dayOf(match);
    if (day == null) {
      spans.add((start, end));
    } else {
      days.add(day);
    }
  }

  for (final match in _numbers.allMatches(text)) {
    // `um 14.10` is a time.
    if (wordBefore(text, match.start) == 'um') continue;
    consider(match, (match) => _numericDay(text, match, now, syntax));
  }
  if (german) {
    for (final (pattern, dayOf) in <(RegExp, _GermanDay)>[
      (_namedMonth, _namedMonthDay),
      (_dayNumber, _nextDayNumber),
      (_monthEnd, _endOfMonth),
      (_month, _nextMonth),
      (_laterInWeek, _laterDay),
      (_week, _weekDay),
      (_weekend, _weekendDay),
      (_inAmount, _afterAmount),
      (_weekday, _weekdayDay),
      (_keyword, _keywordDay),
    ]) {
      for (final match in pattern.allMatches(text)) {
        if (_notDueAfter.contains(wordBefore(text, match.start))) {
          consider(match, (_) => null);
        } else {
          consider(match, (match) => dayOf(text, match, now));
        }
      }
    }
  }
  // The longest of the first, as `Montag, den 15. Februar` holds a weekday
  // of its own.
  days.sort(
    (a, b) => a.start != b.start
        ? a.start.compareTo(b.start)
        : b.end.compareTo(a.end),
  );
  if (days.firstOrNull case final day?) {
    return _withTime(text, day, now, defaultTime, syntax, spans);
  }

  if (german) {
    if (_germanTime(text, spans) case final time?) {
      final rest = withoutPhrase(text, time.start, time.end);
      final phrase = text.substring(time.start, time.end);
      final found = english
          ? _englishDate(rest, now, defaultTime, syntax)
          : (text: rest, date: null, phrases: const <String>[]);
      final day = found.date ?? now;
      return (
        text: found.text,
        date: DateTime(day.year, day.month, day.day, time.hour, time.minute),
        phrases: [...found.phrases, phrase],
      );
    }
  }
  if (english) {
    return _englishDate(text, now, defaultTime, syntax, spans: spans);
  }
  if (_clockTime(text, words: false) case final time?) {
    return (
      text: withoutPhrase(text, time.start, time.end),
      date: DateTime(now.year, now.month, now.day, time.hour, time.minute),
      phrases: [text.substring(time.start, time.end)],
    );
  }
  return (text: text, date: null, phrases: const []);
}

FoundDate _withTime(
  String text,
  _Day day,
  DateTime now,
  ClockTime? defaultTime,
  QuickAddSyntax syntax,
  List<(int, int)> spans,
) {
  final phrase = text.substring(day.start, day.end);
  if (day.exact) {
    return (
      text: withoutPhrase(text, day.start, day.end),
      date: day.day,
      phrases: [phrase],
    );
  }
  DateTime at(int hour, int minute) =>
      DateTime(day.day.year, day.day.month, day.day.day, hour, minute);
  if (_afterDay.matchAsPrefix(text, day.end) case final RegExpMatch match?) {
    if (_timeOf(match) case final time?) {
      return (
        text: withoutPhrase(text, day.start, match.end),
        date: at(time.hour, time.minute),
        phrases: [phrase, match[0]!.replaceFirst(',', '').trim()],
      );
    }
  }
  final rest = withoutPhrase(text, day.start, day.end);
  final german = syntax.languages.contains(QuickAddLanguage.german);
  final time =
      (german ? _germanTime(rest, _rangesIn(rest)) : null) ??
      _clockTime(
        rest,
        words: syntax.languages.contains(QuickAddLanguage.english),
      );
  if (time == null) {
    final part = day.part;
    return (
      text: rest,
      date: part == null
          ? atDefaultTime(day.day, now: now, defaultTime: defaultTime)
          : notPassedToday(at(part.hour, 0), now: now),
      phrases: [phrase],
    );
  }
  final (:hour, :days) = day.part?.at(time.hour) ?? (hour: time.hour, days: 0);
  return (
    text: withoutPhrase(rest, time.start, time.end),
    date: at(hour + 24 * days, time.minute),
    phrases: [phrase, rest.substring(time.start, time.end)],
  );
}

List<(int, int)> _rangesIn(String text) => [
  for (final range in _germanRanges)
    for (final match in range.allMatches(text)) (match.start, match.end),
];

/// Upstream's dates in English words. The numbers read already, in the
/// order the user chose, and [spans] stand behind one character each
/// meanwhile, so that they stay text.
FoundDate _englishDate(
  String text,
  DateTime now,
  ClockTime? defaultTime,
  QuickAddSyntax syntax, {
  List<(int, int)> spans = const [],
}) {
  final masked = [
    ...spans,
    for (final match in _looksNumeric.allMatches(text))
      (match.start, match.end),
  ]..sort((a, b) => a.$1.compareTo(b.$1));
  final hidden = <String>[];
  final shown = StringBuffer();
  var at = 0;
  for (final (start, end) in masked) {
    if (start < at) continue;
    shown
      ..write(text.substring(at, start))
      ..writeCharCode(_mask + hidden.length);
    hidden.add(text.substring(start, end));
    at = end;
  }
  shown.write(text.substring(at));
  final found = upstream.parseDate(
    shown.toString(),
    now,
    defaultTime: defaultTime,
    assigneePrefix: syntax.prefixes?.assignee ?? '@',
  );
  String restore(String text) => String.fromCharCodes(text.runes)
      .replaceAllMapped(
        _maskedCharacter,
        (match) => hidden[match[0]!.codeUnitAt(0) - _mask],
      );
  return (
    text: restore(found.text),
    date: found.date,
    phrases: [for (final phrase in found.phrases) restore(phrase)],
  );
}

// Private use characters, which nobody types; the quick add service has
// U+E000 and U+E001.
const _mask = 0xE100;
final _maskedCharacter = RegExp('[\uE100-\uE1FF]');

_Time? _germanTime(String text, List<(int, int)> spans) {
  bool free(RegExpMatch match) =>
      !spans.any((span) => match.start < span.$2 && span.$1 < match.end) &&
      !_notDueAfter.contains(wordBefore(text, match.start));
  for (final match in _uhr.allMatches(text)) {
    if (!free(match)) continue;
    final time = _timeOf(match);
    if (time == null) continue;
    final part = _dayParts[match.namedGroup('part')?.toLowerCase()];
    // `2 Uhr nachts` is that hour of the day named.
    final hour = part == null || part == _DayPart.night
        ? time.hour
        : part.at(time.hour).hour;
    return (
      start: match.start,
      end: match.end,
      hour: hour,
      minute: time.minute,
    );
  }
  for (final match in _um.allMatches(text)) {
    if (!free(match)) continue;
    final after = text.substring(match.end);
    if (match.namedGroup('minute') == null &&
        (_amountAfter.hasMatch(after) ||
            // `um 9 Plätze steigen`, but `Um 9 Meeting` at the start.
            (match.start > 0 && _capital.hasMatch(after)))) {
      continue;
    }
    if (_timeOf(match) case final time?) return time;
  }
  return null;
}

_Time? _timeOf(RegExpMatch match) {
  final hour = int.parse(match.namedGroup('hour')!);
  final minute = switch (match.namedGroup('minute')) {
    final minute? => int.parse(minute),
    null => 0,
  };
  return hour < 24 || (hour == 24 && minute == 0)
      ? (start: match.start, end: match.end, hour: hour, minute: minute)
      : null;
}

/// Upstream's times after `@` and, with [words], after `at`.
_Time? _clockTime(String text, {required bool words}) {
  for (final match in _atSign.allMatches(text)) {
    if (!words && match.namedGroup('at') != '@') continue;
    final time = _timeOf(match);
    if (time == null || time.minute > 59) continue;
    final half = match.namedGroup('half')?.toLowerCase();
    if (half != null && (time.hour < 1 || time.hour > 12)) continue;
    return (
      start: time.start,
      end: time.end,
      hour: half == null ? time.hour : time.hour % 12 + (half == 'p' ? 12 : 0),
      minute: time.minute,
    );
  }
  return null;
}

typedef _GermanDay = _Day? Function(
  String text,
  RegExpMatch match,
  DateTime now,
);

_Day _found(RegExpMatch match, DateTime day, {_DayPart? part}) =>
    (start: match.start, end: match.end, day: day, exact: false, part: part);

DateTime _inDays(DateTime now, int days) =>
    DateTime(now.year, now.month, now.day + days);

_Day? _numericDay(
  String text,
  RegExpMatch match,
  DateTime now,
  QuickAddSyntax syntax,
) {
  int? number(String group) => switch (match.namedGroup(group)) {
    final digits? => int.parse(digits),
    null => null,
  };
  final dateStart = match.end - match.namedGroup('date')!.length;
  final before = wordBefore(text, match.start);
  final after = text.substring(match.end);
  final lead = match.start < dateStart;
  final dottedDay = number('day3') ?? number('day5') ?? number('day6');
  final yearless =
      match.namedGroup('day5') != null ||
      match.namedGroup('day6') != null ||
      (match.namedGroup('first') != null && match.namedGroup('year2') == null);
  if (_notDueAfter.contains(before)) return null;
  if (yearless && _versionWord.hasMatch(text.substring(0, dateStart))) {
    return null;
  }
  final ends = after.trim().isEmpty || _timeAhead.hasMatch(after);
  final dotted =
      dottedDay != null &&
      (match.namedGroup('day5') == null || match.namedGroup('dot') != null);
  if (!lead && !ends) {
    final starts = text.substring(0, match.start).trim().isEmpty;
    if (dotted) {
      // `Treffen 7.12. Tom` may as well be the 7.12th; `7. 12. Paket` not.
      if (!starts && _capital.hasMatch(after)) return null;
    } else if ((!starts || dottedDay != null) && !_marked.hasMatch(after)) {
      return null;
    }
  }
  DateTime? date;
  if (number('year1') case final year?) {
    date = _realDate(year, number('month1')!, number('day1')!);
  } else if (dottedDay != null) {
    final month = number('month3') ?? number('month5') ?? number('month6')!;
    final year = number('year3') ?? _fullYear(number('year4'));
    date = year == null
        ? _nextDate(month, dottedDay, now)
        : _realDate(year, month, dottedDay);
    // `Oma 17.02.1948` says when that was.
    if (date != null && date.year < now.year) return null;
  } else {
    final (first, second) = (number('first')!, number('second')!);
    final year = _fullYear(number('year2'));
    DateTime? dateOf(int month, int day) =>
        year == null ? _nextDate(month, day, now) : _realDate(year, month, day);
    date = syntax.dateOrder == QuickAddDateOrder.dayFirst
        ? dateOf(second, first) ?? dateOf(first, second)
        : dateOf(first, second) ?? dateOf(second, first);
  }
  return date == null ? null : _found(match, date);
}

int? _fullYear(int? year) => switch (year) {
  null => null,
  final year when year < 50 => 2000 + year,
  final year when year < 100 => 1900 + year,
  final year => year,
};

DateTime? _realDate(int year, int month, int day) {
  if (month < 1 || month > 12 || day < 1) return null;
  final date = DateTime(year, month, day);
  return date.day == day ? date : null;
}

/// The next such day from [now] on; a 29 February waits for a leap year.
DateTime? _nextDate(int month, int day, DateTime now) {
  final today = _inDays(now, 0);
  for (var year = now.year; year <= now.year + 4; year++) {
    if (_realDate(year, month, day) case final date?
        when !date.isBefore(today)) {
      return date;
    }
  }
  return null;
}

_Day? _namedMonthDay(String text, RegExpMatch match, DateTime now) {
  final month = _months[match.namedGroup('month')!.toLowerCase()]!;
  final day = int.parse(match.namedGroup('dayNumber')!);
  final date = switch (match.namedGroup('year')) {
    final year? => _realDate(int.parse(year), month, day),
    null => _nextDate(month, day, now),
  };
  return date == null || date.year < now.year ? null : _found(match, date);
}

_Day? _nextDayNumber(String text, RegExpMatch match, DateTime now) {
  final day = int.parse(match.namedGroup('dayNumber')!);
  if (day < 1 || day > 31) return null;
  for (var month = 0; month < 3; month++) {
    final date = _realDate(
      now.year + (now.month - 1 + month) ~/ 12,
      (now.month - 1 + month) % 12 + 1,
      day,
    );
    if (date != null && !date.isBefore(_inDays(now, 0))) {
      return _found(match, date);
    }
  }
  return null;
}

_Day? _endOfMonth(String text, RegExpMatch match, DateTime now) =>
    _found(match, DateTime(now.year, now.month + 1, 0), part: _DayPart.morning);

_Day? _nextMonth(String text, RegExpMatch match, DateTime now) =>
    _found(match, DateTime(now.year, now.month + 1));

_Day? _laterDay(String text, RegExpMatch match, DateTime now) => _found(
  match,
  _inDays(
    now,
    calculateDayInterval(
      match.namedGroup('week')!.toLowerCase().startsWith('diese')
          ? DayInterval.laterThisWeek
          : DayInterval.laterNextWeek,
      now,
    ),
  ),
);

_Day? _weekendDay(String text, RegExpMatch match, DateTime now) => _found(
  match,
  _inDays(now, calculateDayInterval(DayInterval.thisWeekend, now)),
);

int _weeksAhead(String which) =>
    which.toLowerCase().startsWith('ü') ||
        which.toLowerCase().startsWith('ueber')
    ? 2
    : 1;

/// [weekday] of the week that starts [weeks] Mondays from now.
DateTime _inWeek(DateTime now, int weeks, String weekday) {
  final day = (germanWeekdays[weekday.toLowerCase()]! + 6) % 7;
  return _inDays(now, 1 - now.weekday + 7 * weeks + day);
}

_Day? _weekDay(String text, RegExpMatch match, DateTime now) {
  final weeks = _weeksAhead(match.namedGroup('week')!);
  return _found(match, switch (match.namedGroup('weekday')) {
    final weekday? => _inWeek(now, weeks, weekday),
    null => _inDays(now, 7 * weeks),
  });
}

_Day? _afterAmount(String text, RegExpMatch match, DateTime now) {
  final word = match.namedGroup('amount')!.toLowerCase();
  final amount = germanAmounts[word] ?? parseQuickAddAmount(word);
  if (amount == null) return null;
  final unit = match.namedGroup('unit')!.toLowerCase();
  bool counts(String name) => unit.startsWith(name);
  final date = DateTime(
    now.year + (counts('jahr') ? amount : 0),
    now.month + (counts('monat') ? amount : 0),
    now.day +
        (counts('tag')
            ? amount
            : counts('woche')
            ? 7 * amount
            : 0),
    now.hour + (counts('stunde') ? amount : 0),
    now.minute + (counts('minute') ? amount : 0),
    now.second,
  );
  // Vikunja refuses the extended ISO form that a later year needs.
  if (date.year > 9999) return null;
  return (
    start: match.start,
    end: match.end,
    day: date,
    exact: true,
    part: null,
  );
}

final _monthFollows = RegExp(
  '^ (?:im (?:monat|jahr|quartal)|des (?:monats|jahres))',
  caseSensitive: false,
);

final _ordinalBefore = RegExp(
  r'^(?:[0-9]+\.|(?:erst|zweit|dritt|viert|letzt)e[nrs]?)$',
);

_Day? _weekdayDay(String text, RegExpMatch match, DateTime now) {
  final after = text.substring(match.end);
  if (_monthFollows.hasMatch(after) ||
      _ordinalBefore.hasMatch(wordBefore(text, match.start))) {
    return null;
  }
  final which = match.namedGroup('which');
  final whose = match.namedGroup('whose');
  final short = match.namedGroup('short');
  if (short != null) {
    // `So geht es nicht`, `Do it yourself`: two letters need a word around
    // them that makes them a day.
    final words = match.namedGroup('lead') != null || which != null;
    if (short == 'so' || short == 'do') return null;
    if (!words && !_timeAhead.hasMatch(after)) return null;
  }
  final name = match.namedGroup('name') ?? short!;
  final part = _dayParts[match.namedGroup('part')?.toLowerCase()];
  if (whose != null) {
    return _found(match, _inWeek(now, _weeksAhead(whose), name), part: part);
  }
  var days = (germanWeekdays[name.toLowerCase()]! - now.weekday) % 7;
  if (which != null) {
    if (_weeksAhead(which) == 2) {
      days += 7;
    } else if (days == 0 && !which.toLowerCase().startsWith('diese')) {
      days = 7;
    }
  }
  if (match.namedGroup('weeks') case final weeks?) {
    days += 7 * (germanAmounts[weeks.toLowerCase()] ?? int.parse(weeks));
  }
  return _found(match, _inDays(now, days), part: part);
}

_Day? _keywordDay(String text, RegExpMatch match, DateTime now) {
  // `Tee am Morgen`, `Anruf um 9 morgen`.
  if (wordBefore(text, match.start) == 'am') return null;
  return _found(
    match,
    _inDays(now, switch (match.namedGroup('day')!.toLowerCase()) {
      'heute' => 0,
      'morgen' => 1,
      _ => 2,
    }),
    part: _dayParts[match.namedGroup('part')?.toLowerCase()],
  );
}
