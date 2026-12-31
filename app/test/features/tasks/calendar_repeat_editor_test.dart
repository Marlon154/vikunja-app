import 'package:flutter_test/flutter_test.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_mobile/features/tasks/application/calendar_repeat_editor.dart';

import '../../helpers/sample_data.dart';

void main() {
  test('every rule comes back from the editor as it went in', () {
    for (final rule in const [
      CalendarRepeat(unit: .minute, interval: 5),
      CalendarRepeat(unit: .day, fromCompletion: true),
      CalendarRepeat(unit: .week, interval: 2),
      CalendarRepeat(unit: .weekday),
      CalendarRepeat(unit: .weekday, interval: 3, weekdays: 0x2a),
      CalendarRepeat(unit: .month, interval: 6, subtasks: .keep),
      CalendarRepeat(unit: .year),
    ]) {
      expect(CalendarRepeatSetting.fromRule(rule).rule, rule);
    }
    expect(CalendarRepeatSetting.never.rule, isNull);
  });

  test('a repeat without a rule opens in its largest whole unit', () {
    CalendarRepeat? opened(Duration after, [RepeatMode mode = .afterAmount]) =>
        CalendarRepeatSetting.fromTask(
          sampleTask(id: 1, title: 'a', repeatAfter: after, repeatMode: mode),
        ).rule;

    expect(opened(Duration.zero), isNull);
    expect(
      opened(const Duration(days: 14)),
      const CalendarRepeat(unit: .week, interval: 2),
    );
    expect(
      opened(const Duration(days: 3), RepeatMode.fromCurrentDate),
      const CalendarRepeat(unit: .day, interval: 3, fromCompletion: true),
    );
    expect(
      opened(const Duration(minutes: 90)),
      const CalendarRepeat(unit: .minute, interval: 90),
    );
    expect(
      opened(const Duration(seconds: 61)),
      const CalendarRepeat(unit: .second, interval: 61),
    );
    expect(
      opened(Duration.zero, RepeatMode.monthly),
      const CalendarRepeat(unit: .month),
    );
  });

  test('days turn weeks into chosen days, and the last one taken away turns '
      'them back', () {
    const weekly = CalendarRepeatSetting(unit: .week, amount: 2);

    final monFri = weekly.withDayToggled(1).withDayToggled(5);
    expect(
      monFri.rule,
      const CalendarRepeat(unit: .weekday, interval: 2, weekdays: 0x22),
    );
    expect(
      [for (var day = 0; day < 7; day++) monFri.isOn(day)],
      [false, true, false, false, false, true, false],
    );
    expect(
      monFri.withDayToggled(1).withDayToggled(5).rule,
      const CalendarRepeat(unit: .week, interval: 2),
    );
  });

  test('work days and chosen days replace each other', () {
    const weekly = CalendarRepeatSetting(unit: .week);

    final workDays = weekly.withDayToggled(6).withWorkDays(on: true);
    expect(workDays.onWorkDays, isTrue);
    expect(workDays.isOn(6), isFalse);
    expect(workDays.rule, const CalendarRepeat(unit: .weekday));
    expect(
      workDays.withDayToggled(0).rule,
      const CalendarRepeat(unit: .weekday, weekdays: 1),
    );
    expect(
      workDays.withWorkDays(on: false).rule,
      const CalendarRepeat(unit: .week),
    );
  });

  test('another unit keeps the amount, and the days for a way back', () {
    final tuesdays = const CalendarRepeatSetting(
      unit: .week,
      amount: 4,
    ).withDayToggled(2);

    final yearly = tuesdays.withUnit(.year);
    expect(yearly.rule, const CalendarRepeat(unit: .year, interval: 4));
    expect(yearly.withUnit(null).rule, isNull);
    expect(yearly.withUnit(null).withUnit(.week), tuesdays);
  });

  test('0 and more than ten years are invalid, never is not', () {
    const yearly = CalendarRepeatSetting(unit: .year, amount: 10);
    expect(yearly.isValid, isTrue);
    expect(yearly.withAmount(11).tooLong, isTrue);
    expect(yearly.withAmount(11).isValid, isFalse);
    expect(yearly.withAmount(0).isValid, isFalse);
    expect(yearly.withAmount(0).tooLong, isFalse);
    expect(yearly.withAmount(0).withUnit(null).isValid, isTrue);
    expect(yearly.withAmount(9223372036854775807).isValid, isFalse);
  });
}
