import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:logging/logging.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/vikunja_logic.dart';
import 'package:vikunja_mobile/app/l10n/l10n.dart';
import 'package:vikunja_mobile/app/layout/readable_app_bar.dart';
import 'package:vikunja_mobile/app/layout/readable_width.dart';
import 'package:vikunja_mobile/core/platform/app_settings_page.dart';
import 'package:vikunja_mobile/core/platform/device_position.dart';
import 'package:vikunja_mobile/core/repositories/place_repository_providers.dart';
import 'package:vikunja_mobile/core/text/project_titles.dart';
import 'package:vikunja_mobile/core/time/clock_tick_provider.dart';
import 'package:vikunja_mobile/features/common/presentation/centered_scroll_view.dart';
import 'package:vikunja_mobile/features/common/presentation/data_failure_card.dart';
import 'package:vikunja_mobile/features/common/presentation/empty_state.dart';
import 'package:vikunja_mobile/features/common/presentation/loading_placeholder.dart';
import 'package:vikunja_mobile/features/common/presentation/refreshable_list.dart';
import 'package:vikunja_mobile/features/common/presentation/screen_title.dart';
import 'package:vikunja_mobile/features/common/presentation/section_card.dart';
import 'package:vikunja_mobile/features/places/presentation/place_texts.dart';
import 'package:vikunja_mobile/features/places/presentation/position_failure_text.dart';
import 'package:vikunja_mobile/features/projects/application/projects_provider.dart';
import 'package:vikunja_mobile/features/sync/application/outbox_providers.dart';
import 'package:vikunja_mobile/features/tasks/application/minimum_priority_provider.dart';
import 'package:vikunja_mobile/features/tasks/presentation/task_detail_sheet.dart';
import 'package:vikunja_mobile/features/tasks/presentation/task_list_actions.dart';
import 'package:vikunja_mobile/features/tasks/presentation/task_row.dart';
import 'package:vikunja_mobile/features/upcoming/application/upcoming_providers.dart';

final _log = Logger('Nearby');

/// The open tasks for the places the user is at, the nearest place first.
/// The position is read once per visit and refresh, never in the
/// background, and compared here: unlike the web app's page this one sends
/// the server nothing, as the device has the open tasks. Where the user has
/// not allowed the position yet, the page says first what happens to it.
class NearbyPage extends ConsumerStatefulWidget {
  const new({super.key});

  @override
  ConsumerState<NearbyPage> createState() => _NearbyPageState();
}

