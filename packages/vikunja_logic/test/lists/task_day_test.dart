import 'package:flutter_test/flutter_test.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/vikunja_logic.dart';

import '../helpers/tasks.dart';

void main() {
  // A Thursday noon, local time.
  final now = DateTime(2026, 10, 15, 12);
  final today = DateTime(2026, 10, 15);
  DateTime oct(int day, [int hour = 0, int minute = 0]) =>
      DateTime(2026, 10, day, hour, minute);

  group('the plan', () {
    test('is none without a start and an end', () {
      expect(TaskPlan.of(task(1, dueDate: oct(20))), isNull);
    });

    test('takes the date not set from the duration', () {
      const half = Duration(minutes: 30);
      expect(
        TaskPlan.of(task(1, startDate: oct(16, 9)).copyWith(duration: half)),
        TaskPlan(start: oct(16, 9), end: oct(16, 9, 30)),
      );
      expect(
        TaskPlan.of(task(1, endDate: oct(16, 9)).copyWith(duration: half)),
        TaskPlan(start: oct(16, 8, 30), end: oct(16, 9)),
      );
      expect(
        TaskPlan.of(task(1, startDate: oct(16, 9))),
        TaskPlan(start: oct(16, 9), end: oct(16, 9)),
      );
    });

    test('with an end before its start is only the start', () {
      expect(
        TaskPlan.of(task(1, startDate: oct(16, 9), endDate: oct(14))),
        TaskPlan(start: oct(16, 9), end: oct(16, 9)),
      );
    });

    test('an end at midnight closes the day before', () {
      final day = TaskPlan(start: oct(16), end: oct(17));
      expect(day.lastDay, oct(16));
      expect(day.isAllDay, isTrue);
      final night = TaskPlan(start: oct(16, 22), end: oct(17));
      expect(night.lastDay, oct(16));
      expect(night.isAllDay, isFalse);
      // One moment at midnight is that day, not the one before.
      expect(TaskPlan(start: oct(16), end: oct(16)).lastDay, oct(16));
    });

    test('through the last minute of a day is without a time', () {
      expect(TaskPlan(start: oct(16), end: oct(18, 23, 59)).isAllDay, isTrue);
      expect(TaskPlan(start: oct(16), end: oct(18, 15)).isAllDay, isFalse);
    });
  });

  group('the day a task is listed on', () {
    void expectDay(String what, Task of, TaskDayReason reason, DateTime? at) =>
        test(what, () => expect(TaskDay.of(of, now), TaskDay(reason, at)));

    expectDay('no dates', task(1), TaskDayReason.none, null);
    expectDay(
      'a deadline that has passed, before any plan',
      task(1, dueDate: oct(15, 11), startDate: oct(15, 14)),
      TaskDayReason.overdue,
      oct(15, 11),
    );
    expectDay(
      'a deadline of this moment has passed',
      task(1, dueDate: now),
      TaskDayReason.overdue,
      now,
    );
    expectDay(
      'planned earlier today is still today',
      task(1, startDate: oct(15, 9), endDate: oct(15, 10)),
      TaskDayReason.planned,
      oct(15, 9),
    );
    expectDay(
      'planned yesterday was missed and moves to today',
      task(1, startDate: oct(14, 9), endDate: oct(14, 10)),
      TaskDayReason.missedPlan,
      today,
    );
    expectDay(
      'planned for all of yesterday was missed',
      task(1, startDate: oct(14), endDate: oct(15)),
      TaskDayReason.missedPlan,
      today,
    );
    expectDay(
      'a plan of several days runs today',
      task(1, startDate: oct(13), endDate: oct(17)),
      TaskDayReason.planned,
      today,
    );
    expectDay(
      'a missed plan comes before a later deadline',
      task(1, startDate: oct(14, 9), dueDate: oct(20)),
      TaskDayReason.missedPlan,
      today,
    );
    expectDay(
      'the plan where it starts before the deadline',
      task(1, startDate: oct(17, 9), dueDate: oct(19, 9)),
      TaskDayReason.planned,
      oct(17, 9),
    );
    expectDay(
      'the deadline where it comes before the plan',
      task(1, startDate: oct(19, 9), dueDate: oct(17, 9)),
      TaskDayReason.due,
      oct(17, 9),
    );
    expectDay(
      'only an end counts as a plan',
      task(1, endDate: oct(18, 9)),
      TaskDayReason.planned,
      oct(18, 9),
    );
  });
}
