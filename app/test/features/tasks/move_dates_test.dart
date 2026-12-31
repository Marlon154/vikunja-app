import 'package:flutter_test/flutter_test.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/vikunja_logic.dart';
import 'package:vikunja_mobile/features/tasks/application/move_dates.dart';

import '../../helpers/sample_data.dart';

void main() {
  // A Thursday noon.
  final now = DateTime(2026, 10, 15, 12);
  final today = DateTime(2026, 10, 15);
  DateTime oct(int day, [int hour = 0]) => DateTime(2026, 10, day, hour);

  DateTime target(Task task, DateTime day) =>
      moveTarget(task, day, now: now, defaultTime: null);

  group('where a shortcut moves a task', () {
    test('a deadline keeps its time while that is ahead', () {
      final task = sampleTask(id: 1, title: 'A', due: oct(12, 9));
      expect(target(task, oct(16)), oct(16, 9));
      expect(target(task, today), DateTime(2026, 10, 15, 23, 59));
    });

    test('a plan keeps its time also when it has passed today', () {
      final task = sampleTask(id: 1, title: 'A', start: oct(12, 9));
      expect(target(task, today), oct(15, 9));
    });

    test('a plan without a time stays without one', () {
      final task = sampleTask(id: 1, title: 'A', start: oct(12), end: oct(13));
      expect(target(task, today), today);
      expect(movedDates(task, target(task, today)), (
        due: null,
        start: today.toUtc(),
        end: oct(16).toUtc(),
      ));
    });
  });

  test('clearing takes only the deadline away', () {
    final task = sampleTask(
      id: 1,
      title: 'A',
      due: oct(16, 9),
      start: oct(14, 9),
    );
    expect(movedDates(task, null), (
      due: null,
      start: oct(14, 9).toUtc(),
      end: null,
    ));
  });

  group('what is written', () {
    test('only the dates that changed, by the minute', () {
      final from = (
        due: DateTime(2026, 10, 14, 9, 0, 30),
        start: oct(12, 9),
        end: null,
      );
      expect(
        datesChange(from, (due: oct(14, 9), start: oct(13, 9), end: null)),
        TaskChanges(startDate: DateChange.set(oct(13, 9))),
      );
      expect(datesChange(from, from), isNull);
    });

    test('with the reminders to put back', () {
      const reminders = [TaskReminder(relativePeriod: Duration(hours: -1))];
      expect(
        datesChange(
          (due: oct(14), start: null, end: null),
          (due: null, start: null, end: null),
          reminders: reminders,
        ),
        const TaskChanges(dueDate: DateChange.clear(), reminders: reminders),
      );
    });
  });

  test('reminders that fall together through the plan are noticed', () {
    final task = sampleTask(
      id: 1,
      title: 'A',
      start: oct(12, 9),
      reminders: [
        const TaskReminder(
          relativePeriod: Duration(hours: -1),
          relativeTo: ReminderRelativeTo.startDate,
        ),
        TaskReminder(reminder: oct(16, 8).toUtc()),
      ],
    );
    expect(datesMergeReminders(task, movedDates(task, oct(16, 9))), isTrue);
    expect(datesMergeReminders(task, movedDates(task, oct(17, 9))), isFalse);
    expect(datesMergeReminders(task, datesOf(task)), isFalse);
  });
}
