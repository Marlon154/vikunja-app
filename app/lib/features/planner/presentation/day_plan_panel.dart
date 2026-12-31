import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' as intl;
import 'package:material_ui/material_ui.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/vikunja_logic.dart';
import 'package:vikunja_mobile/app/l10n/l10n.dart';
import 'package:vikunja_mobile/app/widgets/sheet_title.dart';
import 'package:vikunja_mobile/core/text/project_titles.dart';
import 'package:vikunja_mobile/features/common/presentation/empty_state.dart';
import 'package:vikunja_mobile/features/projects/presentation/reorder_slot.dart'
    show LiftedRows;
import 'package:vikunja_mobile/features/tasks/presentation/moment_formatter.dart';
import 'package:vikunja_mobile/features/tasks/presentation/task_formatting.dart';

/// A day and what could go into it: how much of its working [hours] is
/// [planned], and the tasks without a time with the minute of the next gap
/// long enough for each.
@immutable
final class DayPlan {
  const new({
    required this.day,
    required this.planned,
    required this.hours,
    required this.tasks,
  });

  final DateTime day;
  final Duration planned;
  final Duration hours;
  final List<({Task task, Duration length, int? gap})> tasks;
}

/// The day plan as a part of the planner's screen, so that a task can be
/// dragged from it into the day. Not a sheet: a route that closes or opens
/// ends every drag.
class DayPlanPanel extends ConsumerWidget {
  const new({
    required this.plan,
    required this.namesDay,
    required this.projectsById,
    required this.onPlanAt,
    required this.onPickTime,
    required this.onHeld,
    required this.onLetGo,
    required this.onClose,
    super.key,
  });

  final DayPlan plan;

  /// Whether it says which day it plans, as beside more than one.
  final bool namesDay;
  final Map<int, Project> projectsById;
  final void Function(Task task, int minute) onPlanAt;
  final ValueChanged<Task> onPickTime;
  final ValueChanged<Task> onHeld;
  final VoidCallback onLetGo;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final quiet = theme.textTheme.bodyMedium?.copyWith(
      color: theme.colorScheme.onSurfaceVariant,
    );
    final formatter = MomentFormatter.watch(context, ref);
    final DayPlan(:day, :planned, :hours, :tasks) = plan;
    final list = ListView(
      primary: false,
      // The button for a new task is over the panel's end.
      padding: EdgeInsets.only(
        bottom: 88 + MediaQuery.paddingOf(context).bottom,
      ),
      children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(16, 8, 4, 0),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SheetTitle(l10n.forkDayPlan),
                    if (namesDay)
                      Text(
                        intl.DateFormat.MMMMEEEEd(l10n.localeName).format(day),
                        style: quiet,
                      ),
                    Text(
                      l10n.forkDayPlanOf(
                        formatDuration(l10n, planned),
                        formatDuration(l10n, hours),
                      ),
                      style: quiet,
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: onClose,
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                icon: const Icon(Icons.close),
              ),
            ],
          ),
        ),
        ExcludeSemantics(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: LinearProgressIndicator(
              value: hours == Duration.zero
                  ? 0
                  : (planned.inMinutes / hours.inMinutes).clamp(0, 1),
              minHeight: 6,
              borderRadius: BorderRadius.circular(3),
            ),
          ),
        ),
        if (tasks.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: EmptyState(
              icon: Icons.event_available,
              title: l10n.forkDayPlanEmptyTitle,
              body: l10n.forkDayPlanEmptyBody,
            ),
          ),
        for (final (:task, :length, :gap) in tasks)
          _DayPlanRow(
            key: ValueKey(task.id),
            task: task,
            subtitle: [
              formatDuration(l10n, length),
              ?projectsById[task.projectId]?.displayTitle(l10n),
            ].join(' · '),
            gap: gap == null ? null : formatter.timeOfDay(momentAt(day, gap)),
            onPlan: gap == null ? null : () => onPlanAt(task, gap),
            onPickTime: () => onPickTime(task),
            onHeld: () => onHeld(task),
            onLetGo: onLetGo,
          ),
        if (tasks.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(l10n.forkDayPlanHint, style: quiet),
          ),
      ],
    );
    return Material(
      color: theme.colorScheme.surfaceContainerLow,
      elevation: 3,
      child: list,
    );
  }
}

class _DayPlanRow extends StatelessWidget {
  const new({
    required this.task,
    required this.subtitle,
    required this.gap,
    required this.onPlan,
    required this.onPickTime,
    required this.onHeld,
    required this.onLetGo,
    super.key,
  });

  final Task task;
  final String subtitle;

  /// The time of the next gap; null where there is none.
  final String? gap;
  final VoidCallback? onPlan;
  final VoidCallback onPickTime;
  final VoidCallback onHeld;
  final VoidCallback onLetGo;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final gap = this.gap;
    Widget title() =>
        Text(task.title, maxLines: 3, overflow: TextOverflow.ellipsis);
    return LongPressDraggable<Task>(
      data: task,
      maxSimultaneousDrags: 1,
      // The planner reads where the finger is, so the row is hung above it
      // here rather than by its anchor.
      dragAnchorStrategy: (_, _, _) => Offset.zero,
      feedback: Transform.translate(
        offset: const Offset(-120, -kMinInteractiveDimension),
        child: LiftedRows(width: 240, child: ListTile(title: title())),
      ),
      onDragStarted: onHeld,
      onDragEnd: (_) => onLetGo(),
      child: ListTile(
        title: title(),
        subtitle: Text(subtitle),
        onTap: onPickTime,
        trailing: gap == null
            ? Text(l10n.forkDayPlanNoGap)
            : FilledButton.tonal(
                onPressed: onPlan,
                child: Text(
                  gap,
                  semanticsLabel: l10n.forkDayPlanAt(task.title, gap),
                ),
              ),
      ),
    );
  }
}
