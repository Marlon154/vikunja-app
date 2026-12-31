import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/src/quick_add/fork/title_phrase.dart';

/// Weekday names by the bit [CalendarRepeat.weekdays] has for them.
const englishWeekdays = {
  'sunday': 0, 'sun': 0, //
  'monday': 1, 'mon': 1,
  'tuesday': 2, 'tues': 2, 'tue': 2,
  'wednesday': 3, 'wed': 3,
  'thursday': 4, 'thurs': 4, 'thur': 4, 'thu': 4,
  'friday': 5, 'fri': 5,
  'saturday': 6, 'sat': 6,
};

const germanWeekdays = {
  'sonntag': 0, 'so': 0, //
  'montag': 1, 'mo': 1,
  'dienstag': 2, 'di': 2,
  'mittwoch': 3, 'mi': 3,
  'donnerstag': 4, 'do': 4,
  'freitag': 5, 'fr': 5,
  'samstag': 6, 'sonnabend': 6, 'sa': 6,
};

final String englishWeekday = anyOf(englishWeekdays.keys);
final String germanWeekday = anyOf(germanWeekdays.keys);
final String germanFullWeekday = anyOf(
  germanWeekdays.keys.where((name) => name.length > 2),
);

const _joints = {'bis', '-', '\u2013'};

/// The days [list] names, such as `mon, wed and fri` or `Mo-Fr`, as
/// [CalendarRepeat.weekdays]; null when it is a single `so` or `do` in
/// lower case, which are words (`jeden so behandeln`).
int? weekdaysOf(String list, Map<String, int> names, {String suffix = ''}) {
  final word = RegExp(
    '(${anyOf(names.keys)})$suffix(?![a-z])|bis|[-\u2013]',
    caseSensitive: false,
  );
  final found = word.allMatches(list).toList();
  if (found.length == 1 && (list == 'so' || list == 'do')) return null;
  var days = 0;
  int? from;
  var range = false;
  for (final match in found) {
    final text = match[0]!.toLowerCase();
    if (_joints.contains(text)) {
      range = true;
      continue;
    }
    final day = names[match[1]!.toLowerCase()]!;
    if (range && from != null) {
      for (var next = from; next != day; next = (next + 1) % 7) {
        days |= 1 << next;
      }
    }
    days |= 1 << day;
    from = day;
    range = false;
  }
  return days;
}
