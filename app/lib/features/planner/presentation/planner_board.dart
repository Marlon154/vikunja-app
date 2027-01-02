import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show kTouchSlop;
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' as intl;
import 'package:material_ui/material_ui.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/vikunja_logic.dart';
import 'package:vikunja_mobile/app/l10n/l10n.dart';
import 'package:vikunja_mobile/app/layout/readable_width.dart';
import 'package:vikunja_mobile/core/settings/user_settings_providers.dart';
import 'package:vikunja_mobile/core/text/project_titles.dart';
import 'package:vikunja_mobile/core/time/clock_provider.dart';
import 'package:vikunja_mobile/core/time/clock_tick_provider.dart';
import 'package:vikunja_mobile/features/common/presentation/day_picker.dart';
import 'package:vikunja_mobile/features/common/presentation/motion.dart';
import 'package:vikunja_mobile/features/common/presentation/option_sheet.dart';
import 'package:vikunja_mobile/features/planner/application/planner_providers.dart';
import 'package:vikunja_mobile/features/planner/application/schedule_change.dart';
import 'package:vikunja_mobile/features/planner/presentation/day_plan_panel.dart';
import 'package:vikunja_mobile/features/planner/presentation/plan_writes.dart';
import 'package:vikunja_mobile/features/planner/presentation/planner_grid.dart';
import 'package:vikunja_mobile/features/planner/presentation/planner_tiles.dart';
import 'package:vikunja_mobile/features/projects/presentation/reorder_slot.dart'
    show DragEdgeScroller;
import 'package:vikunja_mobile/features/tasks/application/display_settings.dart';
import 'package:vikunja_mobile/features/tasks/presentation/bulk_task_actions.dart';
import 'package:vikunja_mobile/features/tasks/presentation/create/new_task_sheet.dart';
import 'package:vikunja_mobile/features/tasks/presentation/moment_formatter.dart';
import 'package:vikunja_mobile/features/tasks/presentation/pickers/time_picker.dart';
import 'package:vikunja_mobile/features/tasks/presentation/plan_changed_text.dart';
import 'package:vikunja_mobile/features/tasks/presentation/task_detail_pane.dart';
import 'package:vikunja_mobile/features/tasks/presentation/task_list_actions.dart';

/// One or a few days side by side on an hour grid, with what is due and what
/// takes the whole day above it.
///
/// A tap opens a task, one on empty time adds one there. Held and moved, a
/// task goes to another time, or by its lower edge gets another length; held
/// and let go, it offers the same as buttons, which screen readers find as
/// actions of the task. Every change can be undone, and none changes a
/// deadline.
class PlannerBoard extends ConsumerStatefulWidget {
  const new({
    required this.tasks,
    required this.dayCount,
    required this.projectsById,
    this.projectId,
    this.canAdd = true,
    this.header,
    this.onDayPlan,
    super.key,
  });

  /// The open tasks, and the done ones that are to stay in their days.
  final List<Task> tasks;
  final int dayCount;
  final Map<int, Project> projectsById;

  /// Where a task added here goes; null for the user's own choice.
  final int? projectId;
  final bool canAdd;

  /// Above the days, with the notices of the page.
  final Widget? header;

  /// Told whether the day plan shows, whose rows end where a floating button
  /// is.
  final ValueChanged<bool>? onDayPlan;

  @override
  ConsumerState<PlannerBoard> createState() => PlannerBoardState();
}

/// What is held: a block of the grid, one of the entries above it, or a row
/// of the day plan.
final class _Held {
  new({
    required this.task,
    required this.length,
    required this.grabbedAt,
    this.beganBefore = false,
    this.resizes,
  });

  final Task task;
  final Duration length;

  /// Minutes from the start of the task to the finger; to its end while
  /// it [resizes].
  final double grabbedAt;

  /// Held by its part on a later day, so that it may start before the day
  /// it is dropped on, too.
  final bool beganBefore;

