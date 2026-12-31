// Quick add lines from the web app of this fork's server
// (Copyright 2018-present Vikunja and contributors, AGPL-3.0-or-later), see
// NOTICE.md.

import 'package:flutter_test/flutter_test.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/vikunja_logic.dart';

/// A Wednesday.
final _now = DateTime(2027, 2, 10, 10, 30);

ParsedTaskText _parse(
  String text, {
  Set<QuickAddLanguage> languages = const {
    QuickAddLanguage.german,
    QuickAddLanguage.english,
  },
  QuickAddDateOrder order = QuickAddDateOrder.dayFirst,
  ClockTime? defaultTime,
}) => parseForkTaskText(
  text,
  now: _now,
  syntax: QuickAddSyntax(
    prefixes: quickAddPrefixes(QuickAddMagicMode.vikunja),
    languages: languages,
    dateOrder: order,
  ),
  defaultTime: defaultTime,
);

String _date(DateTime? date) =>
    date == null ? 'none' : date.toString().substring(0, 16);

void main() {
  group('days', () {
    for (final (line, title, date) in [
      ('heute einkaufen', 'einkaufen', '2027-02-10 12:00'),
      ('Müll heute rausbringen', 'Müll rausbringen', '2027-02-10 12:00'),
      ('Müll heute Abend rausbringen', 'Müll rausbringen', '2027-02-10 21:00'),
      ('heute früh joggen', 'joggen', '2027-02-10 23:59'),
      ('Paket morgen abholen', 'Paket abholen', '2027-02-11 12:00'),
      ('Morgen: Paket abholen', 'Paket abholen', '2027-02-11 12:00'),
      ('morgen früh joggen', 'joggen', '2027-02-11 09:00'),
      ('Bericht bis morgen', 'Bericht', '2027-02-11 12:00'),
      ('Paket übermorgen abholen', 'Paket abholen', '2027-02-12 12:00'),
      ('Paket uebermorgen abholen', 'Paket abholen', '2027-02-12 12:00'),
      ('Rasen am Wochenende mähen', 'Rasen mähen', '2027-02-13 12:00'),
      ('dieses Wochenende grillen', 'grillen', '2027-02-13 12:00'),
      ('Buch bis zum Wochenende lesen', 'Buch lesen', '2027-02-13 12:00'),
      ('Anruf später diese Woche', 'Anruf', '2027-02-12 12:00'),
      ('Anruf nächste Woche', 'Anruf', '2027-02-17 12:00'),
      ('Anruf naechste woche', 'Anruf', '2027-02-17 12:00'),
      ('Anruf übernächste Woche', 'Anruf', '2027-02-24 12:00'),
      ('Anruf später nächste Woche', 'Anruf', '2027-02-19 12:00'),
      ('Reise nächsten Monat buchen', 'Reise buchen', '2027-03-01 12:00'),
      ('Reise im nächsten Monat buchen', 'Reise buchen', '2027-03-01 12:00'),
      ('Abrechnung bis Ende des Monats', 'Abrechnung', '2027-02-28 09:00'),
      ('Abrechnung zum Monatsende', 'Abrechnung', '2027-02-28 09:00'),
      ('Paket in 3 Tagen abholen', 'Paket abholen', '2027-02-13 10:30'),
      ('Pizza in 20 Minuten rausholen', 'Pizza rausholen', '2027-02-10 10:50'),
      ('Nachfassen in einer Woche', 'Nachfassen', '2027-02-17 10:30'),
      ('Nachfassen in zwei Monaten', 'Nachfassen', '2027-04-10 10:30'),
    ]) {
      test('reads "$line"', () {
        final parsed = _parse(line);
        expect(parsed.text, title);
        expect(_date(parsed.date), date);
      });
    }
  });

  group('weekdays', () {
    for (final (line, title, date) in [
      ('Zahnarzt Montag', 'Zahnarzt', '2027-02-15 12:00'),
      ('Zahnarzt am Montag anrufen', 'Zahnarzt anrufen', '2027-02-15 12:00'),
      ('montag zahnarzt', 'zahnarzt', '2027-02-15 12:00'),
      ('Bericht bis Freitag', 'Bericht', '2027-02-12 12:00'),
      ('Bericht bis spätestens Freitag', 'Bericht', '2027-02-12 12:00'),
      ('Sport am Mittwoch', 'Sport', '2027-02-10 12:00'),
      ('Sport nächsten Mittwoch', 'Sport', '2027-02-17 12:00'),
      ('Sport am kommenden Freitag', 'Sport', '2027-02-12 12:00'),
      ('Kino Freitagabend', 'Kino', '2027-02-12 21:00'),
      ('Kino am Freitag Abend', 'Kino', '2027-02-12 21:00'),
      ('Montag Morgen Bericht lesen', 'Bericht lesen', '2027-02-15 09:00'),
      ('Bericht bis Fr abgeben', 'Bericht abgeben', '2027-02-12 12:00'),
      ('Mo 14 Uhr Sprechstunde', 'Sprechstunde', '2027-02-15 14:00'),
      ('Sprechstunde Montag in 2 Wochen', 'Sprechstunde', '2027-03-01 12:00'),
      ('Sprechstunde nächste Woche Montag', 'Sprechstunde', '2027-02-15 12:00'),
      (
        'Sprechstunde Freitag nächster Woche',
        'Sprechstunde',
        '2027-02-19 12:00',
      ),
    ]) {
      test('reads "$line"', () {
        final parsed = _parse(line);
        expect(parsed.text, title);
        expect(_date(parsed.date), date);
      });
    }
  });

  group('dates', () {
    for (final (line, title, date) in [
      ('Steuer 17. Februar', 'Steuer', '2027-02-17 12:00'),
      ('Steuer am 17. Feb. abgeben', 'Steuer abgeben', '2027-02-17 12:00'),
      ('Steuer bis zum 3. März', 'Steuer', '2027-03-03 12:00'),
      ('Steuer bis zum 3. Maerz', 'Steuer', '2027-03-03 12:00'),
      ('Steuer 5. Januar', 'Steuer', '2028-01-05 12:00'),
      ('Steuer 5. Januar 2029', 'Steuer', '2029-01-05 12:00'),
      ('Termin Montag, den 15. Februar', 'Termin', '2027-02-15 12:00'),
      ('Paket 7.12.', 'Paket', '2027-12-07 12:00'),
      ('Paket 07.12.', 'Paket', '2027-12-07 12:00'),
      ('Paket 7.12', 'Paket', '2027-12-07 12:00'),
      ('7.12. Paket abholen', 'Paket abholen', '2027-12-07 12:00'),
      ('7.12.: Paket abholen', 'Paket abholen', '2027-12-07 12:00'),
      ('Paket 7.12. abholen', 'Paket abholen', '2027-12-07 12:00'),
      ('Paket am 7.12. abholen', 'Paket abholen', '2027-12-07 12:00'),
      ('Paket am 7.12 abholen', 'Paket abholen', '2027-12-07 12:00'),
      ('Paket bis zum 7.12. abholen', 'Paket abholen', '2027-12-07 12:00'),
      ('Paket 7. 12.', 'Paket', '2027-12-07 12:00'),
      ('Paket 7. 12. 2028', 'Paket', '2028-12-07 12:00'),
      ('Paket 7.12.2028', 'Paket', '2028-12-07 12:00'),
      ('Paket 7.12.28 abholen', 'Paket abholen', '2028-12-07 12:00'),
      ('Paket Di, 7.12., 14 Uhr', 'Paket', '2027-12-07 14:00'),
      ('Paket 14 Uhr, 7.12.', 'Paket', '2027-12-07 14:00'),
      ('Paket, 7.12., Post', 'Paket, Post', '2027-12-07 12:00'),
      ('Paket - 7.12.', 'Paket', '2027-12-07 12:00'),
      ('Treffen 7.12. 14-16 Uhr', 'Treffen 14-16 Uhr', '2027-12-07 12:00'),
      ('Treffen 7.12. ab 14 Uhr', 'Treffen ab 14 Uhr', '2027-12-07 12:00'),
      ('Paket 10.2.', 'Paket', '2027-02-10 12:00'),
      ('Paket 9.2.', 'Paket', '2028-02-09 12:00'),
      ('Party 29.2.', 'Party', '2028-02-29 12:00'),
      ('Paket 2027-12-07', 'Paket', '2027-12-07 12:00'),
      ('Paket bis 2027-12-07 abholen', 'Paket abholen', '2027-12-07 12:00'),
      ('Rechnung am 17.', 'Rechnung', '2027-02-17 12:00'),
      ('Miete am 1. überweisen', 'Miete überweisen', '2027-03-01 12:00'),
      ('Miete zum 31. kündigen', 'Miete kündigen', '2027-03-31 12:00'),
      ('Am 15. Miete überweisen', 'Miete überweisen', '2027-02-15 12:00'),
      ('Am 3. 4 Gäste einladen', '4 Gäste einladen', '2027-03-03 12:00'),
    ]) {
      test('reads "$line"', () {
        final parsed = _parse(line);
        expect(parsed.text, title);
        expect(_date(parsed.date), date);
      });
    }
  });

  group('times', () {
    for (final (line, title, date) in [
      ('Anruf um 14 Uhr', 'Anruf', '2027-02-10 14:00'),
      ('14 Uhr Anruf', 'Anruf', '2027-02-10 14:00'),
      ('Anruf um 14:30 mit Max', 'Anruf mit Max', '2027-02-10 14:30'),
      ('Anruf um 14.30 Uhr', 'Anruf', '2027-02-10 14:30'),
      ('Anruf um 14.10', 'Anruf', '2027-02-10 14:10'),
      ('um 9 anrufen', 'anrufen', '2027-02-10 09:00'),
      ('Um 9 Meeting mit Anna', 'Meeting mit Anna', '2027-02-10 09:00'),
      ('Anruf um 8 Uhr abends', 'Anruf', '2027-02-10 20:00'),
      ('Bericht bis ca. 17 Uhr', 'Bericht', '2027-02-10 17:00'),
      ('Anruf morgen um 9', 'Anruf', '2027-02-11 09:00'),
      ('Anruf um 9 morgen', 'Anruf', '2027-02-11 09:00'),
      ('Anruf morgen, 14:30', 'Anruf', '2027-02-11 14:30'),
      ('Anruf morgen 14.10', 'Anruf', '2027-02-11 14:10'),
      ('Bericht Montag bis 14.30 Uhr', 'Bericht', '2027-02-15 14:30'),
      ('Um 14 Uhr am Montag anrufen', 'anrufen', '2027-02-15 14:00'),
      (
        'Montag mit Anna um 14 Uhr telefonieren',
        'mit Anna telefonieren',
        '2027-02-15 14:00',
      ),
      ('Müll heute Abend um 8', 'Müll', '2027-02-10 20:00'),
      ('Backup heute Nacht um 2', 'Backup', '2027-02-11 02:00'),
      ('Paket 7.12. um 14 Uhr abholen', 'Paket abholen', '2027-12-07 14:00'),
      ('Paket 7.12. @ 14:00', 'Paket', '2027-12-07 14:00'),
      ('Feuerwerk heute 24 Uhr', 'Feuerwerk', '2027-02-11 00:00'),
    ]) {
      test('reads "$line"', () {
        final parsed = _parse(line);
        expect(parsed.text, title);
        expect(_date(parsed.date), date);
      });
    }
  });

  group('no due date', () {
    for (final line in [
      'Protokoll vom Montag lesen',
      'Protokoll vom 7.12. lesen',
      'Protokoll vom 17.',
      'Urlaub ab morgen',
      'Montag bis Mittwoch Urlaub',
      'Urlaub Mo-Mi',
      'Urlaub 17. bis 19. Februar',
      'Urlaub 7.12. - 9.12.',
      'Urlaub 7.12.-9.12.',
      'Urlaub 17.-19.12.',
      'Urlaub 17. - 19.12.',
      'Urlaub 17. bis 19.12.2027',
      'Urlaub 7/12 - 9/12',
      'Kino Montag oder Dienstag',
      'Montag, Dienstag und Mittwoch Schulung',
      'Konferenz am Mo, Di und Mi',
      'Den Dienstag freihalten',
      'Urlaub im August 2027 planen',
      'Am Mo und Do Sport',
      'Themen nächster Woche',
      'Die nächste Woche planen',
      'Budget für den nächsten Monat planen',
      'Die heute-show schauen',
      'Guten Morgen Kaffee',
      'Tee am Morgen',
      'So geht es nicht',
      'Do it yourself',
      'so früh wie möglich',
      'Kapitel 3.2 lesen',
      'Version 3.2.1',
      'Oma 17.02.1948',
      'Der 9/11 Bericht',
      'Kerze am 1. Advent',
      'Am 1. Advent Kerze anzünden',
      'Torte zum 30. Geburtstag',
      'torte zum 30. geburtstag',
      'Treffen 7.12. Tom',
      'Am 1. Montag im Monat',
      '2.5 kg Mehl',
      'Termin 31.2.',
      'Laden ab 14 Uhr geöffnet',
      'Meeting 14 bis 16 Uhr',
      'Meeting 14-16 Uhr',
      'Tabletten 8 Uhr und 20 Uhr',
      'Um 9 Uhr oder 10 Uhr anrufen',
      'Treffen um halb 9 Uhr',
      'Preis um 9 Euro senken',
      'Termin um 2 Stunden verschieben',
      'Im Ranking um 9 Plätze steigen',
    ]) {
      test('in "$line"', () {
        final parsed = _parse(line);
        expect(parsed.text, line);
        expect(parsed.date, isNull);
      });
    }
  });

  group('the order of 7/12', () {
    for (final (line, dayFirst, monthFirst) in [
      ('Paket 7/12', '2027-12-07 12:00', '2027-07-12 12:00'),
      ('Paket 7/12/2028', '2028-12-07 12:00', '2028-07-12 12:00'),
      ('Paket 7/12/28', '2028-12-07 12:00', '2028-07-12 12:00'),
      ('Paket bis 7/12', '2027-12-07 12:00', '2027-07-12 12:00'),
      ('7/12 Paket', '2027-12-07 12:00', '2027-07-12 12:00'),
      ('Paket 7/12 um 14 Uhr', '2027-12-07 14:00', '2027-07-12 14:00'),
      ('Paket 24/12', '2027-12-24 12:00', '2027-12-24 12:00'),
      ('Paket 12/24', '2027-12-24 12:00', '2027-12-24 12:00'),
      ('Paket 7.12.', '2027-12-07 12:00', '2027-12-07 12:00'),
      ('Paket 7.12.2028', '2028-12-07 12:00', '2028-12-07 12:00'),
    ]) {
      test('in "$line"', () {
        for (final (order, date) in [
          (QuickAddDateOrder.dayFirst, dayFirst),
          (QuickAddDateOrder.monthFirst, monthFirst),
        ]) {
          final parsed = _parse(line, order: order);
          expect(parsed.text, 'Paket');
          expect(_date(parsed.date), date);
        }
      });
    }
  });

  group('repeats', () {
    for (final (line, title, repeat) in const [
      (
        'jeden Tag joggen',
        'joggen',
        CalendarRepeat(unit: CalendarRepeatUnit.day),
      ),
      (
        'Joggen täglich',
        'Joggen',
        CalendarRepeat(unit: CalendarRepeatUnit.day),
      ),
      (
        'Joggen taeglich',
        'Joggen',
        CalendarRepeat(unit: CalendarRepeatUnit.day),
      ),
      (
        'Blumen alle 3 Tage gießen',
        'Blumen gießen',
        CalendarRepeat(unit: CalendarRepeatUnit.day, interval: 3),
      ),
      (
        'Blumen alle zwei Wochen gießen',
        'Blumen gießen',
        CalendarRepeat(unit: CalendarRepeatUnit.week, interval: 2),
      ),
      (
        'Blumen jede Woche gießen',
        'Blumen gießen',
        CalendarRepeat(unit: CalendarRepeatUnit.week),
      ),
      (
        'Blumen jede zweite Woche gießen',
        'Blumen gießen',
        CalendarRepeat(unit: CalendarRepeatUnit.week, interval: 2),
      ),
      (
        'Blumen jeden 2. Tag gießen',
        'Blumen gießen',
        CalendarRepeat(unit: CalendarRepeatUnit.day, interval: 2),
      ),
      (
        'Backup stündlich',
        'Backup',
        CalendarRepeat(unit: CalendarRepeatUnit.hour),
      ),
      (
        'Backup alle 12 Stunden',
        'Backup',
        CalendarRepeat(unit: CalendarRepeatUnit.hour, interval: 12),
      ),
      (
        'Miete monatlich',
        'Miete',
        CalendarRepeat(unit: CalendarRepeatUnit.month),
      ),
      (
        'Miete jeden Monat',
        'Miete',
        CalendarRepeat(unit: CalendarRepeatUnit.month),
      ),
      (
        'Steuer jedes Quartal',
        'Steuer',
        CalendarRepeat(unit: CalendarRepeatUnit.month, interval: 3),
      ),
      (
        'Steuer vierteljährlich',
        'Steuer',
        CalendarRepeat(unit: CalendarRepeatUnit.month, interval: 3),
      ),
      (
        'Zahnarzt halbjährlich',
        'Zahnarzt',
        CalendarRepeat(unit: CalendarRepeatUnit.month, interval: 6),
      ),
      (
        'Zahnarzt jedes halbe Jahr',
        'Zahnarzt',
        CalendarRepeat(unit: CalendarRepeatUnit.month, interval: 6),
      ),
      (
        'Geburtstag jedes Jahr',
        'Geburtstag',
        CalendarRepeat(unit: CalendarRepeatUnit.year),
      ),
      (
        'Geburtstag jährlich',
        'Geburtstag',
        CalendarRepeat(unit: CalendarRepeatUnit.year),
      ),
      (
        'Sport jeden Montag',
        'Sport',
        CalendarRepeat(unit: CalendarRepeatUnit.weekday, weekdays: 2),
      ),
      (
        'Sport jeden Mo, Mi und Fr',
        'Sport',
        CalendarRepeat(unit: CalendarRepeatUnit.weekday, weekdays: 42),
      ),
      (
        'Sport jeden zweiten Montag',
        'Sport',
        CalendarRepeat(
          unit: CalendarRepeatUnit.weekday,
          interval: 2,
          weekdays: 2,
        ),
      ),
      (
        'Sport alle 2 Wochen am Montag',
        'Sport',
        CalendarRepeat(
          unit: CalendarRepeatUnit.weekday,
          interval: 2,
          weekdays: 2,
        ),
      ),
      (
        'Sport jede Woche am Mo und Do',
        'Sport',
        CalendarRepeat(unit: CalendarRepeatUnit.weekday, weekdays: 18),
      ),
      (
        'Sport wöchentlich am Dienstag',
        'Sport',
        CalendarRepeat(unit: CalendarRepeatUnit.weekday, weekdays: 4),
      ),
      (
        'Müll alle 14 Tage dienstags rausbringen',
        'Müll rausbringen',
        CalendarRepeat(
          unit: CalendarRepeatUnit.weekday,
          interval: 2,
          weekdays: 4,
        ),
      ),
      (
        'Müll 14-tägig',
        'Müll',
        CalendarRepeat(unit: CalendarRepeatUnit.week, interval: 2),
      ),
      (
        'Müll zweiwöchentlich am Dienstag',
        'Müll',
        CalendarRepeat(
          unit: CalendarRepeatUnit.weekday,
          interval: 2,
          weekdays: 4,
        ),
      ),
      (
        'Sport montags',
        'Sport',
        CalendarRepeat(unit: CalendarRepeatUnit.weekday, weekdays: 2),
      ),
      (
        'Sport dienstags und donnerstags',
        'Sport',
        CalendarRepeat(unit: CalendarRepeatUnit.weekday, weekdays: 20),
      ),
      (
        'Schule montags bis freitags',
        'Schule',
        CalendarRepeat(unit: CalendarRepeatUnit.weekday, weekdays: 62),
      ),
      (
        'Schule jeden Mo-Fr',
        'Schule',
        CalendarRepeat(unit: CalendarRepeatUnit.weekday, weekdays: 62),
      ),
      (
        'Schicht jeden Fr-Mo',
        'Schicht',
        CalendarRepeat(unit: CalendarRepeatUnit.weekday, weekdays: 99),
      ),
      (
        'Mails jeden Werktag',
        'Mails',
        CalendarRepeat(unit: CalendarRepeatUnit.weekday),
      ),
      (
        'Mails werktags',
        'Mails',
        CalendarRepeat(unit: CalendarRepeatUnit.weekday),
      ),
      (
        'Mails an Arbeitstagen',
        'Mails',
        CalendarRepeat(unit: CalendarRepeatUnit.weekday),
      ),
      (
        'Jeden Montag: Sport',
        'Sport',
        CalendarRepeat(unit: CalendarRepeatUnit.weekday, weekdays: 2),
      ),
      (
        'Sport, jeden Montag',
        'Sport',
        CalendarRepeat(unit: CalendarRepeatUnit.weekday, weekdays: 2),
      ),
      (
        'Lorem Ipsum every workday',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.weekday),
      ),
      (
        'Lorem Ipsum every weekday',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.weekday),
      ),
      (
        'Lorem Ipsum every work day',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.weekday),
      ),
      (
        'Lorem Ipsum every business day',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.weekday),
      ),
      (
        'Lorem Ipsum each workday',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.weekday),
      ),
      (
        'Lorem Ipsum on workdays',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.weekday),
      ),
      (
        'Lorem Ipsum on weekdays',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.weekday),
      ),
      (
        'Lorem Ipsum Every Workday',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.weekday),
      ),
      (
        'Lorem Ipsum every monday',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.weekday, weekdays: 2),
      ),
      (
        'Lorem Ipsum every Sunday',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.weekday, weekdays: 1),
      ),
      (
        'Lorem Ipsum every mon and thu',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.weekday, weekdays: 18),
      ),
      (
        'Lorem Ipsum every mon, wed and fri',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.weekday, weekdays: 42),
      ),
      (
        'Lorem Ipsum every mon, wed, and fri',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.weekday, weekdays: 42),
      ),
      (
        'Lorem Ipsum every tuesday & saturday',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.weekday, weekdays: 68),
      ),
      (
        'Lorem Ipsum every tues and thurs',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.weekday, weekdays: 20),
      ),
      (
        'Lorem Ipsum every 2 weeks on friday',
        'Lorem Ipsum',
        CalendarRepeat(
          unit: CalendarRepeatUnit.weekday,
          interval: 2,
          weekdays: 32,
        ),
      ),
      (
        'Lorem Ipsum every two weeks on tue and thu',
        'Lorem Ipsum',
        CalendarRepeat(
          unit: CalendarRepeatUnit.weekday,
          interval: 2,
          weekdays: 20,
        ),
      ),
      (
        'Lorem Ipsum every week on mon',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.weekday, weekdays: 2),
      ),
      (
        'Lorem Ipsum weekly on workdays',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.weekday),
      ),
      (
        'Lorem Ipsum every 1 hour',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.hour),
      ),
      (
        'Lorem Ipsum every hour',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.hour),
      ),
      (
        'Lorem Ipsum every 5 hours',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.hour, interval: 5),
      ),
      (
        'Lorem Ipsum every 12 hours',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.hour, interval: 12),
      ),
      (
        'Lorem Ipsum every day',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.day),
      ),
      (
        'Lorem Ipsum every 1 day',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.day),
      ),
      (
        'Lorem Ipsum every 2 days',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.day, interval: 2),
      ),
      (
        'Lorem Ipsum every week',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.week),
      ),
      (
        'Lorem Ipsum every 1 week',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.week),
      ),
      (
        'Lorem Ipsum every 3 weeks',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.week, interval: 3),
      ),
      (
        'Lorem Ipsum every month',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.month),
      ),
      (
        'Lorem Ipsum every 1 month',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.month),
      ),
      (
        'Lorem Ipsum every 2 months',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.month, interval: 2),
      ),
      (
        'Lorem Ipsum every year',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.year),
      ),
      (
        'Lorem Ipsum every 1 year',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.year),
      ),
      (
        'Lorem Ipsum every 4 years',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.year, interval: 4),
      ),
      (
        'Lorem Ipsum every one hour',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.hour),
      ),
      (
        'Lorem Ipsum every two hours',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.hour, interval: 2),
      ),
      (
        'Lorem Ipsum every three hours',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.hour, interval: 3),
      ),
      (
        'Lorem Ipsum every four hours',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.hour, interval: 4),
      ),
      (
        'Lorem Ipsum every five hours',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.hour, interval: 5),
      ),
      (
        'Lorem Ipsum every six hours',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.hour, interval: 6),
      ),
      (
        'Lorem Ipsum every seven hours',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.hour, interval: 7),
      ),
      (
        'Lorem Ipsum every eight hours',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.hour, interval: 8),
      ),
      (
        'Lorem Ipsum every nine hours',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.hour, interval: 9),
      ),
      (
        'Lorem Ipsum every ten hours',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.hour, interval: 10),
      ),
      (
        'Lorem Ipsum annually',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.year),
      ),
      (
        'Lorem Ipsum biannually',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.month, interval: 6),
      ),
      (
        'Lorem Ipsum semiannually',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.month, interval: 6),
      ),
      (
        'Lorem Ipsum biennially',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.year, interval: 2),
      ),
      (
        'Lorem Ipsum daily',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.day),
      ),
      (
        'Lorem Ipsum hourly',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.hour),
      ),
      (
        'Lorem Ipsum monthly',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.month),
      ),
      (
        'Lorem Ipsum weekly',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.week),
      ),
      (
        'Lorem Ipsum yearly',
        'Lorem Ipsum',
        CalendarRepeat(unit: CalendarRepeatUnit.year),
      ),
    ]) {
      test('reads "$line"', () {
        final parsed = _parse(line);
        expect(parsed.calendarRepeat, repeat);
        expect(parsed.text, title);
        expect(parsed.date, isNull);
        expect(parsed.repeats, isNull);
      });
    }
    for (final line in [
      'Teamrunde jeden zweiten Montag im Monat',
      'Alle Tage zählen',
      'Alle Rechnungen prüfen',
      'jeden so behandeln',
      'Lorem Ipsum every mondays',
      'Lorem Ipsum worddailynotword',
    ]) {
      test('leaves "$line"', () {
        final parsed = _parse(line);
        expect(parsed.text, line);
        expect(parsed.calendarRepeat, isNull);
      });
    }
  });

  group('durations', () {
    for (final (line, title, minutes) in [
      ('Lernen für 2 Stunden', 'Lernen', 120),
      ('Lernen für 2h', 'Lernen', 120),
      ('Lernen fuer 2 Std.', 'Lernen', 120),
      ('Lernen für eine Stunde', 'Lernen', 60),
      ('für 45 Minuten aufräumen', 'aufräumen', 45),
      ('45 Minuten lang aufräumen', 'aufräumen', 45),
      ('Lernen für 1,5 Stunden', 'Lernen', 90),
      ('Lernen für anderthalb Stunden', 'Lernen', 90),
      ('Lernen für zweieinhalb Stunden', 'Lernen', 150),
      ('Lernen für eine halbe Stunde', 'Lernen', 30),
      ('Lernen für eine Dreiviertelstunde', 'Lernen', 45),
      ('Lernen für 1 Stunde und 15 Minuten', 'Lernen', 75),
      ('Lernen für 1h30', 'Lernen', 90),
      ('Lernen für 1h 30m', 'Lernen', 90),
      ('Lernen, für 2 Stunden', 'Lernen', 120),
      ('Write report for 2h', 'Write report', 120),
      ('Write report for 2 h', 'Write report', 120),
      ('Write report for 2 hours', 'Write report', 120),
      ('Write report for 1 hour', 'Write report', 60),
      ('Write report for 1.5h', 'Write report', 90),
      ('Write report for 1,5 hours', 'Write report', 90),
      ('Write report for 45m', 'Write report', 45),
      ('Write report for 45 min', 'Write report', 45),
      ('Write report for 90 minutes', 'Write report', 90),
      ('Write report for 1h30', 'Write report', 90),
      ('Write report for 1h 30m', 'Write report', 90),
      ('Write report for 1 hour and 30 minutes', 'Write report', 90),
      ('Write report for two hours', 'Write report', 120),
      ('Write report for ten minutes', 'Write report', 10),
      ('Write report for an hour', 'Write report', 60),
      ('Write report for half an hour', 'Write report', 30),
      ('Write report for an hour and a half', 'Write report', 90),
      ('Write report FOR 2H', 'Write report', 120),
      ('Write for 2h the report', 'Write the report', 120),
      ('for 30 min Lorem Ipsum', 'Lorem Ipsum', 30),
    ]) {
      test('reads "$line"', () {
        final parsed = _parse(line);
        expect(parsed.duration?.inMinutes, minutes);
        expect(parsed.text, title);
        expect(parsed.date, isNull);
      });
    }
    for (final line in [
      'Kuchen für 8 Personen',
      'Zaun für 5 m kaufen',
      '2 Stunden Zugfahrt buchen',
      'Wagen für 2.5 Tage mieten',
      'Buy flowers for mum',
      'Buy rope for 5 m',
      'Book a table for 2',
      'Rent a car for 2 days',
      'Plan for 2030',
      'Wait before 2h',
      'Reinforce4 2h',
      'Stay for 0 min',
    ]) {
      test('leaves "$line"', () {
        final parsed = _parse(line);
        expect(parsed.text, line);
        expect(parsed.duration, isNull);
      });
    }
  });
}
