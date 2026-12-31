import 'package:flutter_test/flutter_test.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/vikunja_logic.dart';

void main() {
  const fallback = Duration(hours: 1);

  Task task({DateTime? start, DateTime? end, Duration? duration}) => Task(
    id: 1,
    projectId: 1,
    title: 'Task',
    startDate: start?.toUtc(),
    endDate: end?.toUtc(),
    duration: duration ?? Duration.zero,
  );

  test('a task is planned for the length of its slot, else its duration', () {
    final nine = DateTime(2026, 12, 16, 9);
    Duration length(Task task) => plannedLength(task, fallback: fallback);

    expect(
      length(task(start: nine, end: nine.add(const Duration(hours: 3)))),
      const Duration(hours: 3),
    );
    expect(
      length(task(duration: const Duration(minutes: 20))),
      const Duration(minutes: 20),
    );
    expect(length(task()), fallback);
    expect(length(task(start: nine)), fallback);
    // A whole day is no length to work.
    expect(
      length(task(start: DateTime(2026, 12, 16), end: DateTime(2026, 12, 17))),
      fallback,
    );
  });

  test('a slot sets the start, the end and the duration', () {
    final start = DateTime(2026, 12, 16, 9);
    expect(slotAt(start, const Duration(minutes: 90)), (
      start: start.toUtc(),
      end: DateTime(2026, 12, 16, 10, 30).toUtc(),
      duration: const Duration(minutes: 90),
    ));
    // Longer than a day: the days it may take, not the work.
    expect(
      slotAt(start, const Duration(days: 2), keptDuration: fallback).duration,
      fallback,
    );
  });

  test('without a plan the duration stays', () {
    expect(
      unplanned(task(start: DateTime(2026, 12, 16, 9), duration: fallback)),
      (start: null, end: null, duration: fallback),
    );
  });

  test('a minute snaps to the nearest step of the day', () {
    expect(snapMinute(544, 30), 540);
    expect(snapMinute(556, 30), 570);
    expect(snapMinute(-20, 15), 0);
    expect(snapMinute(1500, 15), 1440);
  });
}