  /// The plan and the day of a block held by its lower edge.
  final ({TaskPlan plan, int day})? resizes;

  Offset? from;
  Offset? pointer;
  bool moved = false;

  /// Where it would go, in minutes of one of the days shown.
  ({int day, int start, int end})? target;
}

enum _PlanAction {
  earlier,
  later,
  shorter,
  longer,
  pickTime,
  nextDay,
  remove,
  done,
}

class PlannerBoardState extends ConsumerState<PlannerBoard>
    with TaskListActions<PlannerBoard> {
  /// Null follows today.
  DateTime? _pickedDay;
  ScrollController? _scroll;
  final GlobalKey _viewKey = GlobalKey();
  final GlobalKey _daysKey = GlobalKey();
  late final _edgeScroller = DragEdgeScroller(onScrolled: _follow);
  _Held? _held;

  /// Whether the day plan takes a part of the screen.
  bool _dayPlanOpen = false;

  /// As last built.
  List<PlannerDay> _days = const [];
  PlannerMetrics _metrics = PlannerMetrics.of(const PlannerSettings());

  @override
  void dispose() {
    _edgeScroller.stop();
    _scroll?.dispose();
    super.dispose();
  }

  PlannerSettings get _settings => ref.read(plannerSettingsProvider);

  DateTime get _today => DateUtils.dateOnly(ref.read(clockProvider)());

  DateTime get _firstDay => _pickedDay ?? _today;

  void _show(DateTime day) => setState(
    () => _pickedDay = DateUtils.isSameDay(day, _today)
        ? null
        : DateUtils.dateOnly(day),
  );

  void _turn(int pages) =>
      _show(DateUtils.addDaysToDate(_firstDay, pages * widget.dayCount));

  void _showNow() {
    setState(() => _pickedDay = null);
    final scroll = _scroll;
    if (scroll == null || !scroll.hasClients) return;
    final offset = _metrics
        .topOf(_minuteNow - 60)
        .clamp(0.0, scroll.position.maxScrollExtent);
    if (reduceMotionOf(context)) {
      scroll.jumpTo(offset);
    } else {
      scroll.animateTo(
        offset,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
  }

  Future<void> _pickDay() async {
    final now = ref.read(clockProvider)();
    final first = _firstDay;
    final day = await pickDay(
      context,
      initial: first,
      first: DateTime(math.min(first.year, now.year) - 5),
      last: DateTime(math.max(first.year, now.year) + 5, 12, 31),
      now: now,
      firstDayOfWeekIndex: ref
          .read(displaySettingsProvider)
          .firstDayOfWeekIndex,
      title: context.l10n.forkPlannerPickDay,
    );
    if (day != null && mounted) _show(day);
  }

  int get _minuteNow {
    final now = ref.read(clockProvider)().toLocal();
    return now.hour * 60 + now.minute;
  }

  /// The minute at which [length] is free next on [day], within the working
  /// hours still to come; null where there is none.
  int? _freeOn(PlannerDay day, Duration length, {int? until}) {
    final settings = _settings;
    final opens = settings.dayStart.hour * 60 + settings.dayStart.minute;
    final closes = settings.dayEnd.hour * 60 + settings.dayEnd.minute;
    final today = _today;
    if (day.day.isBefore(today)) return null;
    return day.freeFrom(
      day.day == today ? math.max(opens, _minuteNow) : opens,
      minutes: length.inMinutes,
      until: until ?? closes,
      step: settings.slot.inMinutes,
    );
  }

  /// A new task at the next free time of the first day shown, or at the
  /// start of the working hours.
  void addTask() {
    final settings = _settings;
    final day = _days.first;
    final minute =
        _freeOn(day, settings.defaultDuration, until: 24 * 60) ??
        settings.dayStart.hour * 60 + settings.dayStart.minute;
    _addAt(momentAt(day.day, minute));
  }

  void _addAt(DateTime start) => unawaited(
    showNewTaskSheet(context, projectId: widget.projectId, plannedAt: start),
  );

  /// What the day plan shows: the first day and the tasks without a time,
  /// what matters most first.
  DayPlan _dayPlan() {
    final settings = _settings;
    final now = ref.read(clockProvider)();
    final day = PlannerDay.of(widget.tasks, _firstDay);
    final opens = settings.dayStart.hour * 60 + settings.dayStart.minute;
    final closes = settings.dayEnd.hour * 60 + settings.dayEnd.minute;
    final open = [
      for (final task in widget.tasks)
        if (!task.done &&
            taskChangeable(task, widget.projectsById) &&
            switch (TaskPlan.of(task)) {
              null => true,
              final plan => plan.isAllDay || plan.isMissed(now),
            })
          task,
    ];
    return DayPlan(
      day: day.day,
      planned: Duration(minutes: day.planned.inMinutes),
      hours: Duration(minutes: math.max(0, closes - opens)),
      tasks: [
        for (final group in groupByImportance(open, now))
          for (final task in group.tasks)
            (
              task: task,
              length: _lengthOf(task),
              gap: _freeOn(day, _lengthOf(task)),
            ),
      ],
    );
  }

  void _showDayPlan(bool open) {
    setState(() => _dayPlanOpen = open);
    widget.onDayPlan?.call(open);
  }

  Widget _dayPlanPanel() => DayPlanPanel(
    plan: _dayPlan(),
    namesDay: widget.dayCount > 1,
    projectsById: widget.projectsById,
    onPlanAt: (task, minute) => unawaited(
      _plan(
        task,
        slotAt(
          momentAt(_firstDay, minute),
          _lengthOf(task),
          keptDuration: task.duration,
        ),
      ),
    ),
    onPickTime: (task) => unawaited(_pickTime(task, _firstDay)),
    onHeld: (task) =>
        _hold(_Held(task: task, length: _lengthOf(task), grabbedAt: 0)),
    onLetGo: _letGo,
    onClose: () => _showDayPlan(false),
  );

  Duration _lengthOf(Task task) =>
      plannedLength(task, fallback: _settings.defaultDuration);

  Future<void> _plan(Task task, TaskSchedule to) async {
    final l10n = context.l10n;
    final text = planChangedText(
      l10n,
      to,
      now: ref.read(clockProvider)(),
      formatter: MomentFormatter.of(context, ref.read(displaySettingsProvider)),
    );
    final undo = await savePlan(context, ref, task, to);
    if (undo == null || !mounted) return;
    final planned = plannedAs(task, to);
    showPlanSaved(
      context,
      text,
      onUndo: undo,
      onMoveDeadline: planEndsAfterDeadline(planned)
          ? () => unawaited(_moveDeadline(task, planned, text))
          : null,
    );
  }

  /// Moves the deadline of [planned] to the end of its plan; Undo brings back
  /// the task as it was [before] the plan.
  Future<void> _moveDeadline(Task before, Task planned, String text) async {
    if (!mounted) return;
    final undo = await savePlan(
      context,
      ref,
      planned,
      taskScheduleOf(planned),
      due: deadlineForPlan(planned),
      before: before,
    );
    if (undo != null && mounted) showPlanSaved(context, text, onUndo: undo);
  }

  Future<void> _pickTime(Task task, DateTime day) async {
    final plan = TaskPlan.of(task);
    final length = _lengthOf(task);
    final settings = _settings;
    final free = _freeOn(PlannerDay.of(widget.tasks, day), length);
    final initial = plan != null && !plan.isAllDay
        ? TimeOfDay.fromDateTime(plan.start.toLocal())
        : free != null
        ? TimeOfDay(hour: free ~/ 60, minute: free % 60)
        : TimeOfDay(
            hour: settings.dayStart.hour,
            minute: settings.dayStart.minute,
          );
    final time = await pickTimeOfDay(
      context,
      initial: initial,
      display: ref.read(displaySettingsProvider),
      title: context.l10n.forkPlanPickTime,
    );
    if (time == null || !mounted) return;
    await _plan(
      task,
      slotAt(
        momentAt(day, time.hour * 60 + time.minute),
        length,
        keptDuration: task.duration,
      ),
    );
  }

  /// What can be done with [task] on [day] besides dragging it, and the plan
  /// each step leads to where that is one tap away.
  Map<_PlanAction, TaskSchedule?> _actionsFor(Task task, DateTime day) {
    final plan = TaskPlan.of(task);
    final step = _settings.slot;
    TaskSchedule slot(DateTime start, Duration length) =>
        slotAt(start, length, keptDuration: task.duration);
    final timed = plan != null && !plan.isAllDay;
    final length = timed ? plan.end.difference(plan.start) : Duration.zero;
    final start = plan?.start.toLocal();
    return {
      if (timed && start != null) ...{
        _PlanAction.earlier: slot(start.subtract(step), _lengthOf(task)),
        _PlanAction.later: slot(start.add(step), _lengthOf(task)),
        if (length > step) _PlanAction.shorter: slot(start, length - step),
        _PlanAction.longer: slot(start, _lengthOf(task) + step),
      },
      _PlanAction.pickTime: null,
      if (timed && start != null)
        _PlanAction.nextDay: slot(
          DateTime(
            start.year,
            start.month,
            start.day + 1,
            start.hour,
            start.minute,
          ),
          _lengthOf(task),
        ),
      if (plan != null) _PlanAction.remove: unplanned(task),
      _PlanAction.done: null,
    };
  }

  String _actionLabel(Task task, _PlanAction action) {
    final l10n = context.l10n;
    return switch (action) {
      _PlanAction.earlier => l10n.forkPlanEarlier,
      _PlanAction.later => l10n.forkPlanLater,
      _PlanAction.shorter => l10n.forkPlanShorter,
      _PlanAction.longer => l10n.forkPlanLonger,
      _PlanAction.pickTime => l10n.forkPlanPickTime,
      _PlanAction.nextDay => l10n.forkPlanNextDay,
      _PlanAction.remove => l10n.forkPlanRemove,
      _PlanAction.done => task.done ? l10n.taskMarkNotDone : l10n.taskMarkDone,
    };
  }

  void _run(Task task, DateTime day, _PlanAction action, TaskSchedule? to) {
    switch (action) {
      case _PlanAction.pickTime:
        unawaited(_pickTime(task, day));
      case _PlanAction.done:
        unawaited(setTaskDone(task, done: !task.done));
      case _:
        unawaited(_plan(task, to!));
    }
  }

  Future<void> _offerActions(Task task, DateTime day) async {
    final actions = _actionsFor(task, day);
    final now = ref.read(clockProvider)();
    final formatter = MomentFormatter.of(
      context,
      ref.read(displaySettingsProvider),
    );
    final action = await showOptionSheet<_PlanAction>(
      context,
      title: task.title,
      options: [
        for (final MapEntry(key: action, value: to) in actions.entries)
          SheetOption(
            value: action,
            label: _actionLabel(task, action),
            subtitle: to == null || action == _PlanAction.remove
                ? null
                : planChangedText(
                    context.l10n,
                    to,
                    now: now,
                    formatter: formatter,
                  ),
          ),
      ],
    );
    if (action != null && mounted) _run(task, day, action, actions[action]);
  }

  void _hold(_Held held) => setState(() => _held = held);

  void _moved(Offset pointer) {
    final held = _held;
    if (held == null) return;
    held
      ..from ??= pointer
      ..pointer = pointer;
    if ((pointer - held.from!).distance > kTouchSlop) held.moved = true;
    _follow();
  }

  /// Where the held task would go, and the scrolling near the ends of the
  /// grid; again after each scroll step, as the hours move under a finger
  /// that holds still.
  void _follow() {
    final held = _held;
    final pointer = held?.pointer;
    final view = _viewKey.currentContext?.findRenderObject();
    final days = _daysKey.currentContext?.findRenderObject();
    if (!mounted ||
        held == null ||
        pointer == null ||
        !held.moved ||
        view is! RenderBox ||
        days is! RenderBox) {
      return;
    }
    ({int day, int start, int end})? target;
    if ((view.localToGlobal(Offset.zero) & view.size).contains(pointer)) {
      _edgeScroller.followController(_scroll!, pointer);
      final local = days.globalToLocal(pointer);
      final step = _settings.slot.inMinutes;
      final minute = _metrics.minuteAt(local.dy);
      if (held.resizes case (:final plan, :final day)?) {
        final from = plan.start
            .difference(momentAt(_days[day].day, 0))
            .inMinutes;
        final least = math.max(from, 0) + step;
        target = (
          day: day,
          start: math.max(from, 0),
          end: math.max(least, snapMinute(minute + held.grabbedAt, step)),
        );
      } else {
        final count = _days.length;
        var column = (local.dx / days.size.width * count).floor();
        if (Directionality.of(context) == TextDirection.rtl) {
          column = count - 1 - column;
        }
        final length = held.length.inMinutes;
        // Some of it stays on the day.
        final earliest = held.beganBefore ? math.min(0, step - length) : 0;
        final start = (((minute - held.grabbedAt) / step).round() * step).clamp(
          earliest,
          24 * 60 - step,
        );
        target = (
          day: column.clamp(0, count - 1),
          start: start,
          end: start + length,
        );
      }
    } else {
      _edgeScroller.stop();
    }
    if (target != held.target) setState(() => held.target = target);
  }

  /// The finger left the days, where a held task goes nowhere.
  void _left() {
    _edgeScroller.stop();
    final held = _held;
    if (held?.target != null) setState(() => held!.target = null);
  }

  void _dropped() {
    final held = _held;
    final target = held?.target;
    if (held == null || !held.moved || target == null) return;
    final day = _days[target.day].day;
    final start = held.resizes?.plan.start ?? momentAt(day, target.start);
    _letGo();
    unawaited(
      _plan(
        held.task,
        slotAt(
          start,
          held.resizes == null
              ? held.length
              : momentAt(day, target.end).difference(start),
          keptDuration: held.task.duration,
        ),
      ),
    );
  }

  void _letGo() {
    _edgeScroller.stop();
    if (mounted && _held != null) setState(() => _held = null);
  }

  Widget _draggable({
    required Task task,
    required DateTime day,
    required _Held Function(Offset grab, Size size) hold,
    required Widget child,
  }) {
    if (!taskChangeable(task, widget.projectsById)) return child;
    var grab = Offset.zero;
    var size = Size.zero;
    return LongPressDraggable<Task>(
      data: task,
      maxSimultaneousDrags: 1,
      // A block in the day shows where the task goes instead.
      feedback: const SizedBox.shrink(),
      dragAnchorStrategy: (draggable, context, position) {
        final box = context.findRenderObject()! as RenderBox;
        grab = box.globalToLocal(position);
        size = box.size;
        return Offset.zero;
      },
      onDragStarted: () => _hold(hold(grab, size)),
      onDragEnd: (_) {
        // Null once it was dropped.
        final held = _held;
        _letGo();
        if (held != null && !held.moved) unawaited(_offerActions(task, day));
      },
      child: child,
    );
  }

  Map<CustomSemanticsAction, VoidCallback> _semanticActions(
    Task task,
    DateTime day,
  ) => {
    if (taskChangeable(task, widget.projectsById))
      for (final MapEntry(key: action, value: to) in _actionsFor(
        task,
        day,
      ).entries)
        CustomSemanticsAction(label: _actionLabel(task, action)): () =>
            _run(task, day, action, to),
  };

  Widget _tappable({
    required Task task,
    required DateTime day,
    required String label,
    required Widget child,
  }) {
    final l10n = context.l10n;
    final project = widget.projectsById[task.projectId];
    return Semantics(
      container: true,
      button: true,
      label: [
        label,
        // Tells a task of several days apart in each of them.
        if (_days.length > 1)
          intl.DateFormat.MMMEd(l10n.localeName).format(day),
        ?project?.displayTitle(l10n),
        if (task.done) l10n.taskMarkedDone,
      ].join(', '),
      onTap: () => openTaskDetail(context, task: task),
      customSemanticsActions: _semanticActions(task, day),
      excludeSemantics: true,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          child,
          Positioned.fill(
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => openTaskDetail(context, task: task),
                onSecondaryTap: taskChangeable(task, widget.projectsById)
                    ? () => unawaited(_offerActions(task, day))
                    : null,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _slot(PlannerSlot slot, int dayIndex, MomentFormatter formatter) {
    final task = slot.task;
    final day = _days[dayIndex].day;
    final times = context.l10n.forkPlannerTimes(
      formatter.timeOfDay(slot.plan.start),
      formatter.timeOfDay(slot.plan.end),
    );
    final changeable = taskChangeable(task, widget.projectsById);
    // By its lower edge, unless the task goes on the next day.
    double edgeOf(Size size) => math.min(20, size.height * 0.4);
    return _draggable(
      task: task,
      day: day,
      hold: (grab, size) {
        final fromStart =
            _days[dayIndex].day.difference(slot.plan.start).inMinutes +
            slot.top +
            _metrics.minutesFor(grab.dy);
        return !slot.endsAfter && grab.dy > size.height - edgeOf(size)
            ? _Held(
                task: task,
                length: _lengthOf(task),
                grabbedAt: slot.end - slot.top - _metrics.minutesFor(grab.dy),
                resizes: (plan: slot.plan, day: dayIndex),
              )
            : _Held(
                task: task,
                length: _lengthOf(task),
                grabbedAt: fromStart,
                beganBefore: slot.startsBefore,
              );
      },
      child: _tappable(
        task: task,
        day: day,
        label: context.l10n.forkPlannerSlot(
          task.title,
          formatter.timeOfDay(slot.plan.start),
          formatter.timeOfDay(slot.plan.end),
        ),
        child: PlannerTile(
          task: task,
          times: times,
          projectHexColor: widget.projectsById[task.projectId]?.hexColor,
          faded: _held?.task.id == task.id && (_held?.moved ?? false),
          grip: changeable && !slot.endsAfter,
        ),
      ),
    );
  }

  Widget _ghost(_Held held, ({int day, int start, int end}) target) {
    final day = _days[target.day].day;
    final formatter = MomentFormatter.of(
      context,
      ref.read(displaySettingsProvider),
    );
    return IgnorePointer(
      child: ExcludeSemantics(
        child: PlannerTile(
          task: held.task,
          times: context.l10n.forkPlannerTimes(
            formatter.timeOfDay(momentAt(day, target.start)),
            formatter.timeOfDay(momentAt(day, target.end)),
          ),
          projectHexColor: widget.projectsById[held.task.projectId]?.hexColor,
          ghost: true,
        ),
      ),
    );
  }

  /// What is due and what takes the whole day, the deadlines on top.
  List<Widget> _entries(
    PlannerDay day,
    DateTime now,
    MomentFormatter formatter,
  ) {
    final l10n = context.l10n;
    Widget entry(
      Task task, {
      required String label,
      required IconData icon,
      String? time,
      bool urgent = false,
    }) => _draggable(
      task: task,
      day: day.day,
      hold: (_, _) => _Held(task: task, length: _lengthOf(task), grabbedAt: 0),
      child: _tappable(
        task: task,
        day: day.day,
        label: label,
        child: PlannerDayEntry(
          task: task,
          icon: icon,
          time: time,
          urgent: urgent,
        ),
      ),
    );
    Widget deadline(Task task) {
      final due = task.dueDate!.toLocal();
      final time = task.isDueAllDay ? null : formatter.timeOfDay(due);
      return entry(
        task,
        label: time == null
            ? l10n.forkPlannerDue(task.title)
            : l10n.forkPlannerDueAt(task.title, time),
        icon: Icons.event,
        time: time,
        urgent: task.isOverdue(now),
      );
    }

    return [
      for (final task in day.deadlines) deadline(task),
      for (final task in day.allDay)
        entry(
          task,
          label: l10n.forkPlannerAllDay(task.title),
          icon: Icons.schedule,
        ),
    ];
  }

  Widget _toolbar(DateTime now) {
    final l10n = context.l10n;
    final material = MaterialLocalizations.of(context);
    final first = _days.first.day;
    final last = _days.last.day;
    final title = first == last
        ? intl.DateFormat.MMMEd(l10n.localeName).format(first)
        : '${material.formatShortMonthDay(first)} – '
              '${material.formatShortMonthDay(last)}';
    final spoken = first == last
        ? intl.DateFormat.MMMMEEEEd(l10n.localeName).format(first)
        : '${intl.DateFormat.MMMMd(l10n.localeName).format(first)} – '
              '${intl.DateFormat.MMMMd(l10n.localeName).format(last)}';
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          IconButton(
            onPressed: () => _turn(-1),
            tooltip: l10n.forkPlannerBack(widget.dayCount),
            icon: const Icon(Icons.chevron_left),
          ),
          Expanded(
            child: Semantics(
              container: true,
              button: true,
              liveRegion: true,
              label: spoken,
              hint: l10n.forkPlannerPickDay,
              onTap: _pickDay,
              excludeSemantics: true,
              child: TextButton(
                onPressed: _pickDay,
                child: Text(title, textAlign: TextAlign.center),
              ),
            ),
          ),
          IconButton(
            onPressed: () => _turn(1),
            tooltip: l10n.forkPlannerForward(widget.dayCount),
            icon: const Icon(Icons.chevron_right),
          ),
          IconButton(
            onPressed: _showNow,
            tooltip: l10n.forkPlannerToday,
            icon: const Icon(Icons.today),
          ),
          IconButton(
            onPressed: () => _showDayPlan(!_dayPlanOpen),
            tooltip: l10n.forkDayPlan,
            isSelected: _dayPlanOpen,
            icon: const Icon(Icons.playlist_add_check),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n;
    final now = ref.watch(clockTickProvider);
    final settings = ref.watch(plannerSettingsProvider);
    final workDays = ref.watch(
      userSettingsProvider.select((stored) => stored.value?.workDays),
    );
    final formatter = MomentFormatter.watch(context, ref);
    final metrics = _metrics = PlannerMetrics.of(settings);
    final today = DateUtils.dateOnly(now.toLocal());
    final first = _pickedDay ?? today;
    final tasks = withLeavingTasks(widget.tasks);
    final days = _days = [
      for (var index = 0; index < widget.dayCount; index++)
        PlannerDay.of(
          tasks,
          DateUtils.addDaysToDate(first, index),
          minMinutes: metrics.leastMinutes,
        ),
    ];
    final entries = [for (final day in days) _entries(day, now, formatter)];
    final held = _held;
    final dayEntries = entries.every((entries) => entries.isEmpty)
        ? null
        : Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(width: PlannerMetrics.gutter),
              for (final entries in entries)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: entries,
                  ),
                ),
            ],
          );
    final grid = PlannerGrid(
      daysKey: _daysKey,
      metrics: metrics,
      settings: settings,
      days: [
        for (final (index, day) in days.indexed)
          (
            label: l10n.forkPlannerGrid(
              intl.DateFormat.MMMMEEEEd(l10n.localeName).format(day.day),
            ),
            works: workDays == null || workDays & 1 << day.day.weekday % 7 != 0,
            now: day.day == today ? now.toLocal() : null,
            slots: [
              for (final slot in day.slots)
                PlannerGridSlot(
                  key: ValueKey(slot.task.id),
                  top: slot.top,
                  bottom: slot.bottom,
                  column: slot.column,
                  columns: slot.columns,
                  child: _slot(slot, index, formatter),
                ),
              if (held?.target case final target? when target.day == index)
                PlannerGridSlot(
                  key: const ValueKey('held'),
                  top: math.max(target.start, 0),
                  bottom: math.min(
                    math.max(
                      target.end,
                      math.max(target.start, 0) + metrics.leastMinutes,
                    ),
                    24 * 60,
                  ),
                  column: 0,
                  columns: 1,
                  child: _ghost(held!, target),
                ),
            ],
            onTapTime: widget.canAdd
                ? (minute) => _addAt(momentAt(day.day, minute))
                : null,
          ),
      ],
      hourLabel: (hour) => formatter.uses24HourFormat
          ? '${hour.toString().padLeft(2, '0')}:00'
          : intl.DateFormat.j(l10n.localeName)
                .format(DateTime(2000, 1, 1, hour)),
    );
    final header = [
      if (widget.header case final header?)
        ReadableWidth(maxWidth: ReadableWidth.list, child: header),
      _toolbar(now),
      if (days.length > 1)
        PlannerDayHeads(days: [for (final day in days) day.day], today: today),
    ];
    final board = LayoutBuilder(
      builder: (context, constraints) {
        // On a low screen everything scrolls, else the hours below the rest.
        final roomy = constraints.maxHeight >= 520;
        final plan = _dayPlanOpen ? _dayPlanPanel() : null;
        final beside = constraints.maxWidth >= 640;
        if (plan != null && !roomy && !beside) return plan;
        final scroll = _scroll ??= ScrollController(
          initialScrollOffset: roomy
              ? metrics.topOf(
                  first == today
                      ? _minuteNow - 60
                      : settings.dayStart.hour * 60 - 30,
                )
              : 0,
        );
        final hours = GestureDetector(
          // A swipe turns the page; the buttons do the same.
          onHorizontalDragEnd: (details) {
            final velocity = details.primaryVelocity ?? 0;
            if (velocity.abs() < 400) return;
            final ltr = Directionality.of(context) == TextDirection.ltr;
            _turn(velocity < 0 == ltr ? 1 : -1);
          },
          child: grid,
        );
        final padding = EdgeInsets.only(
          bottom: 88 + MediaQuery.paddingOf(context).bottom,
        );
        final Widget page;
        if (roomy) {
          page = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ...header,
              if (dayEntries != null)
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxHeight:
                        constraints.maxHeight * (plan == null ? 0.3 : 0.15),
                  ),
                  child: SingleChildScrollView(
                    primary: false,
                    child: dayEntries,
                  ),
                ),
              const Divider(height: 1),
              Expanded(
                child: SingleChildScrollView(
                  key: _viewKey,
                  controller: scroll,
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: padding,
                  child: hours,
                ),
              ),
            ],
          );
        } else {
          page = SingleChildScrollView(
            key: _viewKey,
            controller: scroll,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: padding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [...header, ?dayEntries, hours],
            ),
          );
        }
        if (plan == null) return page;
        return beside
            ? Row(
                children: [
                  Expanded(child: page),
                  const VerticalDivider(width: 1),
                  SizedBox(width: 300, child: plan),
                ],
              )
            : Column(
                children: [
                  Expanded(child: page),
                  Expanded(child: plan),
                ],
              );
      },
    );
    return DragTarget<Task>(
      onMove: (details) => _moved(details.offset),
      onLeave: (_) => _left(),
      onAcceptWithDetails: (_) => _dropped(),
      builder: (context, _, _) => board,
    );
  }
}
