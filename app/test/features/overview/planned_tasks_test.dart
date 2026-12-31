import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_mobile/features/tasks/presentation/task_row.dart';

import '../../helpers/pump_app.dart';
import '../../helpers/sample_data.dart';
import '../../helpers/sync_fakes.dart';

/// Tasks planned by their start and end in the Overview, and moved from it.
void main() {
  // A Saturday noon.
  final now = DateTime(2026, 10, 10, 12);
  DateTime oct(int day, [int hour = 0]) => DateTime(2026, 10, day, hour);
  late SyncFakes data;

  setUp(() {
    data = SyncFakes(now: now);
    data.projects.all = [sampleProject(id: 1, title: 'Work')];
    data.tasks.all = [
      sampleTask(
        id: 1,
        title: 'Planned and due',
        due: oct(16, 18),
        start: oct(10, 14),
        end: oct(10, 15),
      ),
      sampleTask(id: 2, title: 'Missed', start: oct(8, 9), end: oct(8, 10)),
      sampleTask(id: 3, title: 'Next week', start: oct(13), end: oct(14)),
      sampleTask(id: 4, title: 'Some day'),
    ];
  });

  Future<void> pumpOverview(WidgetTester tester) async {
    usePhoneSurface(tester, logicalSize: const Size(360, 1800));
    await pumpSignedInApp(tester, sync: data, now: now);
  }

  DateChange at(DateTime moment) => DateChange.set(moment.toUtc());

  Future<void> swipe(WidgetTester tester, String title) async {
    await tester.drag(
      find.widgetWithText(TaskRow, title),
      const Offset(-250, 0),
    );
    await tester.pumpAndSettle();
  }

  Future<void> choose(WidgetTester tester, String choice) async {
    await tester.tap(
      find.descendant(
        of: find.byType(BottomSheet),
        matching: find.text(choice),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('each task is once in the list, on the day it is planned for, '
      'and says so', (tester) async {
    await pumpOverview(tester);

    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(find.text(en.sectionOverdue), findsNothing);
    expect(find.byType(TaskRow), findsNWidgets(4));
    final order = [
      en.sectionToday,
      'Missed',
      'Planned and due',
      en.sectionNextSevenDays,
      'Next week',
      en.forkSectionNoDate,
      'Some day',
    ].map(top).toList();
    expect(order, [...order]..sort());
    expect(find.text('Planned Thu, not done'), findsOneWidget);
    expect(find.text('Planned Tue'), findsOneWidget);
    expect(find.textContaining('Planned 2:00'), findsOneWidget);
  });

  testWidgets('a swipe to Tomorrow moves the deadline and the plan by as many '
      'days; Undo puts both back', (tester) async {
    await pumpOverview(tester);

    await swipe(tester, 'Planned and due');
    expect(find.text(en.forkMoveTask), findsOneWidget);
    await choose(tester, en.shortcutTomorrow);

    expect(data.tasks.updates, [
      (
        1,
        TaskChanges(
          dueDate: at(oct(11, 18)),
          startDate: at(oct(5, 14)),
          endDate: at(oct(5, 15)),
        ),
      ),
    ]);

    await tester.tap(find.text(en.undo));
    await tester.pumpAndSettle();
    expect(data.tasks.updates.last, (
      1,
      TaskChanges(
        dueDate: at(oct(16, 18)),
        startDate: at(oct(10, 14)),
        endDate: at(oct(10, 15)),
      ),
    ));
  });

  testWidgets('a task with only a plan moves that and gets no deadline', (
    tester,
  ) async {
    await pumpOverview(tester);

    await swipe(tester, 'Missed');
    expect(find.text(en.taskEditClearDueDate), findsNothing);
    await choose(tester, en.shortcutToday);

    expect(data.tasks.updates, [
      (2, TaskChanges(startDate: at(oct(10, 9)), endDate: at(oct(10, 10)))),
    ]);
    expect(find.textContaining('Planned Oct'), findsOneWidget);
  });
}
