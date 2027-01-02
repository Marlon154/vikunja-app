import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter/semantics.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_mobile/core/auth/auth_providers.dart';
import 'package:vikunja_mobile/core/repositories/list_preferences.dart';
import 'package:vikunja_mobile/features/planner/application/planner_providers.dart';
import 'package:vikunja_mobile/features/planner/presentation/planner_board.dart';
import 'package:vikunja_mobile/features/planner/presentation/planner_tiles.dart';
import 'package:vikunja_mobile/features/tasks/presentation/create/new_task_sheet.dart';
import 'package:vikunja_mobile/features/tasks/presentation/task_detail_sheet.dart';

import '../../helpers/auth_fakes.dart';
import '../../helpers/pump_app.dart';
import '../../helpers/sample_data.dart';
import '../../helpers/server_connections.dart';
import '../../helpers/sync_fakes.dart';

/// A day of Upcoming on the hour grid.
void main() {
  /// A Wednesday.
  final now = DateTime(2026, 12, 16, 10);
  late SyncFakes data;

  DateTime at(int hour, [int minute = 0, int day = 16]) =>
      DateTime(2026, 12, day, hour, minute);

  final report = sampleTask(
    id: 1,
    title: 'Write report',
    start: at(9),
    end: at(10, 30),
  );
  final review = sampleTask(id: 2, title: 'Review', start: at(10), end: at(11));
  final tomorrow = sampleTask(
    id: 3,
    title: 'Dentist',
    start: at(8, 0, 17),
    end: at(9, 0, 17),
  );
  final due = sampleTask(id: 4, title: 'Pay the bill', due: at(18));

  setUp(() {
    data = SyncFakes(now: now);
    data.projects.all = [
      sampleProject(id: 1, title: 'Work'),
      sampleProject(
        id: 2,
        title: 'Shared',
      ).copyWith(maxPermission: Permission.read),
    ];
    data.listPreferences.upcoming = const UpcomingPreferences(layout: .day);
    data.tasks.all = [report, review, tomorrow, due];
  });

  Future<void> pumpPlanner(
    WidgetTester tester, {
    Size size = const Size(400, 900),
    bool durations = true,
  }) async {
    usePhoneSurface(tester, logicalSize: size);
    await pumpSignedInApp(
      tester,
      sync: data,
      now: now,
      connection: durations ? forkServer() : null,
    );
    await openTab(tester, en.tabUpcoming);
  }

  Finder tile(String title) => find.byWidgetPredicate(
    (widget) => widget is PlannerTile && widget.task.title == title,
  );

  /// The distance a time of [minutes] takes on the grid.
  double height(int minutes) => minutes / 60 * 96;

  Future<TestGesture> hold(WidgetTester tester, Offset point) async {
    final gesture = await tester.startGesture(point);
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
    return gesture;
  }

  Future<void> drag(WidgetTester tester, Offset from, Offset by) async {
    final gesture = await hold(tester, from);
    await gesture.moveBy(by / 2);
    await tester.pump();
    await gesture.moveBy(by / 2);
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
  }

  DateTime? dateOf(DateChange? change) => switch (change) {
    SetDate(:final value) => value.toLocal(),
    _ => null,
  };

  (int, DateTime?, DateTime?, Duration?) update(int index) {
    final (id, changes) = data.tasks.updates[index];
    return (
      id,
      dateOf(changes.startDate),
      dateOf(changes.endDate),
      changes.duration,
    );
  }

  testWidgets('shows the tasks at their times, side by side where they '
      'overlap, and what is due above', (tester) async {
    await pumpPlanner(tester);

    expect(find.byType(PlannerBoard), findsOneWidget);
    expect(tile('Dentist'), findsNothing);
    final first = tester.getRect(tile('Write report'));
    final second = tester.getRect(tile('Review'));
    expect(first.height, height(90));
    expect(second.top - first.top, height(60));
    expect(first.right, second.left);
    expect(first.width, second.width);
    expect(find.text('9:00 AM – 10:30 AM'), findsOneWidget);
    expect(find.textContaining('Pay the bill'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Pay the bill, due at 6:00 PM, Work'),
      findsOneWidget,
    );
  });

  testWidgets('turns the days with the buttons, a swipe and Today', (
    tester,
  ) async {
    await pumpPlanner(tester);

    await tester.tap(find.byTooltip(en.forkPlannerForward(1)));
    await tester.pumpAndSettle();
    expect(tile('Dentist'), findsOneWidget);
    expect(tile('Review'), findsNothing);

    await tester.tap(find.byTooltip(en.forkPlannerToday));
    await tester.pumpAndSettle();
    expect(tile('Review'), findsOneWidget);

    await tester.fling(tile('Review'), const Offset(-300, 0), 1200);
    await tester.pumpAndSettle();
    expect(tile('Dentist'), findsOneWidget);
  });

  testWidgets('three days show side by side, the choice is stored', (
    tester,
  ) async {
    await pumpPlanner(tester);

    await tester.tap(find.text(en.forkUpcomingThreeDays));
    await tester.pumpAndSettle();

    expect(data.listPreferences.upcoming.layout, UpcomingLayout.threeDays);
    expect(tile('Dentist'), findsOneWidget);
    expect(tile('Review'), findsOneWidget);

    await tester.tap(find.text(en.forkUpcomingList));
    await tester.pumpAndSettle();
    expect(find.byType(PlannerBoard), findsNothing);
  });

  testWidgets('a held task moves to another time in steps, its deadline '
      'untouched, and Undo takes it back', (tester) async {
    await pumpPlanner(tester);

    await drag(tester, tester.getCenter(tile('Review')), Offset(0, height(95)));

    expect(update(0), (2, at(11, 30), at(12, 30), const Duration(hours: 1)));
    expect(data.tasks.updates[0].$2.dueDate, isNull);
    expect(find.text(en.forkPlanChanged('11:30 AM', '12:30 PM')), findsOne);

    await tester.tap(find.text(en.undo));
    await tester.pumpAndSettle();
    expect(update(1), (2, at(10), at(11), Duration.zero));
  });

  testWidgets('a plan that ends after the deadline says so and moves it too, '
      'Undo brings back both', (tester) async {
    data.tasks.all = [review.copyWith(dueDate: at(11).toUtc())];
    await pumpPlanner(tester);

    await drag(tester, tester.getCenter(tile('Review')), Offset(0, height(95)));

    expect(update(0), (2, at(11, 30), at(12, 30), const Duration(hours: 1)));
    final planned = en.forkPlanChanged('11:30 AM', '12:30 PM');
    expect(find.text(en.forkPlanAfterDeadline(planned)), findsOne);

    await tester.tap(find.text(en.forkPlanMoveDeadline));
    await tester.pumpAndSettle();
    expect(dateOf(data.tasks.updates[1].$2.dueDate), at(12, 30));
    expect(update(1), (2, null, null, null));
    expect(find.text(planned), findsOne);

    await tester.tap(find.text(en.undo));
    await tester.pumpAndSettle();
    expect(dateOf(data.tasks.updates[2].$2.dueDate), at(11));
    expect(update(2), (2, at(10), at(11), Duration.zero));
  });

  testWidgets('a task over midnight moves by its part on the second day', (
    tester,
  ) async {
    data.tasks.all = [
      sampleTask(id: 9, title: 'Move', start: at(22, 0, 15), end: at(12)),
    ];
    await pumpPlanner(tester);

    await drag(
      tester,
      Offset(
        tester.getCenter(tile('Move')).dx,
        tester.getRect(tile('Move')).bottom - height(60),
      ),
      Offset(0, height(60)),
    );

    expect(update(0), (9, at(23, 0, 15), at(13), const Duration(hours: 14)));
  });

  testWidgets('a task that both lists have for a moment shows once, as open', (
    tester,
  ) async {
    usePhoneSurface(tester, logicalSize: const Size(400, 900));
    await pumpSignedInApp(
      tester,
      sync: data,
      now: now,
      connection: forkServer(),
      overrides: [
        donePlannedTasksProvider.overrideWith(
          (ref) => Stream.value([review.copyWith(done: true)]),
        ),
      ],
    );
    await openTab(tester, en.tabUpcoming);

    expect(tile('Review'), findsOneWidget);
    expect(tester.widget<PlannerTile>(tile('Review')).task.done, isFalse);
  });

  testWidgets('without durations on the server only the times are sent', (
    tester,
  ) async {
    await pumpPlanner(tester, durations: false);

    await drag(tester, tester.getCenter(tile('Review')), Offset(0, height(60)));

    expect(update(0), (2, at(11), at(12), null));
  });

  testWidgets('the lower edge changes the length', (tester) async {
    await pumpPlanner(tester);

    await drag(
      tester,
      tester.getRect(tile('Review')).bottomCenter - const Offset(0, 5),
      Offset(0, height(60)),
    );

    // The start stays, so it is not written.
    final (id, changes) = data.tasks.updates.single;
    expect(id, 2);
    expect(changes.startDate, isNull);
    expect(dateOf(changes.endDate), at(12));
    expect(changes.duration, const Duration(hours: 2));
  });

  testWidgets('a task drops into another of three days', (tester) async {
    data.listPreferences.upcoming = const UpcomingPreferences(
      layout: .threeDays,
    );
    await pumpPlanner(tester);

    await drag(tester, tester.getCenter(tile('Review')), const Offset(230, 0));

    expect(update(0), (
      2,
      at(10, 0, 18),
      at(11, 0, 18),
      const Duration(hours: 1),
    ));
  });

  testWidgets('held and let go, a task offers the same as buttons', (
    tester,
  ) async {
    await pumpPlanner(tester, size: const Size(400, 1400));

    final gesture = await hold(tester, tester.getCenter(tile('Review')));
    await gesture.up();
    await tester.pumpAndSettle();
    for (final label in [
      en.forkPlanEarlier,
      en.forkPlanLater,
      en.forkPlanShorter,
      en.forkPlanLonger,
      en.forkPlanPickTime,
      en.forkPlanNextDay,
      en.forkPlanRemove,
      en.taskMarkDone,
    ]) {
      expect(find.text(label), findsOne, reason: label);
    }
    await tester.tap(find.text(en.forkPlanNextDay));
    await tester.pumpAndSettle();

    expect(update(0), (
      2,
      at(10, 0, 17),
      at(11, 0, 17),
      const Duration(hours: 1),
    ));
  });

  testWidgets('a screen reader has every change as an action', (tester) async {
    await pumpPlanner(tester);

    final node = tester.getSemantics(
      find.bySemanticsLabel('Review, 10:00 AM to 11:00 AM, Work'),
    );
    final labels = [
      for (final id in node.getSemanticsData().customSemanticsActionIds!)
        CustomSemanticsAction.getAction(id)!.label,
    ];
    expect(
      labels,
      containsAll([en.forkPlanEarlier, en.forkPlanLonger, en.forkPlanRemove]),
    );
    tester.semantics.customAction(
      find.semantics.byLabel('Review, 10:00 AM to 11:00 AM, Work'),
      CustomSemanticsAction(label: en.forkPlanRemove),
    );
    await tester.pumpAndSettle();
    final (id, changes) = data.tasks.updates.single;
    expect(id, 2);
    expect(changes.startDate, const DateChange.clear());
    expect(changes.endDate, const DateChange.clear());
    expect(find.text(en.forkPlanRemoved), findsOne);
  });

  testWidgets('a task of a read-only project opens but does not move', (
    tester,
  ) async {
    data.tasks.all = [review.copyWith(projectId: 2)];
    await pumpPlanner(tester, durations: false);

    await drag(tester, tester.getCenter(tile('Review')), Offset(0, height(60)));
    expect(data.tasks.updates, isEmpty);

    await tester.tap(tile('Review'));
    await tester.pumpAndSettle();
    expect(find.byType(TaskDetailSheet), findsOne);
  });

  testWidgets('a tap on empty time adds a task there', (tester) async {
    await pumpPlanner(tester);

    // 11:40, in the step from 11:30.
    await tester.tapAt(
      tester.getRect(tile('Review')).bottomCenter + Offset(0, height(40)),
    );
    await tester.pumpAndSettle();
    expect(find.byType(NewTaskSheet), findsOne);
    expect(find.text(en.forkPlanChanged('11:30 AM', '12:30 PM')), findsOne);

    await tester.enterText(find.byType(TextField).first, 'Lunch');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, en.newTaskAdd));
    await tester.pumpAndSettle();

    final created = data.tasks.creates.single;
    expect(created.title, 'Lunch');
    expect(created.startDate?.toLocal(), at(11, 30));
    expect(created.endDate?.toLocal(), at(12, 30));
    expect(created.dueDate, isNull);
  });

  testWidgets('what is left of tasks added only in part goes after the ones '
      'added', (tester) async {
    await pumpPlanner(tester);
    await tester.tapAt(
      tester.getRect(tile('Review')).bottomCenter + Offset(0, height(40)),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Lunch\nCall\nWalk');
    await tester.pumpAndSettle();
    data.tasks.beforeWrite = () async {
      if (data.tasks.creates.length == 2) throw StateError('disk full');
    };

    await tester.tap(find.widgetWithText(FilledButton, en.newTaskAddMany(3)));
    await tester.pumpAndSettle();
    data.tasks.beforeWrite = null;
    await tester.tap(find.widgetWithText(FilledButton, en.newTaskAddMany(2)));
    await tester.pumpAndSettle();

    expect(
      [
        for (final task in data.tasks.all)
          if (task.id < 0) (task.title, task.startDate?.toLocal()),
      ],
      [('Lunch', at(11, 30)), ('Call', at(12, 30)), ('Walk', at(13, 30))],
    );
  });

  testWidgets('the button for a new task takes the next free time', (
    tester,
  ) async {
    await pumpPlanner(tester);

    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    expect(find.text(en.forkPlanChanged('11:00 AM', '12:00 PM')), findsOne);

    // Taken off, the task has no plan.
    await tester.ensureVisible(find.byTooltip(en.forkPlanRemove));
    await tester.tap(find.byTooltip(en.forkPlanRemove));
    await tester.enterText(find.byType(TextField).first, 'Lunch');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, en.newTaskAdd));
    await tester.pumpAndSettle();
    expect(data.tasks.creates.single.startDate, isNull);
    expect(data.tasks.creates.single.endDate, isNull);
  });

  testWidgets('done tasks stay in their day only when the account shows them '
      'there', (tester) async {
    data.tasks.all = [review.copyWith(done: true)];
    await pumpPlanner(tester);
    expect(tile('Review'), findsNothing);

    data.shared.settings = const UserSettings(
      planner: PlannerSettings(showDone: true),
    );
    await tester.pumpAndSettle();
    expect(tile('Review'), findsOne);
  });

  group('Day plan', () {
    final someday = sampleTask(
      id: 7,
      title: 'Someday',
    ).copyWith(duration: const Duration(hours: 2));
    final urgent = sampleTask(
      id: 8,
      title: 'Fix the server',
      priority: TaskPriority.doNow,
    );

    setUp(() => data.tasks.all = [report, review, someday, urgent]);

    Future<void> open(WidgetTester tester) async {
      await tester.tap(find.byTooltip(en.forkDayPlan));
      await tester.pumpAndSettle();
    }

    testWidgets('lists the tasks without a time by what matters most, and '
        'plans one into the next free gap', (tester) async {
      await pumpPlanner(tester);
      await open(tester);

      expect(find.text(en.forkDayPlanOf('2 h', '10 h')), findsOne);
      expect(
        tester.getTopLeft(find.text('Fix the server')).dy,
        lessThan(tester.getTopLeft(find.text('Someday')).dy),
      );

      await tester.tap(find.widgetWithText(FilledButton, '11:00 AM').last);
      await tester.pumpAndSettle();
      expect(update(0), (7, at(11), at(13), null));
      // The sheet goes on with the rest of the day.
      expect(find.text(en.forkDayPlanOf('4 h', '10 h')), findsOne);
      expect(find.widgetWithText(FilledButton, '1:00 PM'), findsOne);
      expect(find.widgetWithText(FilledButton, '11:00 AM'), findsNothing);
    });

    testWidgets('a held task drops into the day above', (tester) async {
      await pumpPlanner(tester);
      await open(tester);

      // On the start of the step, a little into it.
      final target =
          tester.getRect(tile('Review')).bottomCenter + Offset(0, height(5));
      await drag(
        tester,
        tester.getCenter(find.text('Someday')),
        target - tester.getCenter(find.text('Someday')),
      );

      expect(update(0), (7, at(11), at(13), null));
      expect(find.text(en.forkDayPlan), findsOne);
    });

    testWidgets('let go over the list, a held task goes nowhere', (
      tester,
    ) async {
      await pumpPlanner(tester);
      await open(tester);

      await drag(
        tester,
        tester.getCenter(find.text('Fix the server')),
        const Offset(0, 40),
      );

      expect(data.tasks.updates, isEmpty);
    });

    testWidgets('does not outlive the account it was opened in', (
      tester,
    ) async {
      final auth = AuthFakes();
      final bob = await auth.seedAccount(
        forkServer(),
        tokens: issueTokens(
          issuedAt: DateTime.now().toUtc(),
          userId: 8,
          username: 'bob',
        ),
        activate: false,
      );
      data.accounts[bob.id] = AccountDataFakes(now: now)
        ..projects.all = [sampleProject(id: 7, title: 'Bob project')]
        ..listPreferences.upcoming = const UpcomingPreferences(layout: .day);
      usePhoneSurface(tester, logicalSize: const Size(400, 900));
      await pumpSignedInApp(
        tester,
        sync: data,
        auth: auth,
        now: now,
        connection: forkServer(),
      );
      await openTab(tester, en.tabUpcoming);
      await open(tester);
      expect(find.byType(FloatingActionButton), findsNothing);

      await containerOf(tester).read(accountRegistryProvider).setActive(bob.id);
      await tester.pumpAndSettle();
      await openTab(tester, en.tabUpcoming);

      expect(find.byType(PlannerBoard), findsOne);
      expect(find.text(en.forkDayPlan), findsNothing);
      expect(find.byType(FloatingActionButton), findsOne);
    });

    testWidgets('closes with its button', (tester) async {
      await pumpPlanner(tester);
      await open(tester);

      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();

      expect(find.text(en.forkDayPlan), findsNothing);
      expect(tile('Review'), findsOne);
    });

    testWidgets('says when everything has a time', (tester) async {
      data.tasks.all = [report, review];
      await pumpPlanner(tester);
      await open(tester);
      expect(find.text(en.forkDayPlanEmptyTitle), findsOne);
    });
  });
}
