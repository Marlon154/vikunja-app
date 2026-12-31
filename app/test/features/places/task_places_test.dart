import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/vikunja_logic.dart';
import 'package:vikunja_mobile/core/links/map_opener.dart';
import 'package:vikunja_mobile/core/repositories/place_repository_providers.dart';
import 'package:vikunja_mobile/features/home/presentation/home_shell.dart';
import 'package:vikunja_mobile/features/places/presentation/place_picker.dart';
import 'package:vikunja_mobile/features/places/presentation/place_sheet.dart';
import 'package:vikunja_mobile/features/tasks/presentation/task_detail_sheet.dart';

import '../../helpers/network_failures.dart';
import '../../helpers/place_fakes.dart';
import '../../helpers/sample_data.dart';
import '../../helpers/server_connections.dart';
import '../teams/organise_harness.dart';

void main() {
  const point = Coordinates(49.44009, 7.74913);
  const market = TaskPlace(id: 1, title: 'Market');
  const theirs = TaskPlace(id: 9, title: 'Their cellar');
  late OrganiseHarness harness;
  late FakePlaceRepository places;
  late FakeMapOpener maps;

  setUp(() {
    harness = OrganiseHarness();
    harness.data.projects.all = [
      sampleProject(id: 1, title: 'Home'),
      sampleProject(
        id: 2,
        title: 'Shared',
      ).copyWith(maxPermission: Permission.read),
    ];
    places = FakePlaceRepository(
      places: [
        Place(
          id: 1,
          title: 'Market',
          spots: [spotAt(point, address: 'Main street 1')],
        ),
        Place(id: 2, title: 'Office'),
      ],
    );
    maps = FakeMapOpener();
  });

  Future<void> open(
    WidgetTester tester,
    Task task, {
    ServerConnection? connection,
  }) async {
    harness.data.tasks.all = [task];
    await harness.pump(
      tester,
      size: const Size(400, 1600),
      connection: connection ?? forkServer(),
      overrides: [
        if (connection == null)
          placeRepositoryProvider.overrideWithValue(places),
        mapOpenerProvider.overrideWithValue(maps),
      ],
    );
    unawaited(
      showTaskDetail(tester.element(find.byType(HomeShell)), task: task),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Finder inSheet(Type sheet, Finder matching) =>
      find.descendant(of: find.byType(sheet), matching: matching);

  bool? ticked(WidgetTester tester, String title) => tester
      .widget<CheckboxListTile>(
        inSheet(PlacePicker, find.widgetWithText(CheckboxListTile, title)),
      )
      .value;

  testWidgets("a task's place opens in the map app", (tester) async {
    await open(
      tester,
      sampleTask(id: 1, title: 'Milk', places: const [market]),
    );
    await tap(tester, find.widgetWithText(ActionChip, 'Market'));
    await tap(tester, inSheet(PlaceSheet, find.text('Main street 1')));
    expect(maps.opened, [(point, 'Market')]);

    maps.opens = false;
    await tap(tester, inSheet(PlaceSheet, find.text('Main street 1')));
    expect(
      find.text('No app on this device could show the map.'),
      findsOneWidget,
    );
  });

  testWidgets("someone else's place, and one without a location, say so", (
    tester,
  ) async {
    for (final (place, note) in [
      (theirs, 'Only the person this place belongs to can see where it is.'),
      (
        const TaskPlace(id: 2, title: 'Office'),
        'This place has no location yet.',
      ),
    ]) {
      await open(tester, sampleTask(id: 1, title: 'Milk', places: [place]));
      await tap(tester, find.widgetWithText(ActionChip, place.title));
      expect(find.text(note), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('places are ticked and sent on Done', (tester) async {
    await open(
      tester,
      sampleTask(id: 1, title: 'Milk', places: const [market, theirs]),
    );
    await tap(tester, find.byTooltip('Change places'));
    expect(ticked(tester, 'Market'), isTrue);
    expect(ticked(tester, 'Their cellar'), isTrue);
    expect(ticked(tester, 'Office'), isFalse);

    await tap(tester, inSheet(PlacePicker, find.text('Their cellar')));
    await tap(tester, inSheet(PlacePicker, find.text('Office')));
    expect(places.calls, ['refresh']);
    await tap(tester, inSheet(PlacePicker, find.text('Done')));

    expect(places.calls, ['refresh', 'detach 1 9', 'attach 1 2']);
    expect(find.byType(PlacePicker), findsNothing);
  });

  testWidgets('a new place is created by its name and ticked', (tester) async {
    await open(tester, sampleTask(id: 1, title: 'Milk'));
    await tap(tester, find.text('Place'));
    await tester.enterText(
      inSheet(PlacePicker, find.byType(TextField)),
      'market',
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Create “'), findsNothing);
    await tester.enterText(
      inSheet(PlacePicker, find.byType(TextField)),
      'Bakery',
    );
    await tester.pumpAndSettle();
    await tap(tester, find.text('Create “Bakery”'));
    expect(ticked(tester, 'Bakery'), isTrue);
    await tap(tester, inSheet(PlacePicker, find.text('Done')));

    expect(places.calls, ['refresh', 'create Bakery', 'attach 1 3']);
  });

  testWidgets('what fails keeps the sheet, and only the rest is sent again', (
    tester,
  ) async {
    await open(
      tester,
      sampleTask(id: 1, title: 'Milk', places: const [theirs]),
    );
    await tap(tester, find.byTooltip('Change places'));
    await tap(tester, inSheet(PlacePicker, find.text('Their cellar')));
    await tap(tester, inSheet(PlacePicker, find.text('Market')));
    places.failures['attach'] = offline;
    await tap(tester, inSheet(PlacePicker, find.text('Done')));

    expect(
      find.text('Places can only be changed while you are online.'),
      findsOneWidget,
    );
    places.failures['attach'] = const Forbidden();
    await tap(tester, inSheet(PlacePicker, find.text('Done')));
    expect(
      find.text('You are not allowed to change the places of this task.'),
      findsOneWidget,
    );
    places.failures.clear();
    await tap(tester, inSheet(PlacePicker, find.text('Done')));

    expect(places.calls, [
      'refresh',
      'detach 1 9',
      'attach 1 1',
      'attach 1 1',
      'attach 1 1',
    ]);
    expect(find.byType(PlacePicker), findsNothing);
  });

  testWidgets('a task that may only be read shows its places, unchangeable', (
    tester,
  ) async {
    await open(
      tester,
      sampleTask(id: 1, title: 'Milk', projectId: 2, places: const [market]),
    );

    expect(find.widgetWithText(ActionChip, 'Market'), findsOneWidget);
    expect(find.byTooltip('Change places'), findsNothing);
  });

  testWidgets('a task the server does not have yet gets no place', (
    tester,
  ) async {
    await open(tester, sampleTask(id: -1, title: 'Milk'));

    expect(find.byType(TaskDetailSheet), findsOneWidget);
    expect(find.text('Place'), findsNothing);
  });

  testWidgets('another server offers no places', (tester) async {
    await open(
      tester,
      sampleTask(id: 1, title: 'Milk'),
      connection: fullServer291(),
    );

    expect(find.byType(TaskDetailSheet), findsOneWidget);
    expect(find.text('Place'), findsNothing);
  });
}
