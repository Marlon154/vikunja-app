import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_mobile/core/repositories/list_preferences.dart';
import 'package:vikunja_mobile/features/common/presentation/list_section_header.dart';
import 'package:vikunja_mobile/features/tasks/presentation/task_row.dart';

import '../../helpers/pump_app.dart';
import '../../helpers/sample_data.dart';
import '../../helpers/sync_fakes.dart';

/// Focus, the Overview by what matters most now.
void main() {
  /// A Wednesday.
  final now = DateTime(2026, 12, 16, 10);
  late SyncFakes data;

  final overdue = sampleTask(
    id: 1,
    title: 'Pay the bill',
    due: DateTime(2026, 12, 13, 9),
  );
  final planned = sampleTask(id: 2, title: 'Write report').copyWith(
    startDate: DateTime(2026, 12, 16, 14).toUtc(),
    duration: const Duration(hours: 2),
  );
  final now5 = sampleTask(
    id: 3,
    title: 'Fix the server',
    priority: TaskPriority.doNow,
  );
  final soon = sampleTask(
    id: 4,
    title: 'Call mum',
    due: DateTime(2026, 12, 18, 9),
  );
  final someday = sampleTask(id: 5, title: 'Someday');
  final waiting = sampleTask(
    id: 6,
    title: 'Paint fence',
    due: DateTime(2026, 12, 16, 12),
    relatedTasks: {
      TaskRelationKind.blocked: [someday],
    },
  );

  setUp(() {
    data = SyncFakes(now: now);
    data.projects.all = [sampleProject(id: 1, title: 'Work')];
    data.listPreferences.overviewOrder = OverviewOrder.focus;
    data.tasks.all = [someday, soon, waiting, planned, overdue, now5];
  });

  Future<void> pumpOverview(WidgetTester tester) async {
    usePhoneSurface(tester, logicalSize: const Size(360, 1800));
    await pumpSignedInApp(tester, sync: data, now: now);
  }

  List<String> sectionTitles(WidgetTester tester) => [
    for (final header in tester.widgetList<ListSectionHeader>(
      find.byType(ListSectionHeader),
    ))
      header.title,
  ];

  List<int> rows(WidgetTester tester) => [
    for (final row in tester.widgetList<TaskRow>(find.byType(TaskRow)))
      row.task.id,
  ];

  Finder inRow(Task task, String text) => find.descendant(
    of: find.widgetWithText(TaskRow, task.title),
    matching: find.text(text),
  );

  testWidgets('lists the tasks by what matters most, and each row says why', (
    tester,
  ) async {
    await pumpOverview(tester);

    expect(sectionTitles(tester), [
      en.forkFocusNow,
      en.forkFocusSoon,
      en.sectionLater,
      en.forkFocusWaiting,
    ]);
    expect(rows(tester), [3, 1, 2, 4, 5, 6]);
    expect(inRow(now5, en.priorityDoNow), findsOneWidget);
    expect(inRow(overdue, '3 days ago'), findsOneWidget);
    expect(inRow(planned, en.forkPlanned('2:00 PM')), findsOneWidget);
    expect(inRow(soon, 'in 2 days'), findsOneWidget);
  });

  testWidgets('the order by date is one tap away and stays picked', (
    tester,
  ) async {
    await pumpOverview(tester);

    await tester.tap(find.text(en.forkOverviewByDate));
    await tester.pumpAndSettle();

    expect(data.listPreferences.saves, ['overviewOrder']);
    expect(data.listPreferences.overviewOrder, OverviewOrder.date);
    expect(sectionTitles(tester), [
      en.sectionOverdue,
      en.sectionToday,
      en.sectionNextSevenDays,
      en.forkSectionNoDate,
    ]);

    await tester.tap(find.text(en.forkOverviewFocus));
    await tester.pumpAndSettle();
    expect(sectionTitles(tester).first, en.forkFocusNow);
  });

  testWidgets('a task done here stays where it was while its undo is '
      'offered', (tester) async {
    await pumpOverview(tester);

    await tester.tap(
      find.descendant(
        of: find.widgetWithText(TaskRow, overdue.title),
        matching: find.byType(Checkbox),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(rows(tester), [3, 1, 2, 4, 5, 6]);
  });

  group('the work left today', () {
    testWidgets('fits into the working hours', (tester) async {
      await pumpOverview(tester);
      expect(
        find.text(en.forkWorkLeftFits('2 h', '6 h', '6:00 PM')),
        findsOneWidget,
      );
    });

    testWidgets('is more than the working hours', (tester) async {
      data.shared.settings = const UserSettings(
        planner: PlannerSettings(dayEnd: ClockTime(11, 30)),
      );
      await pumpOverview(tester);
      expect(
        find.text(en.forkWorkLeftOver('2 h', '30 min', '11:30 AM')),
        findsOneWidget,
      );
    });

    testWidgets('is compared with nothing on a day off', (tester) async {
      data.shared.settings = const UserSettings(workDays: 1);
      await pumpOverview(tester);
      expect(find.text(en.forkWorkLeft('2 h')), findsOneWidget);
    });

    testWidgets('says nothing while no task has a duration', (tester) async {
      data.tasks.all = [overdue];
      await pumpOverview(tester);
      expect(find.textContaining('of work'), findsNothing);
    });
  });
}
