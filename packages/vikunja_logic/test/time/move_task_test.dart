import 'package:flutter_test/flutter_test.dart';
import 'package:vikunja_logic/vikunja_logic.dart';

import '../helpers/tasks.dart';

void main() {
  DateTime oct(int day, [int hour = 0, int minute = 0]) =>
      DateTime(2026, 10, day, hour, minute);

  test('the plan moves by the days the deadline moves, at its own times', () {
    expect(
      moveTask(
        task(
          1,
          dueDate: oct(16, 18),
          startDate: oct(14, 9),
          endDate: oct(14, 10, 30),
        ),
        to: oct(19, 12),
      ),
      (due: oct(19, 12), start: oct(17, 9), end: oct(17, 10, 30)),
    );
  });

  test('another time on the same day leaves the plan', () {
    expect(
      moveTask(
        task(1, dueDate: oct(16, 18), startDate: oct(14, 9)),
        to: oct(16),
      ),
      (due: oct(16), start: oct(14, 9), end: null),
    );
  });

  test('a task with only a plan moves its start there and keeps the length, '
      'and gets no deadline', () {
    expect(
      moveTask(
        task(1, startDate: oct(14, 9), endDate: oct(14, 10)),
        to: oct(16, 14),
      ),
      (due: null, start: oct(16, 14), end: oct(16, 15)),
    );
    expect(moveTask(task(1, endDate: oct(14, 10)), to: oct(16, 10)), (
      due: null,
      start: null,
      end: oct(16, 10),
    ));
  });

  test('a task without dates gets a deadline', () {
    expect(moveTask(task(1), to: oct(16, 10)), (
      due: oct(16, 10),
      start: null,
      end: null,
    ));
  });

  test('keeps the times across a change of the clocks', () {
    // In Europe/Berlin the clocks went back on October 25th.
    expect(
      moveTask(
        task(1, dueDate: oct(24, 18), startDate: oct(24, 9)),
        to: oct(26, 18),
      ),
      (due: oct(26, 18), start: oct(26, 9), end: null),
    );
  });
}
