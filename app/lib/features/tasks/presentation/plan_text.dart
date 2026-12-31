import 'package:intl/intl.dart' as intl;
import 'package:vikunja_logic/vikunja_logic.dart';
import 'package:vikunja_mobile/app/l10n/l10n.dart';
import 'package:vikunja_mobile/core/time/moments.dart';
import 'package:vikunja_mobile/features/tasks/presentation/moment_formatter.dart';

/// "Planned Thu 09:00": when the user means to work on an open task, by
/// [formatter] in the format they picked, else with the day only as far as
/// it takes: none for today, the weekday within six days, else the date.
/// [spoken] writes the day out for screen readers; [absolute] says the date
/// also for a day near [now], for a text that is read later.
String formatPlan(
  AppLocalizations l10n,
  TaskPlan plan, {
  required DateTime now,
  required MomentFormatter formatter,
  bool spoken = false,
  bool absolute = false,
}) {
  final today = now.toLocal();
  final allDay = plan.isAllDay;
  String day(DateTime moment, {required bool withTime}) {
    final local = moment.toLocal();
    if (withTime) {
      final chosen = spoken
          ? formatter.semanticsLabel(moment)
          : formatter.chosenAbsolute(moment);
      if (chosen != null) return chosen;
    }
    final away = calendarDaysBetween(today, local);
    final name = switch (away) {
      0 when withTime && !absolute => null,
      _ when spoken => intl.DateFormat.MMMMEEEEd(l10n.localeName).format(local),
      > -7 && < 7 when !absolute => intl.DateFormat.E(
        l10n.localeName,
      ).format(local),
      _ when local.year == today.year => formatter.material.formatShortMonthDay(
        local,
      ),
      _ => formatter.material.formatShortDate(local),
    };
    return [?name, if (withTime) formatter.timeOfDay(moment)].join(' ');
  }

  if (plan.isMissed(now)) {
    return l10n.forkPlanMissed(day(plan.lastDay, withTime: false));
  }
  if (plan.firstDay.isBefore(DateTime(today.year, today.month, today.day)) &&
      plan.lastDay.isAfter(plan.firstDay)) {
    return l10n.forkPlannedUntil(day(plan.lastDay, withTime: false));
  }
  if (allDay &&
      !absolute &&
      calendarDaysBetween(today, plan.start.toLocal()) == 0) {
    return l10n.forkPlannedToday;
  }
  return l10n.forkPlanned(day(plan.start, withTime: !allDay));
}
