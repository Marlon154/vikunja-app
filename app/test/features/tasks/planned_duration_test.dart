import 'package:flutter_test/flutter_test.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_mobile/features/tasks/application/calendar_repeat_editor.dart';
import 'package:vikunja_mobile/features/tasks/application/task_draft.dart';

import '../../helpers/sample_data.dart';

void main() {
  final nine = DateTime(2026, 12, 7, 9);
  const hour = Duration(hours: 1);
  const twoHours = Duration(hours: 2);

  TaskDraft draftOf({
    DateTime? start,
    DateTime? end,
    Duration duration = Duration.zero,
  }) => TaskDraft.fromTask(
    sampleTask(
      id: 1,
      title: 'Report',
      start: start,
      end: end,
    ).copyWith(duration: duration),
  );

  test('another length moves the end of a time slot', () {
    final draft = draftOf(
      start: nine,
      end: nine.add(hour),
      duration: hour,
    ).withDuration(twoHours);

    expect(draft.duration, twoHours);
    expect(draft.endDate, nine.add(twoHours).toUtc());
  });

  test('a start time without an end gets one, a day without a time does '
      'not', () {
    expect(
      draftOf(start: nine).withDuration(hour).endDate,
      nine.add(hour).toUtc(),
    );
    expect(
      draftOf(start: DateTime(2026, 12, 7)).withDuration(hour).endDate,
      isNull,
    );
    expect(draftOf().withDuration(hour).endDate, isNull);
  });

  test('several days and a removed length leave the end alone', () {
    final friday = DateTime(2026, 12, 11, 17);
    expect(
      draftOf(start: nine, end: friday).withDuration(hour).endDate,
      friday.toUtc(),
    );
    final cleared = draftOf(
      start: nine,
      end: nine.add(hour),
      duration: hour,
    ).withDuration(Duration.zero);
    expect(cleared.duration, Duration.zero);
    expect(cleared.endDate, nine.add(hour).toUtc());
  });

  test('new dates of a slot say its length, several days do not', () {
    final slot = draftOf(start: nine, end: nine.add(hour), duration: hour);
    expect(
      slot.copyWith(endDate: nine.add(twoHours)).withDurationOfDates().duration,
      twoHours,
    );
    expect(
      slot
          .copyWith(endDate: DateTime(2026, 12, 9, 9))
          .withDurationOfDates()
          .duration,
      hour,
    );
    expect(slot.copyWith(endDate: null).withDurationOfDates().duration, hour);
  });

  test('a first start plans a task with a length', () {
    final planned = draftOf(duration: twoHours).withStartAndDuration(nine);
    expect(planned.endDate, nine.add(twoHours).toUtc());
    expect(planned.duration, twoHours);

    final moved = planned.withStartAndDuration(DateTime(2026, 12, 8, 14));
    expect(moved.endDate, DateTime(2026, 12, 8, 16).toUtc());
    expect(moved.duration, twoHours);
  });

  test('length, start and end go out together', () {
    final task = sampleTask(id: 1, title: 'Report', start: nine);
    expect(
      TaskDraft.fromTask(task).withDuration(hour).diff(task),
      TaskChanges(
        endDate: DateChange.set(nine.add(hour).toUtc()),
        duration: hour,
      ),
    );
  });

  group('a calendar repeat', () {
    final monFri =
        sampleTask(
          id: 1,
          title: 'Gym',
          repeatAfter: const Duration(days: 1),
        ).copyWith(
          calendarRepeat: const CalendarRepeat(unit: .weekday, weekdays: 0x22),
        );
    final draft = TaskDraft.fromTask(monFri);
    final setting = CalendarRepeatSetting.fromTask(monFri);

    test('goes as a whole rule with its approximation', () {
      expect(
        draft.copyWith(calendarRepeat: setting.withAmount(2)).diff(monFri),
        const TaskChanges(
          repeatAfter: Duration(days: 1),
          repeatMode: RepeatMode.afterAmount,
          calendarRepeat: CalendarRepeat(
            unit: .weekday,
            interval: 2,
            weekdays: 0x22,
          ),
        ),
      );
    });

    test('changed back it is no change, and never removes the repeat', () {
      expect(
        draft.copyWith(calendarRepeat: setting).diff(monFri).isEmpty,
        isTrue,
      );
      expect(
        draft.copyWith(calendarRepeat: setting.withUnit(null)).diff(monFri),
        const TaskChanges(
          repeatAfter: Duration.zero,
          repeatMode: RepeatMode.afterAmount,
        ),
      );
    });

    test('has to be valid', () {
      expect(
        draft.copyWith(calendarRepeat: setting.withAmount(0)).isValid,
        isFalse,
      );
    });
  });
}
