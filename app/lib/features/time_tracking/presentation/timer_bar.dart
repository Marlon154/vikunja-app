import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/vikunja_logic.dart';
import 'package:vikunja_mobile/app/l10n/l10n.dart';
import 'package:vikunja_mobile/core/settings/user_settings_providers.dart';
import 'package:vikunja_mobile/core/text/project_titles.dart';
import 'package:vikunja_mobile/features/projects/application/projects_provider.dart';
import 'package:vikunja_mobile/features/tasks/presentation/pickers/picker_sheet.dart';
import 'package:vikunja_mobile/features/time_tracking/application/running_timer.dart';
import 'package:vikunja_mobile/features/time_tracking/presentation/timer_button.dart';

/// The user's quick timers, and before them a running timer that is none of
/// them. In a project the time goes to it. Nothing where time cannot be
/// tracked or there is no timer to show.
class TimerBar extends ConsumerWidget {
  const new({this.projectId, this.padding = EdgeInsets.zero, super.key});

  final int? projectId;

  /// Around the bar while it shows.
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(timeTrackingAccountProvider) == null) {
      return const SizedBox.shrink();
    }
    final settings = ref.watch(userSettingsProvider).value;
    // The defaults would show for a moment to a user who changed them.
    if (settings == null) return const SizedBox.shrink();
    final l10n = context.l10n;
    final projects = ref.watch(projectsProvider).value ?? const <Project>[];
    final targets = quickTimerTargets(
      settings.quickTimers ??
          [QuickTimer(l10n.forkTimerCode), QuickTimer(l10n.forkTimerRead)],
      projectIds: {for (final project in projects) project.id},
      projectId: projectId,
    );
    final running = ref.watch(runningTimerProvider).value;
    final other =
        running != null && !targets.any((target) => isTimerOn(running, target))
        ? running
        : null;
    if (targets.isEmpty && other == null) return const SizedBox.shrink();
    return Padding(
      padding: padding,
      child: Wrap(
        spacing: 8,
        children: [
          if (other != null)
            TimerButton(
              key: const ValueKey('other'),
              label: _nameOf(l10n, other, projects),
              target: (
                taskId: other.taskId,
                projectId: other.projectId,
                comment: other.comment,
              ),
            ),
          for (final target in targets)
            TimerButton(
              key: ValueKey((target.comment, target.projectId)),
              label: target.comment,
              target: target,
            ),
        ],
      ),
    );
  }

  static String _nameOf(
    AppLocalizations l10n,
    TimeEntry entry,
    List<Project> projects,
  ) {
    final project = projects
        .where((project) => project.id == entry.projectId)
        .firstOrNull;
    return switch (entry) {
      TimeEntry(:final taskTitle?) => taskTitle,
      _ when entry.comment.trim().isNotEmpty => entry.comment.trim(),
      _ => project?.displayTitle(l10n) ?? l10n.forkTimer,
    };
  }
}

/// The timers of [project], opened from its menu.
Future<void> showTimerSheet(BuildContext context, Project project) =>
    showPickerSheet<void>(
      context,
      builder: (context, scrollController) => SingleChildScrollView(
        controller: scrollController,
        padding: const EdgeInsets.only(bottom: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PickerHeader(title: context.l10n.forkTimers),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                context.l10n.forkTimersOnProject(
                  project.displayTitle(context.l10n),
                ),
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            TimerBar(
              projectId: project.id,
              padding: const EdgeInsets.symmetric(horizontal: 16),
            ),
          ],
        ),
      ),
    );
