import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_mobile/features/tasks/presentation/task_detail_sheet.dart';
import 'package:vikunja_mobile/features/tasks/presentation/task_row.dart';

import '../../helpers/pump_app.dart';
import '../../helpers/sample_data.dart';
import '../../helpers/sync_fakes.dart';

/// Tasks that wait for another one in the Overview, and the one to go on
/// with once that is done.
void main() {
  final now = DateTime(2026, 10, 10, 12);
  late SyncFakes data;

  final paint = sampleTask(id: 1, title: 'Buy paint');
  final brush = sampleTask(id: 2, title: 'Buy brush');

  Task fence({List<Task> waitsFor = const []}) => sampleTask(
    id: 3,
    title: 'Paint fence',
    due: DateTime(2026, 10, 10, 13),
    relatedTasks: {TaskRelationKind.blocked: waitsFor},
  );

  Task buying(Task task) => task.copyWith(
    dueDate: DateTime(2026, 10, 10, 18).toUtc(),
    relatedTasks: {
      TaskRelationKind.blocking: [sampleTask(id: 3, title: 'Paint fence')],
    },
  );

  setUp(() {
    data = SyncFakes(now: now);
    data.projects.all = [sampleProject(id: 1, title: 'Work')];
  });

  Future<void> pumpOverview(WidgetTester tester) async {
    usePhoneSurface(tester, logicalSize: const Size(360, 1200));
    await pumpSignedInApp(tester, sync: data, now: now);
  }

  Future<void> markDone(WidgetTester tester, String title) async {
    await tester.tap(
      find.descendant(
        of: find.widgetWithText(TaskRow, title),
        matching: find.byType(Checkbox),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  testWidgets('a waiting task is last in its section and names the first it '
      'waits for', (tester) async {
    data.tasks.all = [
      fence(waitsFor: [paint, brush]),
      buying(paint),
      buying(brush),
    ];
    await pumpOverview(tester);

    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top('Paint fence'), greaterThan(top('Buy paint')));
    expect(top('Paint fence'), greaterThan(top('Buy brush')));
    expect(find.text(en.forkWaitsForMore('Buy paint', 1)), findsOneWidget);
  });

  testWidgets('a done offers the task that waited for it, which a tap opens', (
    tester,
  ) async {
    data.tasks.all = [
      fence(waitsFor: [paint]),
      buying(paint),
    ];
    await pumpOverview(tester);
    await markDone(tester, 'Buy paint');

    expect(find.text(en.taskMarkedDone), findsOneWidget);
    expect(find.text(en.undo), findsOneWidget);
    await tester.tap(find.text(en.forkNextTask('Paint fence')));
    await tester.pumpAndSettle();

    expect(find.byType(TaskDetailSheet), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(TaskDetailSheet),
        matching: find.text('Paint fence'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('a task that still waits for another is not offered', (
    tester,
  ) async {
    data.tasks.all = [
      fence(waitsFor: [paint, brush]),
      buying(paint),
      buying(brush),
    ];
    await pumpOverview(tester);
    await markDone(tester, 'Buy paint');

    expect(find.text(en.taskMarkedDone), findsOneWidget);
    expect(find.text(en.forkNextTask('Paint fence')), findsNothing);
    await tester.pumpAndSettle(const Duration(seconds: 4));
  });
}
