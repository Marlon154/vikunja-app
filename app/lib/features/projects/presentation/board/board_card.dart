import 'dart:async';

import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/vikunja_logic.dart';
import 'package:vikunja_mobile/app/l10n/l10n.dart';
import 'package:vikunja_mobile/features/common/presentation/avatar_stack.dart';
import 'package:vikunja_mobile/features/projects/application/project_access.dart';
import 'package:vikunja_mobile/features/tasks/presentation/moment_formatter.dart';
import 'package:vikunja_mobile/features/tasks/presentation/selected_task_highlight.dart';
import 'package:vikunja_mobile/features/tasks/presentation/task_detail_pane.dart';
import 'package:vikunja_mobile/features/tasks/presentation/task_link_button.dart';
import 'package:vikunja_mobile/features/tasks/presentation/task_meta.dart';
import 'package:vikunja_mobile/features/tasks/presentation/task_row.dart';
import 'package:vikunja_mobile/features/tasks/presentation/task_row_parts.dart';
import 'package:vikunja_mobile/features/tasks/presentation/task_summary.dart';
import 'package:vikunja_mobile/features/time_tracking/presentation/timer_button.dart';

/// A task on a kanban board with the web card's content: one semantics node
/// that reads it like the task row, taps open the task, and [actions] move
/// it for screen readers. The checkbox before the title completes it, as on
/// the fork's web board; no star, as on the web.
/// Selected while its task is open in the pane beside the board.
class BoardCard extends ConsumerWidget {
  const new({
    required this.task,
    required this.now,
    required this.minimumPriority,
    this.pending = false,
    this.onTap,
    this.onDoneChanged,
    this.actions = const {},
    this.subtasksExpanded,
    this.onToggleSubtasks,
    super.key,
  });

  final Task task;
  final DateTime now;

  /// `UserSettings.effectiveMinimumPriority`.
  final int minimumPriority;

  /// A change of the task still waits to be sent.
  final bool pending;
  final VoidCallback? onTap;

  /// An indicator only without it, and in a project the user may only read.
  final ValueChanged<bool>? onDoneChanged;
  final Map<CustomSemanticsAction, VoidCallback> actions;

  /// Whether its subtasks in the column show; null for a card without any.
  /// [onToggleSubtasks] shows or hides them.
  final bool? subtasksExpanded;
  final VoidCallback? onToggleSubtasks;

  static const _radius = Radius.circular(12);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final summary = TaskSummary.of(
      task,
      now: now,
      minimumPriority: minimumPriority,
      formatter: MomentFormatter.watch(context, ref),
    );
    final mutedSmall = theme.textTheme.bodySmall?.copyWith(
      color: colors.onSurfaceVariant,
    );
    final iconSize = metaIconSize(context);
    Widget metaIcon(IconData icon) =>
        Icon(icon, size: iconSize, color: colors.onSurfaceVariant);
    final taskColor = summary.taskColor;
    final link = taskWebLinkOf(task);
    final timer = timerOnTask(task.id);
    final timed = watchTimerOn(ref, timer);