class _NearbyPageState extends ConsumerState<NearbyPage>
    with TaskListActions<NearbyPage> {
  DevicePosition? _position;
  PositionProblem? _problem;
  var _locating = false;

  /// Of the last read of the places.
  Object? _placesFailure;

  /// Until the page knows whether it has to ask.
  var _checking = true;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _returned);
    unawaited(Future(_start));
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  /// Back from the system's settings, where the user may have allowed what
  /// kept the position from the app.
  Future<void> _returned() async {
    if (_problem == null || _locating) return;
    final allowed =
        await ref.read(positionSourceProvider)?.isAllowed() ?? false;
    if (allowed && mounted && _problem != null) await _locate();
  }

  Future<void> _start() async {
    unawaited(_readPlaces());
    final allowed =
        await ref.read(positionSourceProvider)?.isAllowed() ?? false;
    if (!mounted) return;
    setState(() => _checking = false);
    if (allowed) await _locate();
  }

  /// The places on the device do until they are read; what fails is said
  /// only where there are none.
  Future<void> _readPlaces() async {
    if (!mounted) return;
    if (_placesFailure != null) setState(() => _placesFailure = null);
    try {
      await ref.read(placeRepositoryProvider)?.refresh();
    } on Object catch (error) {
      _log.info('Reading the places failed: ${error.runtimeType}');
      if (mounted) setState(() => _placesFailure = error);
    }
  }

  Future<void> _locate() async {
    final source = ref.read(positionSourceProvider);
    if (_locating) return;
    setState(() {
      _locating = true;
      _problem = null;
    });
    DevicePosition? position;
    PositionProblem? problem;
    try {
      position = await source?.current();
      if (position == null) problem = PositionProblem.unavailable;
    } on PositionFailure catch (failure) {
      problem = failure.problem;
    }
    if (!mounted) return;
    setState(() {
      _locating = false;
      _position = position;
      _problem = problem;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final position = _position;
    // Another account has other places.
    ref.listen(placeRepositoryProvider, (_, _) => unawaited(_readPlaces()));
    return Scaffold(
      appBar: ReadableAppBar(
        maxWidth: ReadableWidth.list,
        title: ScreenTitle(l10n.forkNearby),
        actions: [
          if (position != null)
            RefreshButton(
              onPressed: _locating ? null : () => unawaited(_locate()),
            ),
        ],
      ),
      body: position == null
          ? CenteredScrollView(
              maxWidth: ReadableWidth.list,
              child: _checking || _locating
                  ? LoadingPlaceholder(label: l10n.forkNearbyLooking)
                  : _ask(),
            )
          : RefreshIndicator.adaptive(
              onRefresh: _locate,
              child: _tasks(position),
            ),
    );
  }

  Widget _ask() {
    final l10n = context.l10n;
    final problem = _problem;
    final settings = problem == PositionProblem.blocked;
    return EmptyState(
      icon: problem == null ? Icons.near_me_outlined : Icons.location_off,
      title: problem == null ? l10n.forkNearbyBody : l10n.forkPositionTitle,
      body: problem == null
          ? l10n.forkNearbyPrivacy
          : positionFailureText(l10n, problem),
      action: FilledButton.icon(
        onPressed: settings
            ? () => unawaited(ref.read(appSettingsPageProvider).open())
            : () => unawaited(_locate()),
        icon: Icon(settings ? Icons.settings_outlined : Icons.my_location),
        label: Text(
          settings ? l10n.forkPositionSettings : l10n.forkNearbyStart,
        ),
      ),
    );
  }

  Widget _tasks(DevicePosition position) {
    final l10n = context.l10n;
    final places = ref.watch(storedPlacesProvider).value;
    final tasks = ref.watch(activeOpenTasksProvider).value;
    if (places == null || tasks == null) {
      final failure = places == null ? _placesFailure : null;
      return CenteredScrollView(
        maxWidth: ReadableWidth.list,
        child: failure == null
            ? LoadingPlaceholder(label: l10n.forkPlacesLoading)
            : DataFailureCard(
                error: failure,
                stale: false,
                onRetry: () => unawaited(_readPlaces()),
              ),
      );
    }
    final sections = tasksNear(
      placesNear(position.point, places, accuracy: position.accuracy),
      // A task done here stays until its Undo has gone.
      [
        for (final task in withLeavingTasks(tasks))
          if (task.places.isNotEmpty) task,
      ],
    );
    if (sections.isEmpty) {
      final inexact = isInexact(position.accuracy);
      return CenteredScrollView(
        maxWidth: ReadableWidth.list,
        child: EmptyState(
          icon: Icons.done_all,
          title: l10n.forkNearbyNoneTitle,
          body: [
            l10n.forkNearbyNone,
            if (inexact)
              l10n.forkPositionInexact(distanceText(l10n, position.accuracy)),
          ].join('\n\n'),
          action: inexact
              ? OutlinedButton.icon(
                  onPressed: () =>
                      unawaited(ref.read(appSettingsPageProvider).open()),
                  icon: const Icon(Icons.settings_outlined),
                  label: Text(l10n.forkPositionSettings),
                )
              : null,
        ),
      );
    }
    final projects = {
      for (final project in ref.watch(projectsProvider).value ?? <Project>[])
        project.id: project,
    };
    final pendingIds =
        ref.watch(pendingTaskIdsProvider).unwrapPrevious().value ?? const {};
    final now = ref.watch(clockTickProvider);
    final minimumPriority = ref.watch(minimumPriorityProvider);
    return ReadableWidth.builder(
      maxWidth: ReadableWidth.list,
      builder: (_, _, inset) => ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        // The page's context still carries the status bar, which the app bar
        // already takes.
        padding:
            MediaQuery.paddingOf(context).copyWith(top: 0) +
            EdgeInsets.fromLTRB(inset, 0, inset, 24),
        children: [
          for (final (:nearby, :tasks) in sections)
            SectionCard(
              title: l10n.forkNearbyAt(
                nearby.place.title,
                distanceText(l10n, nearby.distance),
              ),
              count: tasks.length,
              children: [
                for (final task in tasks)
                  TaskRow(
                    key: ValueKey((nearby.place.id, task.id)),
                    task: task,
                    now: now,
                    minimumPriority: minimumPriority,
                    projectTitle: projects[task.projectId]?.displayTitle(l10n),
                    projectHexColor: projects[task.projectId]?.hexColor,
                    pending: pendingIds.contains(task.id),
                    onTap: () => unawaited(showTaskDetail(context, task: task)),
                    onDoneChanged: (done) =>
                        unawaited(setTaskDone(task, done: done)),
                    onFavoriteChanged: (favorite) =>
                        unawaited(setTaskFavorite(task, favorite: favorite)),
                    onDueDate: () => unawaited(changeTaskDueDate(task)),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
