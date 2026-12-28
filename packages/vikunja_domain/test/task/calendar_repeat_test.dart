import 'package:flutter_test/flutter_test.dart';
import 'package:vikunja_domain/vikunja_domain.dart';

void main() {
  const monWedFri = {
    'repeat_unit': 'weekday',
    'repeat_interval': 2,
    'repeat_weekdays': 0x2a,
    'repeat_from_completion': true,
  };

  test('reads the rule and writes it back the same', () {
    final rule = CalendarRepeat.fromWire(monWedFri)!;

    expect(rule.unit, CalendarRepeatUnit.weekday);
    expect(rule.interval, 2);
    expect(rule.fromCompletion, isTrue);
    expect(
      [
        for (var day = 0; day < 7; day++)
          if (rule.repeatsOn(day)) day,
      ],
      [1, 3, 5],
    );
    expect(rule.toWire(), monWedFri);
    expect(CalendarRepeat.fromWire(rule.toWire()), rule);
    expect(CalendarRepeat.fromWire(rule.toWire()).hashCode, rule.hashCode);
  });

  test('there is none without a unit or with one it does not know', () {
    expect(CalendarRepeat.fromWire(const {}), isNull);
    expect(CalendarRepeat.fromWire(const {'repeat_unit': ''}), isNull);
    expect(CalendarRepeat.fromWire(const {'repeat_unit': 'moon'}), isNull);
    expect(CalendarRepeat.fromWire(const {'repeat_unit': 3}), isNull);
  });

  test('an interval of 0 counts as 1, as on the server', () {
    expect(
      CalendarRepeat.fromWire(const {
        'repeat_unit': 'day',
        'repeat_interval': 0,
      }),
      const CalendarRepeat(unit: .day),
    );
  });

  test('only hours, days, weeks and the plain month fit the old fields', () {
    expect(
      {
        for (final unit in CalendarRepeatUnit.values)
          if (CalendarRepeat(unit: unit).fitsRepeatFields) unit,
      },
      {
        CalendarRepeatUnit.hour,
        CalendarRepeatUnit.day,
        CalendarRepeatUnit.week,
        CalendarRepeatUnit.month,
      },
    );
    expect(
      const CalendarRepeat(unit: .month, interval: 3).fitsRepeatFields,
      isFalse,
    );
    expect(
      const CalendarRepeat(unit: .month, fromCompletion: true).fitsRepeatFields,
      isFalse,
    );
  });

  test('a task keeps its rule until its seconds or mode change', () {
    const task = Task(
      id: 1,
      title: 'a',
      projectId: 1,
      repeatAfter: Duration(days: 365),
      calendarRepeat: CalendarRepeat(unit: .year),
    );

    expect(task.copyWith(title: 'b').calendarRepeat, task.calendarRepeat);
    expect(
      task.copyWith(repeatAfter: const Duration(days: 1)).calendarRepeat,
      isNull,
    );
    expect(
      deepTaskEquals(
        task,
        task.copyWith(calendarRepeat: const CalendarRepeat(unit: .day)),
      ),
      isFalse,
    );
  });
}