    final meta = [
      if (summary.showsPriority) PriorityFlag(priority: task.priority),
      if (summary.dueText case final due?)
        DueBadge(text: due, tone: summary.dueTone),
      if (summary.planText case final plan?)
        PlanBadge(text: plan, missed: summary.planMissed),
      if (!summary.checklist.isEmpty)
        ChecklistCount(statistics: summary.checklist, style: mutedSmall),
      if (summary.subtasks case (:final done, :final total))
        SubtaskCount(done: done, total: total),
      if (task.commentCount > 0)
        CommentCount(count: task.commentCount, unread: task.isUnread),
      if (summary.described) metaIcon(Icons.notes),
      if (task.repeats) metaIcon(Icons.repeat),
      if (pending) metaIcon(Icons.cloud_off_outlined),
      if (link != null) TaskLinkButton(link: link),
      if (timed) TimerButton(label: l10n.forkTimer, target: timer),
    ];
    final title = Text(
      task.title,
      style: task.done
          ? theme.textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
              decoration: TextDecoration.lineThrough,
            )
          : theme.textTheme.bodyMedium,
    );
    final readOnly = ref.watch(
      projectAccessProvider(task.projectId)
          .select((access) => !access.canChangeTasks),
    );
    final onDone = readOnly ? null : onDoneChanged;
    final selected = TaskDetailPaneScope.isSelected(context, task.id);

    final toggle = switch ((subtasksExpanded, onToggleSubtasks)) {
      (final expanded?, final onToggle?) => (
        label: expanded
            ? l10n.taskHideSubtasks(task.title)
            : l10n.taskShowSubtasks(task.title),
        icon: expanded ? Icons.expand_less : Icons.expand_more,
        onPressed: onToggle,
      ),
      _ => null,
    };
    final details = Padding(
      padding: const EdgeInsetsDirectional.only(top: 12, end: 12, bottom: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (taskColor == null)
            title
          else
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text.rich(
                  WidgetSpan(
                    alignment: PlaceholderAlignment.middle,
                    child: ColorDot(color: taskColor),
                  ),
                  style: theme.textTheme.bodyMedium,
                ),
                const SizedBox(width: 6),
                Expanded(child: title),
              ],
            ),
          if (summary.labels.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Wrap(
                spacing: 4,
                runSpacing: 4,
                children: [
                  for (final label in summary.labels) LabelPill(label: label),
                ],
              ),
            ),
          if (summary.percent > 0)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: TaskProgressBar(percentDone: task.percentDone),
            ),
          if (meta.isNotEmpty || task.assignees.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 10,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: meta,
                    ),
                  ),
                  if (task.assignees.isNotEmpty) ...[
                    const SizedBox(width: 8),
                    AvatarStack(users: task.assignees),
                  ],
                ],
              ),
            ),
        ],
      ),
    );
    final content = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: kMinInteractiveDimension),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TaskDoneControl(
            done: task.done,
            onChanged: onDone,
            readOnly: readOnly,
          ),
          Expanded(child: details),
          if (toggle != null)
            IconButton(
              onPressed: toggle.onPressed,
              tooltip: toggle.label,
              icon: Icon(toggle.icon, color: colors.onSurfaceVariant),
            ),
        ],
      ),
    );

    return Semantics(
      container: true,
      button: onTap != null,
      label: summary.semanticsLabel(l10n, pending: pending),
      selected: selected ? true : null,
      onTap: onTap,
      expanded: toggle == null ? null : subtasksExpanded,
      customSemanticsActions: {
        if (onDone != null)
          CustomSemanticsAction(
            label: task.done ? l10n.taskMarkNotDone : l10n.taskMarkDone,
          ): () =>
              onDone(!task.done),
        if (toggle != null)
          CustomSemanticsAction(label: toggle.label): toggle.onPressed,
        ...actions,
        if (link != null)
          if (openTaskLinkAction(context, ref, link) case (
            final label,
            final open,
          ))
            CustomSemanticsAction(label: label): open,
        if (timed)
          CustomSemanticsAction(
            label: l10n.forkTimerStop(l10n.forkTimer),
          ): () =>
              unawaited(changeTimer(context, ref)),
      },
      child: ExcludeSemantics(
        child: Card(
          margin: EdgeInsets.zero,
          elevation: 1,
          // A dark surface is darker than the column, and no shadow shows
          // there to lift the card.
          color: theme.brightness == Brightness.dark
              ? colors.surfaceContainerHigh
              : colors.surface,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(_radius),
          ),
          clipBehavior: Clip.antiAlias,
          child: SelectedTaskHighlight(
            selected: selected,
            cardRadius: _radius,
            child: InkWell(onTap: onTap, child: content),
          ),
        ),
      ),
    );
  }
}
