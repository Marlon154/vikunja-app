import 'package:material_ui/material_ui.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_mobile/app/l10n/l10n.dart';
import 'package:vikunja_mobile/features/tasks/application/repeat_editor.dart';
import 'package:vikunja_mobile/features/tasks/presentation/task_formatting.dart';

/// In place of the repeat editor for a rule the editor cannot express, such
/// as Mondays and Fridays: the rule in words, and only removing it. A new
/// repeat can be set once the removal is saved.
class LockedRepeatSection extends StatelessWidget {
  const new({
    required this.task,
    required this.value,
    required this.onChanged,
    super.key,
  });

  /// Whether [task] has such a rule.
  static bool locks(Task task) =>
      !(task.calendarRepeat?.fitsRepeatFields ?? true);

  /// The task as the page opened it.
  final Task task;

  final RepeatSetting value;
  final ValueChanged<RepeatSetting> onChanged;

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final theme = Theme.of(context);
    final removed = value.mode == RepeatEditorMode.none;
    final rule = formatRepeat(
      l10n,
      task,
      firstDayOfWeekIndex: MaterialLocalizations.of(context)
          .firstDayOfWeekIndex,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          removed ? l10n.repeatModeNone : rule ?? l10n.repeatModeNone,
          style: theme.textTheme.bodyLarge,
        ),
        const SizedBox(height: 4),
        Text(
          removed ? l10n.forkRepeatRemovedHint : l10n.forkRepeatLockedHint,
          style: theme.textTheme.bodyMedium?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () => onChanged(
            removed ? RepeatSetting.fromTask(task) : RepeatSetting.none,
          ),
          child: Text(removed ? l10n.forkRepeatKeep : l10n.forkRepeatRemove),
        ),
      ],
    );
  }
}
