import 'package:flutter/gestures.dart' show kLongPressTimeout;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_mobile/app/router/app_router.dart';
import 'package:vikunja_mobile/core/repositories/list_preferences.dart';
import 'package:vikunja_mobile/features/planner/presentation/planner_tiles.dart';

import '../../helpers/pump_app.dart';
import '../../helpers/sample_data.dart';
import '../../helpers/server_connections.dart';
import '../../helpers/sync_fakes.dart';

/// The planner as one of a project's views.
void main() {
  /// A Wednesday.
  final now = DateTime(2026, 12, 16, 10);
  late SyncFakes data;
  final listView = sampleListView(id: 11, projectId: 1);
  const planner = ProjectView(
    id: 15,
    projectId: 1,
    title: 'Planner',
    kind: ProjectViewKind.planner,
    position: 500,
    filter: ViewFilter(filter: 'done = false'),
  );

  Task planned(
    int id,
    String title,
    int hour, {
    int projectId = 1,
    int day = 16,
    bool done = false,
  }) => sampleTask(
    id: id,
    title: title,
    projectId: projectId,
    start: DateTime(2026, 12, day, hour),
    end: DateTime(2026, 12, day, hour + 1),
    done: done,
  );

  setUp(() {
    data = SyncFakes(now: now);
    data.projects.all = [
      sampleProject(id: 1, title: 'Work', views: [listView, planner]),
      sampleProject(id: 2, title: 'Home'),
    ];
    data.tasks.all = [
      planned(1, 'Review', 10),
      planned(2, 'Dentist', 11, projectId: 2),
      planned(3, 'Sent', 9, done: true),
      planned(4, 'Call', 10, day: 17),
      sampleTask(id: 5, title: 'Someday'),
    ];
  });

  Future<void> pumpView(WidgetTester tester) async {
    usePhoneSurface(tester, logicalSize: const Size(400, 900));
    await pumpSignedInApp(
      tester,
      sync: data,
      now: now,
      connection: forkServer(),
    );
    containerOf(tester)
        .read(appRouterProvider)
        .go(AppRoutes.project(1, viewId: planner.id));
    await tester.pumpAndSettle();
  }

  List<String> tiles(WidgetTester tester) => [
    for (final tile in tester.widgetList<PlannerTile>(find.byType(PlannerTile)))
      tile.task.title,
  ];

  testWidgets("shows only the project's tasks, done ones if the account shows "
      'them in the planner', (tester) async {
    await pumpView(tester);
    expect(find.text('Planner'), findsOne);
    expect(tiles(tester), ['Review']);

    data.shared.settings = const UserSettings(
      planner: PlannerSettings(showDone: true),
    );
    await tester.pumpAndSettle();
    expect(tiles(tester), unorderedEquals(['Review', 'Sent']));
  });

  testWidgets('three days are kept for the view', (tester) async {
    await pumpView(tester);
    await tester.tap(find.text(en.forkUpcomingThreeDays));
    await tester.pumpAndSettle();

    expect(tiles(tester), unorderedEquals(['Review', 'Call']));
    expect(
      data.listPreferences.views['view:${planner.id}'],
      const ViewPreferences(plannerDays: 3),
    );
  });

  testWidgets('a held task moves', (tester) async {
    await pumpView(tester);
    final gesture = await tester.startGesture(
      tester.getCenter(find.byType(PlannerTile)),
    );
    await tester.pump(kLongPressTimeout + const Duration(milliseconds: 50));
    await gesture.moveBy(const Offset(0, 96));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();

    final (id, changes) = data.tasks.updates.single;
    expect(id, 1);
    expect(
      changes.startDate,
      DateChange.set(DateTime(2026, 12, 16, 11).toUtc()),
    );
  });

  testWidgets('a new task goes into the project at the next free time', (
    tester,
  ) async {
    await pumpView(tester);
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Lunch');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, en.newTaskAdd));
    await tester.pumpAndSettle();

    final created = data.tasks.creates.single;
    expect(created.projectId, 1);
    expect(created.startDate, DateTime(2026, 12, 16, 11).toUtc());
  });

  testWidgets('two planners of a project do not share their day', (
    tester,
  ) async {
    data.projects.all = [
      sampleProject(
        id: 1,
        title: 'Work',
        views: [
          listView,
          planner,
          const ProjectView(
            id: 16,
            projectId: 1,
            title: 'Focus time',
            kind: ProjectViewKind.planner,
            position: 600,
            filter: ViewFilter(filter: 'done = false'),
          ),
        ],
      ),
    ];
    await pumpView(tester);
    await tester.tap(find.byTooltip(en.forkPlannerForward(1)));
    await tester.tap(find.byTooltip(en.forkDayPlan));
    await tester.pumpAndSettle();
    expect(tiles(tester), ['Call']);

    await tester.tap(find.text('Focus time'));
    await tester.pumpAndSettle();
    expect(tiles(tester), ['Review']);
    expect(find.byType(FloatingActionButton), findsOne);
  });

  testWidgets("the day plan offers the project's tasks without a time and "
      'takes the place of the button', (tester) async {
    await pumpView(tester);
    await tester.tap(find.byTooltip(en.forkDayPlan));
    await tester.pumpAndSettle();
    expect(find.text('Someday'), findsOne);
    expect(find.byType(FloatingActionButton), findsNothing);

    // Another view has its button again, and so has the planner after it.
    await tester.tap(find.text(listView.title));
    await tester.pumpAndSettle();
    expect(find.byType(FloatingActionButton), findsOne);
    await tester.tap(find.text('Planner'));
    await tester.pumpAndSettle();
    expect(find.byType(FloatingActionButton), findsOne);
  });
}
