import 'package:flutter_test/flutter_test.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/vikunja_logic.dart';

const QuickAddLanguage _english = QuickAddLanguage.english;
const QuickAddLanguage _german = QuickAddLanguage.german;

void main() {
  // A Wednesday.
  final now = DateTime(2027, 2, 10, 10, 30);

  ParsedTaskText parse(
    String text, {
    Set<QuickAddLanguage> languages = const {_german, _english},
    QuickAddDateOrder order = QuickAddDateOrder.dayFirst,
    ClockTime? defaultTime,
    QuickAddPrefixes? prefixes,
    bool calendarRepeats = true,
  }) => parseForkTaskText(
    text,
    now: now,
    syntax: QuickAddSyntax(
      prefixes: prefixes ?? quickAddPrefixes(QuickAddMagicMode.vikunja),
      languages: languages,
      dateOrder: order,
      calendarRepeats: calendarRepeats,
    ),
    defaultTime: defaultTime,
  );

  test('one title mixes both languages and the prefixes', () {
    final parsed = parse(
      'Review @bob tomorrow um 14 Uhr für 2 Stunden every week *work +Team !3',
    );

    expect(parsed.text, 'Review @bob');
    expect(parsed.date, DateTime(2027, 2, 11, 14));
    expect(parsed.duration, const Duration(hours: 2));
    expect(
      parsed.calendarRepeat,
      const CalendarRepeat(unit: CalendarRepeatUnit.week),
    );
    expect(parsed.labels, ['work']);
    expect(parsed.project, 'Team');
    expect(parsed.priority, 3);
    expect(parsed.assignees, ['bob']);
    expect(parsed.datePhrases, ['tomorrow', 'um 14 Uhr']);
    expect(parsed.durationPhrase, 'für 2 Stunden');
    expect(parsed.repeatPhrase, 'every week');
  });

  test('a German day takes an English time and duration', () {
    final parsed = parse('Review morgen at 3pm for 30 min');

    expect(parsed.text, 'Review');
    expect(parsed.date, DateTime(2027, 2, 11, 15));
    expect(parsed.duration, const Duration(minutes: 30));
  });

  test('a repeat beside a date and a time', () {
    final rent = parse('Miete am 1. jedes Monats überweisen');
    expect(rent.text, 'Miete überweisen');
    expect(rent.date, DateTime(2027, 3, 1, 12));
    expect(rent.calendarRepeat?.unit, CalendarRepeatUnit.month);

    final sport = parse('Sport jeden Montag um 18 Uhr');
    expect(sport.text, 'Sport');
    expect(sport.date, DateTime(2027, 2, 10, 18));
    expect(sport.calendarRepeat?.weekdays, 2);

    final from = parse('Miete monatlich ab 7.12.');
    expect(from.text, 'Miete ab 7.12.');
    expect(from.date, isNull);
  });

  test('without calendar repeats a repeat becomes the plain one that says the '
      'same, and one on several days stays', () {
    const weeks = QuickAddRepeatUnit.weeks;
    for (final (line, repeat) in const [
      ('jeden Tag', QuickAddRepeat(amount: 1, unit: QuickAddRepeatUnit.days)),
      ('alle 2 Wochen', QuickAddRepeat(amount: 2, unit: weeks)),
      ('monatlich', QuickAddRepeat(amount: 1, unit: QuickAddRepeatUnit.months)),
      (
        'vierteljährlich',
        QuickAddRepeat(amount: 3, unit: QuickAddRepeatUnit.months),
      ),
      ('jährlich', QuickAddRepeat(amount: 1, unit: QuickAddRepeatUnit.years)),
      ('stündlich', QuickAddRepeat(amount: 1, unit: QuickAddRepeatUnit.hours)),
      (
        'jeden Montag',
        QuickAddRepeat(amount: 1, unit: weeks, weekday: DateTime.monday),
      ),
      ('every second week', null),
      (
        'jeden zweiten Sonntag',
        QuickAddRepeat(amount: 2, unit: weeks, weekday: DateTime.sunday),
      ),
      ('jeden Mo und Do', null),
      ('werktags', null),
      ('every workday', null),
    ]) {
      final parsed = parse('Post $line', calendarRepeats: false);
      expect(parsed.repeats, repeat, reason: line);
      expect(parsed.calendarRepeat, isNull);
      expect(parsed.text, repeat == null ? 'Post $line' : 'Post');
      expect(parsed.repeatPhrase, repeat == null ? null : line);
    }

    final long = parse('Pass jede Woche alle 11 Jahre', calendarRepeats: false);
    expect(long.repeats, const QuickAddRepeat(amount: 1, unit: weeks));
    expect(
      parse('Pass alle 11 Jahre', calendarRepeats: false).tooLongRepeatPhrase,
      'alle 11 Jahre',
    );
  });

  test("the words of a language not chosen stay, and so does everything's", () {
    const german = 'Review morgen um 14 Uhr jeden Tag für 2 Stunden';
    const english = 'Review tomorrow every day for 2h';

    for (final (line, languages) in const [
      (german, {_english}),
      (english, {_german}),
      (german, <QuickAddLanguage>{}),
      (english, <QuickAddLanguage>{}),
    ]) {
      final parsed = parse(line, languages: languages);
      expect(parsed.text, line);
      expect(parsed.date, isNull);
      expect(parsed.duration, isNull);
      expect(parsed.calendarRepeat, isNull);
    }
  });

  test('dates in numbers need no language', () {
    for (final (line, title, date) in [
      ('Paket 7.12.', 'Paket', DateTime(2027, 12, 7, 12)),
      ('Paket 7/12', 'Paket', DateTime(2027, 12, 7, 12)),
      ('Paket 2027-12-07 @ 14:00', 'Paket', DateTime(2027, 12, 7, 14)),
      ('Paket jan 21', 'Paket jan 21', null),
    ]) {
      final parsed = parse(line, languages: const {});
      expect(parsed.text, title);
      expect(parsed.date, date, reason: line);
    }
  });

  test('a day without a time takes the default time, a given one stays', () {
    const time = ClockTime(14, 45);
    for (final day in [
      'morgen',
      'Montag',
      'nächsten Monat',
      '7.12.',
      '17. Februar',
      'am 17.',
      '7/12',
      'tomorrow',
    ]) {
      final date = parse('Paket $day', defaultTime: time).date!;
      expect((date.hour, date.minute), (14, 45), reason: day);
    }
    expect(
      parse('Paket 7.12. um 9', defaultTime: time).date,
      DateTime(2027, 12, 7, 9),
    );
    expect(
      parse('Paket heute Abend', defaultTime: time).date,
      DateTime(2027, 2, 10, 21),
    );
  });

  test('a date before a person, a label or punctuation is one', () {
    expect(parse('Arzt 17.12. @anna').date, DateTime(2027, 12, 17, 12));
    expect(parse('Arzt 17.12. @anna').text, 'Arzt @anna');
    expect(parse('Miete 5.3. *bills').date, DateTime(2027, 3, 5, 12));
    expect(parse('Ruf Bob an morgen.').text, 'Ruf Bob an.');
    expect(parse('Arzt 17.12.2027.').text, 'Arzt');
    expect(parse('Call 9 am 17.12.').text, 'Call 9 am');
  });

  test('a repeat longer than the server takes stays and is named', () {
    for (final line in ['Pay every 11 years', 'Zahlen alle 11 Jahre']) {
      final parsed = parse(line);
      expect(parsed.text, line);
      expect(parsed.calendarRepeat, isNull);
      expect(parsed.tooLongRepeatPhrase, isNotNull);
    }
    expect(parse('Pay every 10 years').calendarRepeat?.interval, 10);
  });

  test('a repeat too long gives way to another one', () {
    final parsed = parse('Renew every 11 years. Water plants daily');

    expect(parsed.text, 'Renew every 11 years. Water plants');
    expect(parsed.calendarRepeat?.unit, CalendarRepeatUnit.day);
    expect(parsed.tooLongRepeatPhrase, isNull);
  });

  test('own prefixes replace the usual ones', () {
    const own = (label: '#', project: '/', priority: '~', assignee: '%');
    final parsed = parse('Call *Bob* #work /Team ~4 %anna', prefixes: own);

    expect(parsed.text, 'Call *Bob* %anna');
    expect(parsed.labels, ['work']);
    expect(parsed.project, 'Team');
    expect(parsed.priority, 4);
    expect(parsed.assignees, ['anna']);
    expect(quickAddPrefixes(QuickAddMagicMode.custom, custom: own), own);
    expect(
      quickAddPrefixes(QuickAddMagicMode.custom),
      quickAddPrefixes(QuickAddMagicMode.vikunja),
    );
  });

  test('a line in quotes and magic turned off read nothing', () {
    expect(parse('"Review morgen für 2h"').text, 'Review morgen für 2h');
    final off = parseForkTaskText(
      'Review morgen',
      now: now,
      syntax: const QuickAddSyntax(prefixes: null, languages: {_german}),
    );
    expect(off.text, 'Review morgen');
    expect(off.date, isNull);
  });

  test('the languages are English and the interface language until chosen', () {
    Set<QuickAddLanguage> of(List<String>? chosen, Set<String> interfaces) =>
        QuickAddLanguage.resolve(chosen, interfaces: interfaces);

    expect(of(null, {'en'}), {_english});
    expect(of(null, {'de'}), {_english, _german});
    expect(of(null, {'fr'}), {_english});
    expect(of(null, {'en', 'de'}), {_english, _german});
    expect(of(['de'], {'en'}), {_german});
    expect(of([], {'de'}), isEmpty);
    expect(of(['xx', 'de'], {'en'}), {_german});
  });

  test('the order of 7/12 is the one people write where the user is', () {
    for (final (language, region, order) in [
      ('en', null, QuickAddDateOrder.monthFirst),
      ('en', 'US', QuickAddDateOrder.monthFirst),
      ('en', 'GB', QuickAddDateOrder.dayFirst),
      ('de', null, QuickAddDateOrder.dayFirst),
      ('uk', 'UA', QuickAddDateOrder.dayFirst),
    ]) {
      expect(QuickAddDateOrder.of(language: language, region: region), order);
    }
    expect(QuickAddDateOrder.fromWire('dayFirst'), QuickAddDateOrder.dayFirst);
    expect(QuickAddDateOrder.fromWire('yearFirst'), isNull);
  });

  test('a duration stays in the title for a server without one', () {
    final parsed = parseForkTaskText(
      'Review morgen für 2 Stunden',
      now: now,
      syntax: QuickAddSyntax(
        prefixes: quickAddPrefixes(QuickAddMagicMode.vikunja),
        languages: const {_german},
        durations: false,
      ),
    );
    expect(parsed.text, 'Review für 2 Stunden');
    expect(parsed.duration, isNull);
  });

  test('a long line is read in time', () {
    final line = 'Treffen am 3. Montag, Di 7.12 um 9 Uhr und 14 ' * 200;
    final watch = Stopwatch()..start();
    parse(line);
    expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
  });
}
