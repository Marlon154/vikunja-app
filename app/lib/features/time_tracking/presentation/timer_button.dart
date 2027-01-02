import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/vikunja_logic.dart';
import 'package:vikunja_mobile/app/l10n/l10n.dart';
import 'package:vikunja_mobile/core/time/clock_tick_provider.dart';
import 'package:vikunja_mobile/features/common/presentation/action_failure_text.dart';
import 'package:vikunja_mobile/features/tasks/presentation/task_formatting.dart';
import 'package:vikunja_mobile/features/time_tracking/application/running_timer.dart';

final _log = Logger('TimerButton');

/// Starts a timer on [start], or stops the running one without it. A failure
/// is said in a notice.
Future<void> changeTimer(
  BuildContext context,
  WidgetRef ref, {
  TimerTarget? start,
}) async {
  final l10n = context.l10n;
  final messenger = ScaffoldMessenger.of(context);
  final timer = ref.read(runningTimerProvider.notifier);
  unawaited(HapticFeedback.selectionClick());
  try {
    await (start == null ? timer.stop() : timer.start(start));
  } on Object catch (error) {
    _log.warning('Changing the timer failed: ${error.runtimeType}');
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(timerFailureText(l10n, error))));
  }
}

/// Starts a timer on [target], or stops it while it runs, when it also says
/// for how long it has.
class TimerButton extends ConsumerStatefulWidget {
  const new({required this.label, required this.target, super.key});

  final String label;
  final TimerTarget target;

  @override
  ConsumerState<TimerButton> createState() => _TimerButtonState();
}

class _TimerButtonState extends ConsumerState<TimerButton> {
  var _sending = false;

  Future<void> _tap({required bool stops}) async {
    setState(() => _sending = true);
    await changeTimer(context, ref, start: stops ? null : widget.target);
    if (mounted) setState(() => _sending = false);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final colors = Theme.of(context).colorScheme;
    final running = ref.watch(runningTimerProvider).value;
    final runs = isTimerOn(running, widget.target);
    final elapsed = runs
        ? ref.watch(clockTickProvider).difference(running!.start)
        : Duration.zero;
    final text = elapsed < const Duration(minutes: 1)
        ? widget.label
        : '${widget.label} · '
              '${formatDuration(l10n, Duration(minutes: elapsed.inMinutes))}';
    final onTap = _sending ? null : () => unawaited(_tap(stops: runs));
    return Semantics(
      container: true,
      button: true,
      enabled: !_sending,
      label: runs ? l10n.forkTimerStop(text) : l10n.forkTimerStart(text),
      excludeSemantics: true,
      onTap: onTap,
      child: ActionChip(
        avatar: Icon(
          runs ? Icons.stop : Icons.play_arrow,
          color: runs ? colors.onPrimaryContainer : colors.primary,
        ),
        label: Text(text, maxLines: 1, overflow: TextOverflow.ellipsis),
        labelStyle: runs ? TextStyle(color: colors.onPrimaryContainer) : null,
        backgroundColor: runs ? colors.primaryContainer : null,
        onPressed: onTap,
      ),
    );
  }
}

/// Whether the running timer is on [target], rebuilt when that changes.
bool watchTimerOn(WidgetRef ref, TimerTarget target) => ref.watch(
  runningTimerProvider.select((running) => isTimerOn(running.value, target)),
);

/// The timer of [task]. Nothing where time cannot be tracked, and for a task
/// the server does not have yet; a done task only gets its running timer
/// stopped.
class TaskTimerButton extends ConsumerWidget {
  const new({required this.task, super.key});

  final Task task;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final target = timerOnTask(task.id);
    final shows =
        task.id > 0 &&
        ref.watch(timeTrackingAccountProvider) != null &&
        (!task.done || watchTimerOn(ref, target));
    if (!shows) return const SizedBox.shrink();
    return TimerButton(label: context.l10n.forkTimer, target: target);
  }
}

/// Our text for a timer that did not start or stop.
String timerFailureText(AppLocalizations l10n, Object error) =>
    noOutageFailureText(l10n, error) ??
    switch (error) {
      // The server may have started or stopped it all the same.
      NetworkFailure() when mayHaveApplied(error) => l10n.forkTimerUnconfirmed,
      NetworkFailure() => l10n.forkTimerNeedsConnection,
      _ => actionFailureText(l10n, error) ?? l10n.forkTimerFailed,
    };
