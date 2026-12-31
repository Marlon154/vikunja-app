import 'package:flutter_test/flutter_test.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/vikunja_logic.dart';

void main() {
  final day = DateTime(2026, 12, 16);

  Task task(
    int id, {
    DateTime? start,
    DateTime? end,
    DateTime? due,
    Duration duration = Duration.zero,
    bool done = false,
  }) => Task(
    id: id,
    projectId: 1,
    title: 'Task $id',
    startDate: start?.toUtc(),
    endDate: end?.toUtc(),
    dueDate: due?.toUtc(),
    duration: duration,
    done: done,
  );

  Task at(int id, int startHour, int endHour, {bool done = false}) => task(
    id,
    start: DateTime(2026, 12, 16, startHour),
    end: DateTime(2026, 12, 16, endHour),
    done: done,
  );

  List<int> ids(Iterable<Task> tasks) => [for (final task in tasks) task.id];

  test('sorts the tasks of a day into deadlines, whole days and times', () {
    final planner = PlannerDay.of([
      task(1, due: DateTime(2026, 12, 16, 18)),
      task(2, due: DateTime(2026, 12, 16, 9), start: DateTime(2026, 12, 16, 8)),
      task(3, start: DateTime(2026, 12, 16), end: DateTime(2026, 12, 17)),
      task(4, start: DateTime(2026, 12, 15), end: DateTime(2026, 12, 18)),
      task(5, start: DateTime(2026, 12, 17, 9)),
      task(6, due: DateTime(2026, 12, 17)),
      task(7),
    ], DateTime(2026, 12, 16, 13));

    expect(planner.day, day);
    expect(ids(planner.deadlines), [2, 1]);
    expect(ids(planner.allDay), [3, 4]);
    expect(ids(planner.slots.map((slot) => slot.task)), [2]);
  });

  test('a slot has its part of the day, by the clock', () {
    final slot = PlannerDay.of([
      task(
        1,
        start: DateTime(2026, 12, 16, 14),
        duration: const Duration(minutes: 90),
      ),
    ], day).slots.single;
    expect((slot.start, slot.end), (14 * 60, 15 * 60 + 30));
    expect((slot.startsBefore, slot.endsAfter), (false, false));
  });

  test('a plan over midnight is on both days, one longer than a day in '
      'between for the whole day', () {
    final night = task(
      1,
      start: DateTime(2026, 12, 15, 22),
      end: DateTime(2026, 12, 16, 2),
    );
    final before = PlannerDay.of([night], DateTime(2026, 12, 15)).slots.single;
    expect((before.start, before.end), (22 * 60, 24 * 60));
    expect((before.startsBefore, before.endsAfter), (false, true));
    final after = PlannerDay.of([night], day).slots.single;
    expect((after.start, after.end), (0, 2 * 60));
    expect((after.startsBefore, after.endsAfter), (true, false));

    final trip = task(
      2,
      start: DateTime(2026, 12, 15, 9),
      end: DateTime(2026, 12, 17, 17),
    );
    expect(ids(PlannerDay.of([trip], day).allDay), [2]);
    expect(PlannerDay.of([trip], day).slots, isEmpty);
  });

  test('ends at midnight on its own day only', () {
    final late = task(
      1,
      start: DateTime(2026, 12, 16, 23),
      end: DateTime(2026, 12, 17),
    );
    final slot = PlannerDay.of([late], day).slots.single;
    expect((slot.start, slot.end, slot.endsAfter), (23 * 60, 24 * 60, false));
    expect(PlannerDay.of([late], DateTime(2026, 12, 17)).slots, isEmpty);
  });

  test('those at the same time are side by side, the others are not', () {
    final slots = PlannerDay.of([
      at(1, 9, 12),
      at(2, 10, 11),
      at(3, 11, 13),
      at(4, 13, 14),
    ], day).slots;
    expect(
      [for (final slot in slots) (slot.task.id, slot.column, slot.columns)],
      [(1, 0, 2), (2, 1, 2), (3, 1, 2), (4, 0, 1)],
    );
  });

  test('a short one takes the least room, and shares it', () {
    final slots = PlannerDay.of([
      task(1, start: DateTime(2026, 12, 16, 9)),
      task(2, start: DateTime(2026, 12, 16, 9, 10)),
      task(3, start: DateTime(2026, 12, 16, 9, 30)),
      task(4, start: DateTime(2026, 12, 16, 23, 50)),
    ], day).slots;
    expect(
      [
        for (final slot in slots)
          (slot.task.id, slot.top, slot.bottom, slot.column, slot.columns),
      ],
      [
        (1, 540, 570, 0, 2),
        (2, 550, 580, 1, 2),
        (3, 570, 600, 0, 2),
        (4, 1410, 1440, 0, 1),
      ],
    );
  });

  test('the planned time counts a shared hour once', () {
    expect(
      PlannerDay.of([at(1, 9, 11), at(2, 10, 12), at(3, 14, 15)], day).planned,
      const Duration(hours: 4),
    );
    expect(PlannerDay.of(const [], day).planned, Duration.zero);
  });

  group('the next free time', () {
    int? freeFrom(
      List<Task> tasks,
      int from, {
      int minutes = 60,
      int step = 30,
    }) => PlannerDay.of(
      tasks,
      day,
    ).freeFrom(from, minutes: minutes, until: 18 * 60, step: step);

    test('is the first that is long enough', () {
      final tasks = [at(1, 9, 11), at(2, 12, 13), at(3, 12, 14)];
      expect(freeFrom(tasks, 8 * 60), 8 * 60);
      expect(freeFrom(tasks, 9 * 60), 11 * 60);
      expect(freeFrom(tasks, 9 * 60, minutes: 90), 14 * 60);
    });

    test('starts on a step', () {
      expect(freeFrom(const [], 9 * 60 + 5), 9 * 60 + 30);
      expect(
        freeFrom([
          task(
            1,
            start: DateTime(2026, 12, 16, 9),
            duration: const Duration(minutes: 40),
          ),
        ], 9 * 60),
        10 * 60,
      );
    });

    test('is none past the end of the working hours', () {
      expect(freeFrom(const [], 17 * 60), 17 * 60);
      expect(freeFrom(const [], 17 * 60 + 5), isNull);
      expect(freeFrom([at(1, 9, 18)], 9 * 60), isNull);
    });

    test('may be where a done task was', () {
      expect(freeFrom([at(1, 9, 11, done: true)], 9 * 60), 9 * 60);
    });
  });
}
