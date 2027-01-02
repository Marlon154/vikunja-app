import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/vikunja_logic.dart';
import 'package:vikunja_mobile/app/l10n/l10n.dart';
import 'package:vikunja_mobile/core/repositories/repository_providers.dart';
import 'package:vikunja_mobile/features/common/presentation/local_change.dart';
import 'package:vikunja_mobile/features/planner/application/schedule_change.dart';
import 'package:vikunja_mobile/features/tasks/application/account_context_providers.dart';
import 'package:vikunja_mobile/features/tasks/application/move_dates.dart';
import 'package:vikunja_mobile/features/tasks/presentation/confirm_dialog.dart';
import 'package:vikunja_mobile/features/tasks/presentation/task_write_feedback.dart';

/// Plans [task] as [to], with the deadline [due] if one is given, and answers
/// what takes it back, to [before] when that isn't [task]; null when nothing
/// was written. Where reminders would then fall at the same moment, of which
/// the server keeps one, it asks first.
Future<VoidCallback?> savePlan(
  BuildContext context,
  WidgetRef ref,
  Task task,
  TaskSchedule to, {
  DateTime? due,
  Task? before,
}) async {
  final repository = ref.read(taskRepositoryProvider);
  if (repository == null) return null;
  final durations = ref.read(activeServerHasProvider(Capability.taskDuration));
  final newDue = due?.toUtc() ?? task.dueDate;
  final changes = scheduleChange(
    taskScheduleOf(task),
    to,
    durations: durations,
    due: (from: task.dueDate, to: newDue),
  );
  if (changes == null) return null;
  final l10n = context.l10n;
  final messenger = ScaffoldMessenger.maybeOf(context);
  final dates = (due: newDue, start: to.start, end: to.end);
  if (datesMergeReminders(task, dates)) {
    final confirmed = await confirmAdaptive(
      context,
      title: l10n.forkPlanCoincideTitle,
      body: l10n.taskDetailDueDateCoincideBody,
      confirmLabel: l10n.taskDetailDueDateCoincideConfirm,
    );
    if (!confirmed) return null;
  }
  unawaited(HapticFeedback.selectionClick());
  final saved = await saveLocalChangeIn(
    messenger,
    l10n,
    () => repository.updateTask(task.id, changes),
    action: 'Planning a task',
  );
  if (!saved) return null;
  final former = before ?? task;
  final undo = scheduleChange(
    to,
    taskScheduleOf(former),
    durations: durations,
    due: (from: newDue, to: former.dueDate),
    // The server kept one of the reminders that fell together.
    reminders: datesMergeReminders(former, dates) ? former.reminders : null,
  );
  if (undo == null) return null;
  return () {
    unawaited(HapticFeedback.selectionClick());
    unawaited(
      saveLocalChangeIn(
        messenger,
        l10n,
        () => repository.updateTask(task.id, undo),
        action: 'Undoing a plan',
      ),
    );
  };
}

/// [text] with Undo, in place of a notice still up. With [onMoveDeadline] the
/// plan ends after the deadline, and the notice offers to move that too.
void showPlanSaved(
  BuildContext context,
  String text, {
  required VoidCallback onUndo,
  VoidCallback? onMoveDeadline,
}) {
  final l10n = context.l10n;
  final messenger = ScaffoldMessenger.of(context);
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: onMoveDeadline == null
            ? Text(text)
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.forkPlanAfterDeadline(text)),
                  TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: Theme.of(context)
                          .colorScheme
                          .inversePrimary,
                      padding: EdgeInsets.zero,
                    ),
                    onPressed: () {
                      messenger.hideCurrentSnackBar();
                      onMoveDeadline();
                    },
                    child: Text(l10n.forkPlanMoveDeadline),
                  ),
                ],
              ),
        duration: markedDoneSnackBarDuration,
        // Under a screen reader it stays until dismissed, so Undo can be
        // reached.
        persist: MediaQuery.accessibleNavigationOf(context),
        action: SnackBarAction(label: l10n.undo, onPressed: onUndo),
      ),
    );
}
