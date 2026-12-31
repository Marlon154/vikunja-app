import 'package:flutter_test/flutter_test.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/vikunja_logic.dart';

void main() {
  const hours = PlannerSettings(
    dayStart: ClockTime(9, 0),
    dayEnd: ClockTime(17, 30),
  );

  Task task(Duration duration, {bool done = false}) => Task(
    id: duration.inMinutes,
    projectId: 1,
    title: 'Task',
    duration: duration,
    done: done,
  );

  Duration? timeLeft(DateTime now, {int? workDays}) =>
      DayLoad.of(const [], now, hours: hours, workDays: workDays).timeLeft;

  test('adds up the open tasks', () {
    expect(
      DayLoad.of(
        [
          task(const Duration(minutes: 30)),
          task(const Duration(hours: 1)),
          task(const Duration(hours: 5), done: true),
          task(Duration.zero),
        ],
        DateTime(2026, 12, 16, 12),
        hours: hours,
      ),
      const DayLoad(
        work: Duration(minutes: 90),
        timeLeft: Duration(hours: 5, minutes: 30),
      ),
    );
  });

  test('before the day starts all of it is left, after it nothing', () {
    expect(
      timeLeft(DateTime(2026, 12, 16, 6)),
      const Duration(hours: 8, minutes: 30),
    );
    expect(timeLeft(DateTime(2026, 12, 16, 17, 30)), isNull);
    expect(timeLeft(DateTime(2026, 12, 16, 22)), isNull);
  });

  test('a day off has no working hours', () {
    final sunday = DateTime(2026, 12, 20, 12);
    final monday = DateTime(2026, 12, 21, 12);
    const sundayOnly = 1;
    const mondayToFriday = 62;
    expect(timeLeft(sunday, workDays: mondayToFriday), isNull);
    expect(timeLeft(sunday, workDays: sundayOnly), isNotNull);
    expect(timeLeft(monday, workDays: mondayToFriday), isNotNull);
    expect(timeLeft(sunday), isNotNull);
  });
}
