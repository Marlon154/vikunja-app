import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_mobile/app/router/app_router.dart';
import 'package:vikunja_mobile/core/repositories/list_preferences.dart';
import 'package:vikunja_mobile/core/sync/sync_status.dart';
import 'package:vikunja_mobile/features/common/presentation/choice_bar.dart';
import 'package:vikunja_mobile/features/tasks/presentation/task_detail_sheet.dart';
import 'package:vikunja_mobile/features/time_tracking/presentation/timer_button.dart';

import '../../helpers/network_failures.dart';
import '../../helpers/pump_app.dart';
import '../../helpers/sample_data.dart';
import '../../helpers/server_connections.dart';
import '../../helpers/sync_fakes.dart';

void main() {
  final now = DateTime.utc(2027, 1, 2, 9, 42, 30);
  late SyncFakes data;

  setUp(() {
    data = SyncFakes(now: now);
    data.projects.all = [
      sampleProject(id: 1, title: 'Work'),
      sampleProject(id: 2, title: 'Home'),
    ];
    data.tasks.all = [
      sampleTask(id: 3, title: 'Write report'),
      sampleTask(id: 4, title: 'Finished', done: true),
      sampleTask(id: -5, title: 'Not sent yet'),
    ];
    data.timers.startsAt = DateTime.utc(2027, 1, 2, 9);
  });

  Future<void> pumpApp(
    WidgetTester tester, {
    ServerConnection? connection,
    Size size = const Size(400, 1600),
  }) {
    usePhoneSurface(tester, logicalSize: size);
    return pumpSignedInApp(
      tester,
      sync: data,
      now: now,
      connection: connection,
    );
  }

  Future<void> syncAgain(WidgetTester tester) async {
    data.engine.emit(
      SyncIdle(lastSyncedAt: now.add(const Duration(minutes: 1))),
    );
    await tester.pumpAndSettle();
  }

  List<String> timers(WidgetTester tester) => [
    for (final button in tester.widgetList<TimerButton>(
      find.byType(TimerButton),
    ))
      button.label,
  ];

  Future<void> openDetail(WidgetTester tester, int id) async {
    final context = containerOf(tester)
        .read(appRouterProvider)
        .routerDelegate
        .navigatorKey
        .currentContext!;
    unawaited(showTaskDetail(context, task: data.tasks.find(id)!));
    await tester.pumpAndSettle();
  }

  Finder timerInDetail() => find.descendant(
    of: find.byType(TaskDetailSheet),
    matching: find.byType(TimerButton),
  );

  group('on the Overview', () {
    testWidgets('a tap starts a quick timer, a second one stops it', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await pumpApp(tester);
      expect(timers(tester), [en.forkTimerCode, en.forkTimerRead]);

      await tester.tap(find.text('Code'));
      await tester.pumpAndSettle();
      expect(data.timers.calls.last, 'start task null project null Code');
      expect(find.text('Code · 42 min'), findsOne);
      expect(
        find.bySemanticsLabel(en.forkTimerStop('Code · 42 min')),
        findsOne,
      );

      await tester.tap(find.text('Code · 42 min'));
      await tester.pumpAndSettle();
      expect(data.timers.calls.last, 'stop');
      expect(find.bySemanticsLabel(en.forkTimerStart('Code')), findsOne);
      semantics.dispose();
    });

    testWidgets("shows the user's own, without those of a project that is "
        'not there', (tester) async {
      data.shared.settings = const UserSettings(
        quickTimers: [
          QuickTimer('Mail'),
          QuickTimer('Support', projectId: 2),
          QuickTimer('Gone', projectId: 9),
        ],
      );
      await pumpApp(tester);
      expect(timers(tester), ['Mail', 'Support']);

      await tester.tap(find.text('Support'));
      await tester.pumpAndSettle();
      expect(data.timers.calls.last, 'start task null project 2 Support');
    });

    testWidgets('an emptied list shows no button, but a timer that runs', (
      tester,
    ) async {
      data.shared.settings = const UserSettings(quickTimers: []);
      await pumpApp(tester);
      expect(timers(tester), isEmpty);

      data.timers.entry = TimeEntry(
        id: 1,
        start: DateTime.utc(2027, 1, 2, 8),
        taskId: 3,
        taskTitle: 'Write report',
      );
      await syncAgain(tester);
      await tester.pumpAndSettle();
      expect(timers(tester), ['Write report']);
    });

    for (final (how, size, inOneRow) in [
      ('held sideways, in one row with', const Size(740, 360), true),
      ('held upright, above', const Size(360, 740), false),
    ]) {
      testWidgets('on a phone $how the choice of the order', (tester) async {
        await pumpApp(tester, size: size);

        final timer = tester.getRect(find.byType(TimerButton).first);
        final order = tester.getRect(find.byType(ChoiceBar<OverviewOrder>));
        if (inOneRow) {
          expect(timer.center.dy, order.center.dy);
          expect(timer.left, greaterThan(order.right));
        } else {
          expect(timer.bottom, lessThan(order.top));
        }
      });
    }

    for (final (what, failure, message) in [
      ('without a connection', offline, en.forkTimerNeedsConnection),
      (
        'whose answer is lost',
        const NetworkFailure(NetworkProblem.timeout),
        en.forkTimerUnconfirmed,
      ),
      ('the server refuses', const Forbidden(), en.forkTimerFailed),
    ]) {
      testWidgets('a tap $what says so and shows no timer', (tester) async {
        final semantics = tester.ensureSemantics();
        await pumpApp(tester);
        data.timers.failure = failure;

        await tester.tap(find.text('Code'));
        await tester.pumpAndSettle();
        expect(find.text(message), findsOne);
        expect(find.bySemanticsLabel(en.forkTimerStart('Code')), findsOne);
        semantics.dispose();
      });
    }

    testWidgets('a server without time tracking shows none and is not asked', (
      tester,
    ) async {
      await pumpApp(tester, connection: forkServer());
      expect(timers(tester), isEmpty);
      expect(data.timers.calls, isEmpty);
    });
  });

  testWidgets("a project's menu opens its timers, which book on it", (
    tester,
  ) async {
    await pumpApp(tester);
    containerOf(tester).read(appRouterProvider).go(AppRoutes.project(1));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(en.moreActions).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(en.forkTimers));
    await tester.pumpAndSettle();
    expect(find.text(en.forkTimersOnProject('Work')), findsOne);

    await tester.tap(find.text('Read').last);
    await tester.pumpAndSettle();
    expect(data.timers.calls.last, 'start task null project 1 Read');
  });

  group("a task's page", () {
    testWidgets('starts and stops its timer', (tester) async {
      await pumpApp(tester);
      await openDetail(tester, 3);

      await tester.tap(timerInDetail());
      await tester.pumpAndSettle();
      expect(data.timers.calls.last, 'start task 3 project null');
      await tester.tap(timerInDetail());
      await tester.pumpAndSettle();
      expect(data.timers.calls.last, 'stop');
    });

    testWidgets('offers none for a done task, unless it runs, and none for a '
        'task the server does not have', (tester) async {
      await pumpApp(tester);
      await openDetail(tester, 4);
      expect(timerInDetail(), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await openDetail(tester, -5);
      expect(timerInDetail(), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();

      data.timers.entry = TimeEntry(id: 1, start: now, taskId: 4);
      await syncAgain(tester);
      await tester.pumpAndSettle();
      await openDetail(tester, 4);
      expect(timerInDetail(), findsOne);
    });
  });
}
