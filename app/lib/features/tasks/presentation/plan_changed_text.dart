import 'package:intl/intl.dart' as intl;
import 'package:material_ui/material_ui.dart' show DateUtils;
import 'package:vikunja_logic/vikunja_logic.dart';
import 'package:vikunja_mobile/app/l10n/l10n.dart';
import 'package:vikunja_mobile/features/tasks/presentation/moment_formatter.dart';

/// "Planned 9:00 AM – 10:00 AM", with the day in front unless it is today;
/// "No longer planned" for a task without a plan.
String planChangedText(
  AppLocalizations l10n,
  TaskSchedule schedule, {
  required DateTime now,
  required MomentFormatter formatter,
}) {
  final (:start, :end, duration: _) = schedule;
  if (start == null || end == null) return l10n.forkPlanRemoved;
  final day = start.toLocal();
  final time = formatter.timeOfDay(start);
  return l10n.forkPlanChanged(
    DateUtils.isSameDay(day, now.toLocal())
        ? time
        : '${intl.DateFormat.MMMEd(l10n.localeName).format(day)}, $time',
    formatter.timeOfDay(end),
  );
}
