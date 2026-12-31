import 'package:vikunja_logic/vikunja_logic.dart';
import 'package:vikunja_mobile/app/l10n/l10n.dart';
import 'package:vikunja_mobile/features/tasks/presentation/task_formatting.dart';

/// "2 h of work, 3 h to spare until 18:00"; null without any task that
/// says how long it takes. [end] is the end of the working hours.
String? workLeftText(
  AppLocalizations l10n,
  DayLoad load, {
  required String end,
}) {
  if (load.work <= Duration.zero) return null;
  final work = formatDuration(l10n, load.work);
  final timeLeft = load.timeLeft;
  if (timeLeft == null) return l10n.forkWorkLeft(work);
  final spare = timeLeft - load.work;
  return spare.isNegative
      ? l10n.forkWorkLeftOver(work, formatDuration(l10n, -spare), end)
      : l10n.forkWorkLeftFits(work, formatDuration(l10n, spare), end);
}
