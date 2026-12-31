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

  test('what happens to the subtasks goes along only when it was chosen', () {
    const rule = CalendarRepeat(unit: .month, subtasks: .keep);

    expect(rule.toWire()['repeat_subtasks'], 'keep');
    expect(CalendarRepeat.fromWire(rule.toWire()), rule);
    expect(
      const CalendarRepeat(unit: .month).toWire(),
      isNot(contains('repeat_subtasks')),
    );
    expect(RepeatSubtasks.fromWire('burn'), RepeatSubtasks.byDefault);
  });

  test('approximates a rule as the server does for older clients', () {
    (int, int) pair(CalendarRepeat rule) =>
        (rule.approximateAfter.inSeconds, rule.approximateMode.value);
    const day = 86400;

    expect(pair(const CalendarRepeat(unit: .month)), (0, 1));
    expect(pair(const CalendarRepeat(unit: .month, interval: 3)), (
      90 * day,
      0,
    ));
    expect(pair(const CalendarRepeat(unit: .month, fromCompletion: true)), (
      30 * day,
      2,
    ));
    expect(pair(const CalendarRepeat(unit: .year, interval: 2)), (
      730 * day,
      0,
    ));
    expect(pair(const CalendarRepeat(unit: .weekday, interval: 2)), (day, 0));
    expect(
      pair(const CalendarRepeat(unit: .weekday, interval: 2, weekdays: 0x2a)),
      (day, 0),
    );
    expect(
      pair(const CalendarRepeat(unit: .weekday, interval: 2, weekdays: 0x20)),
      (14 * day, 0),
    );
  });

  test('ten years are the longest repeat in every unit', () {
    expect(
      {
        for (final unit in CalendarRepeatUnit.values)
          unit: CalendarRepeat.maxInterval(unit),
      },
      {
        CalendarRepeatUnit.second: 315360000,
        CalendarRepeatUnit.minute: 5256000,
        CalendarRepeatUnit.hour: 87600,
        CalendarRepeatUnit.day: 3650,
        CalendarRepeatUnit.week: 521,
        CalendarRepeatUnit.month: 121,
        CalendarRepeatUnit.year: 10,
        CalendarRepeatUnit.weekday: 521,
      },
    );
  });

  test('a later repeat replaces a whole rule, another change keeps it', () {
    const yearly = TaskChanges(
      repeatAfter: Duration(days: 365),
      repeatMode: RepeatMode.afterAmount,
      calendarRepeat: CalendarRepeat(unit: .year),
      duration: Duration(hours: 1),
    );

    expect(
      yearly.merge(const TaskChanges(title: 'b')),
      const TaskChanges(
        title: 'b',
        repeatAfter: Duration(days: 365),
        repeatMode: RepeatMode.afterAmount,
        calendarRepeat: CalendarRepeat(unit: .year),
        duration: Duration(hours: 1),
      ),
    );
    expect(
      yearly.merge(
        const TaskChanges(
          repeatAfter: Duration.zero,
          repeatMode: RepeatMode.afterAmount,
          duration: Duration.zero,
        ),
      ),
      const TaskChanges(
        repeatAfter: Duration.zero,
        repeatMode: RepeatMode.afterAmount,
        duration: Duration.zero,
      ),
    );
    expect(const TaskChanges(duration: Duration.zero).isEmpty, isFalse);
  });
}
