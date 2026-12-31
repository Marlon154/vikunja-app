import 'package:meta/meta.dart';
import 'package:vikunja_domain/vikunja_domain.dart';

/// How much of today the work still to do takes.
@immutable
final class DayLoad {
  const new({required this.work, this.timeLeft});

  /// [workDays] as [UserSettings.workDays]; null counts every day.
  factory of(
    Iterable<Task> tasks,
    DateTime now, {
    required PlannerSettings hours,
    int? workDays,
  }) {
    final local = now.toLocal();
    DateTime at(ClockTime time) =>
        DateTime(local.year, local.month, local.day, time.hour, time.minute);
    final start = at(hours.dayStart);
    final left = at(hours.dayEnd)
        .difference(local.isBefore(start) ? start : local);
    final worksToday =
        workDays == null || workDays & 1 << local.weekday % 7 != 0;
    return DayLoad(
      work: [
        for (final task in tasks)
          if (!task.done) task.duration,
      ].fold(Duration.zero, (sum, duration) => sum + duration),
      timeLeft: worksToday && left > Duration.zero ? left : null,
    );
  }

  /// The durations of the open tasks; those without one count nothing.
  final Duration work;

  /// The working hours still to come; null on a day off and once they are
  /// over.
  final Duration? timeLeft;

  @override
  bool operator ==(Object other) =>
      other is DayLoad && other.work == work && other.timeLeft == timeLeft;

  @override
  int get hashCode => Object.hash(work, timeLeft);

  @override
  String toString() => 'DayLoad($work of $timeLeft)';
}
