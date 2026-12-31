/// How a task's planned length follows its start and end, on a server with
/// task durations. The server keeps the three as sent, so the client that
/// changes one changes the others.
library;

/// Whether a start and end block a time of one day, whose length is the
/// task's. Longer ones are the days a task may take.
bool isTimeSlot(DateTime start, DateTime end) {
  final length = end.difference(start);
  return length > Duration.zero && length < const Duration(days: 1);
}

/// Whether [moment] is more than a day: midnight is how a day without a time
/// is stored.
bool hasTimeOfDay(DateTime moment) {
  final local = moment.toLocal();
  return local.hour != 0 || local.minute != 0 || local.second != 0;
}

/// The end of a task that now takes [duration]: [end] itself where the two
/// dates are no time slot to resize and no start time to count from.
DateTime? endForDuration(DateTime? start, DateTime? end, Duration duration) {
  if (start == null || duration <= Duration.zero) return end;
  final counts = end == null ? hasTimeOfDay(start) : isTimeSlot(start, end);
  return counts ? start.add(duration) : end;
}

/// The length of a task that now has these dates; [duration] itself where
/// they are no time slot.
Duration durationForDates(DateTime? start, DateTime? end, Duration duration) =>
    start != null && end != null && isTimeSlot(start, end)
    ? end.difference(start)
    : duration;
