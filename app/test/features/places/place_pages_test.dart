import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/vikunja_logic.dart';
import 'package:vikunja_mobile/app/router/app_router.dart';
import 'package:vikunja_mobile/core/links/map_opener.dart';
import 'package:vikunja_mobile/core/platform/device_position.dart';
import 'package:vikunja_mobile/core/repositories/place_repository_providers.dart';
import 'package:vikunja_mobile/features/common/presentation/data_failure_card.dart';
import 'package:vikunja_mobile/features/places/presentation/nearby_page.dart';
import 'package:vikunja_mobile/features/places/presentation/place_form_page.dart';
import 'package:vikunja_mobile/features/places/presentation/places_page.dart';

import '../../helpers/network_failures.dart';
import '../../helpers/place_fakes.dart';
import '../../helpers/pump_app.dart';
import '../../helpers/sample_data.dart';
import '../../helpers/server_connections.dart';
import '../teams/organise_harness.dart';

const home = Coordinates(49.44009, 7.74913);

void main() {
  late OrganiseHarness harness;
  late FakePlaceRepository places;
  late FakePositionSource position;
  late FakeMapOpener maps;

  setUp(() {
    harness = OrganiseHarness();
    places = FakePlaceRepository(
      places: [
        Place(
          id: 1,
          title: 'Market',
          spots: [
            spotAt(north(home, 120), address: 'Main street 1'),
            spotAt(north(home, 9000), address: 'Mill lane 3', radius: 500),
          ],
        ),
        Place(id: 2, title: 'Office', spots: [spotAt(north(home, 5000))]),
        Place(id: 3, title: 'Somewhere'),
      ],
    );
    position = FakePositionSource(position: (point: home, accuracy: 10));
    maps = FakeMapOpener();
  });

  Future<void> pump(
    WidgetTester tester,
    String? location, {
    bool locates = true,
    bool searches = false,
    ServerConnection? connection,
  }) => harness.pump(
    tester,
    location: location,
    connection: connection ?? forkServer(placeSearch: searches),
    overrides: [
      if (connection == null) placeRepositoryProvider.overrideWithValue(places),
      positionSourceProvider.overrideWithValue(locates ? position : null),
      mapOpenerProvider.overrideWithValue(maps),
    ],
  );

  Finder rowOf(String title) =>
      find.ancestor(of: find.text(title), matching: find.byType(ListTile));

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Finder field(String label) => find.widgetWithText(TextField, label);

  group('the list', () {
    testWidgets('is on the Account tab only where the server has places', (
      tester,
    ) async {
      await pump(tester, null);
      await tester.tap(find.text('Account'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Places'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tap(tester, find.text('Places'));

      expect(find.byType(PlacesPage), findsOneWidget);
    });

    testWidgets('is left out on another server', (tester) async {
      await pump(tester, null, connection: fullServer291());
      await tester.tap(find.text('Account'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('Teams'),
        200,
        scrollable: find.byType(Scrollable).first,
      );

      expect(find.text('Places'), findsNothing);
    });

    testWidgets('shows each place with where it is', (tester) async {
      await pump(tester, AppRoutes.places);

      expect(places.calls, ['refresh']);
      expect(
        find.descendant(
          of: rowOf('Market'),
          matching: find.text('2 locations'),
        ),
        findsOneWidget,
      );
      // Without an address, its coordinates.
      expect(
        find.descendant(
          of: rowOf('Office'),
          matching: find.textContaining('7.74913'),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: rowOf('Somewhere'),
          matching: find.text('No location yet'),
        ),
        findsOneWidget,
      );
      expect(find.text('Near me'), findsOneWidget);
    });

    testWidgets('without a way to the position there is nothing near', (
      tester,
    ) async {
      await pump(tester, AppRoutes.places, locates: false);

      expect(find.text('Market'), findsOneWidget);
      expect(find.text('Near me'), findsNothing);
    });

    testWidgets('keeps what the device has when the server is away', (
      tester,
    ) async {
      places
        ..stored = [Place(id: 1, title: 'Market')]
        ..failures['refresh'] = offline;
      await pump(tester, AppRoutes.places);

      expect(find.text('Market'), findsOneWidget);
    });

    testWidgets('opens the first location in the map app', (tester) async {
      await pump(tester, AppRoutes.places);
      await tap(tester, find.byTooltip('Options for “Market”'));
      await tap(tester, find.text('Open in map app'));

      expect(maps.opened.single.$2, 'Market');
      expect(maps.opened.single.$1.distanceTo(home), closeTo(120, 1));

      maps.opens = false;
      await tap(tester, find.byTooltip('Options for “Market”'));
      await tap(tester, find.text('Open in map app'));
      expect(
        find.text('No app on this device could show the map.'),
        findsOneWidget,
      );
      await tap(tester, find.byTooltip('Options for “Somewhere”'));
      expect(find.text('Open in map app'), findsNothing);
    });

    testWidgets('deletes a place after asking, or says why not', (
      tester,
    ) async {
      await pump(tester, AppRoutes.places);
      places.failures['delete'] = offline;
      Future<void> delete() async {
        await tap(tester, find.byTooltip('Options for “Office”'));
        await tap(tester, find.text('Delete place'));
        expect(find.text('Delete “Office”?'), findsOneWidget);
        await tap(tester, find.text('Delete place').last);
      }

      await delete();
      expect(
        find.text('Places can only be changed while you are online.'),
        findsOneWidget,
      );
      expect(find.text('Office'), findsOneWidget);

      places.failures.clear();
      await delete();
      expect(find.text('Place deleted'), findsOneWidget);
      expect(find.text('Office'), findsNothing);
    });

    testWidgets('empty, it says what places are for', (tester) async {
      places.places = [];
      await pump(tester, AppRoutes.places);

      expect(find.text('No places yet'), findsOneWidget);
      await tap(tester, find.text('New place'));
      expect(find.byType(PlaceFormPage), findsOneWidget);
    });
  });

  group('the form', () {
    testWidgets('creates a place at the current position', (tester) async {
      await pump(tester, AppRoutes.placeNew);
      await tester.enterText(field('Name'), 'Bakery');
      await tap(tester, find.text('Add a location'));
      await tap(tester, find.text('Use my current position'));
      expect(find.text('49.44009, 7.74913'), findsOneWidget);
      await tester.enterText(field('Address'), ' Ring road 5 ');
      await tap(tester, find.text('Within 200 m'));
      await tap(tester, find.text('Within 1 km'));
      await tap(tester, find.text('Save'));

      expect(places.calls, contains('create Bakery'));
      expect(places.places.last.spots.single.address, 'Ring road 5');
      expect(places.places.last.spots.single.radius, 1000);
      expect(places.places.last.spots.single.latitude, home.latitude);
      expect(find.text('Place saved'), findsOneWidget);
      expect(find.byType(PlaceFormPage), findsNothing);
    });

    testWidgets('asks before it takes an inexact position, with a radius '
        'that has the user in it', (tester) async {
      position.position = (point: home, accuracy: 1830);
      await pump(tester, AppRoutes.placeNew);
      await tester.enterText(field('Name'), 'Bakery');
      await tap(tester, find.text('Add a location'));
      await tap(tester, find.text('Use my current position'));
      expect(find.textContaining('only known to within 1.8 km'), findsOne);
      expect(find.text('Open settings'), findsOne);

      await tap(tester, find.text('Use it anyway'));
      await tap(tester, find.text('Save'));
      expect(places.places.last.spots.single.radius, 1900);
    });

    testWidgets('says why there is no position', (tester) async {
      position.problem = PositionProblem.off;
      await pump(tester, AppRoutes.placeNew);
      await tap(tester, find.text('Add a location'));
      await tap(tester, find.text('Use my current position'));

      expect(
        find.text('Location is turned off on this phone.'),
        findsOneWidget,
      );
    });

    testWidgets('takes coordinates or a map link without a search', (
      tester,
    ) async {
      await pump(tester, AppRoutes.placeNew, locates: false);
      await tap(tester, find.text('Add a location'));
      expect(find.text('Use my current position'), findsNothing);
      expect(find.byTooltip('Search the address'), findsNothing);

      await tester.enterText(
        field('Coordinates or map link'),
        'https://www.openstreetmap.org/#map=18/49.5/7.5',
      );
      await tester.pumpAndSettle();
      await tap(tester, find.text('49.50000, 7.50000'));

      expect(find.text('Within 200 m'), findsOneWidget);
      expect(places.calls, isNot(contains(startsWith('search'))));
    });

    testWidgets('searches an address only when asked to', (tester) async {
      places.matches = [
        PlaceMatch(
          address: 'Ring road 5, Town',
          latitude: home.latitude,
          longitude: home.longitude,
        ),
      ];
      await pump(tester, AppRoutes.placeNew, searches: true);
      await tap(tester, find.text('Add a location'));
      final query = field('Address, coordinates or map link');
      await tester.enterText(query, 'Ring road 5');
      await tester.pumpAndSettle();
      expect(places.calls, isNot(contains(startsWith('search'))));

      await tap(tester, find.byTooltip('Search the address'));
      expect(places.calls.last, 'search Ring road 5');
      places.failures['search'] = const RateLimited();
      await tap(tester, find.byTooltip('Search the address'));
      expect(
        find.text('Too many searches right now. Try again in a few seconds.'),
        findsOneWidget,
      );
      places.failures.clear();
      await tap(tester, find.byTooltip('Search the address'));
      await tap(tester, find.text('Ring road 5, Town'));

      expect(field('Ring road 5, Town'), findsOneWidget);
    });

    testWidgets('changes a place, and keeps the edits a server refused', (
      tester,
    ) async {
      await pump(tester, AppRoutes.places);
      await tap(tester, find.text('Market'));
      expect(find.byType(PlaceFormPage), findsOneWidget);
      await tap(tester, find.byTooltip('Remove location').last);
      await tester.enterText(field('Name'), 'Supermarket');
      await tester.pumpAndSettle();
      places.failures['update'] = const NotFound(code: 21001);
      await tap(tester, find.text('Save'));
      expect(find.text('This place no longer exists.'), findsOneWidget);
      expect(field('Supermarket'), findsOneWidget);

      places.failures.clear();
      await tap(tester, find.text('Save'));
      expect(places.calls.last, 'update 1 Supermarket');
      final saved = places.places.singleWhere((place) => place.id == 1);
      expect(saved.spots.single.address, 'Main street 1');
      expect(find.text('Supermarket'), findsOneWidget);
    });

    testWidgets('opened first, it reads the places, or says why not', (
      tester,
    ) async {
      places.failures['refresh'] = offline;
      await pump(tester, AppRoutes.placeEdit(1));
      expect(find.byType(DataFailureCard), findsOneWidget);

      places.failures.clear();
      await tap(tester, find.text(en.retry));
      expect(field('Market'), findsOneWidget);
    });

    testWidgets('a place that is gone says so', (tester) async {
      await pump(tester, AppRoutes.placeEdit(77));

      expect(find.text('This place no longer exists.'), findsOneWidget);
    });

    testWidgets('asks before it drops changes', (tester) async {
      await pump(tester, AppRoutes.places);
      await tap(tester, find.text('Market'));
      await tester.enterText(field('Name'), 'Supermarket');
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.text('Your changes to this place are lost.'), findsOneWidget);
      expect(places.calls, ['refresh']);
    });
  });

  group('near me', () {
    setUp(
      () => harness.data.tasks.all = [
        sampleTask(
          id: 1,
          title: 'Milk',
          places: const [TaskPlace(id: 1, title: 'Market')],
        ),
        sampleTask(
          id: 2,
          title: 'Print',
          places: const [TaskPlace(id: 2, title: 'Office')],
        ),
        sampleTask(id: 3, title: 'Call'),
      ],
    );

    testWidgets('lists the tasks of the places the user is at', (tester) async {
      await pump(tester, AppRoutes.nearby);

      expect(position.requests, 1);
      expect(find.textContaining('Market · 120 m'), findsOneWidget);
      expect(find.text('Milk'), findsOneWidget);
      expect(find.text('Print'), findsNothing);
      expect(find.text('Call'), findsNothing);

      position.position = (point: north(home, 5000), accuracy: 10);
      await tap(tester, find.byIcon(Icons.refresh));
      expect(find.text('Milk'), findsNothing);
      expect(find.text('Print'), findsOneWidget);
    });

    testWidgets('says what happens to the position before the first ask', (
      tester,
    ) async {
      position.allowed = false;
      await pump(tester, AppRoutes.nearby);

      expect(position.requests, 0);
      expect(
        find.textContaining('It is not sent to your server or anyone else.'),
        findsOneWidget,
      );
      await tap(tester, find.text('Find my position'));
      expect(find.text('Milk'), findsOneWidget);
    });

    testWidgets('leads to the settings when the system no longer asks, and '
        'looks again on the way back', (tester) async {
      position
        ..allowed = false
        ..problem = PositionProblem.blocked;
      await pump(tester, AppRoutes.nearby);
      await tap(tester, find.text('Find my position'));
      expect(find.text('Open settings'), findsOneWidget);

      position
        ..allowed = true
        ..problem = null;
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();
      expect(find.text('Milk'), findsOneWidget);
    });

    testWidgets('a position in the middle of nowhere has nothing to do', (
      tester,
    ) async {
      position.position = (point: north(home, 90000), accuracy: 10);
      await pump(tester, AppRoutes.nearby);

      expect(find.byType(NearbyPage), findsOneWidget);
      expect(find.text('Nothing to do here'), findsOneWidget);
      expect(find.textContaining('only known to within'), findsNothing);

      position.position = (point: north(home, 90000), accuracy: 2000);
      await tap(tester, find.byIcon(Icons.refresh));
      expect(find.textContaining('only known to within 2 km'), findsOne);
      expect(find.text('Open settings'), findsOne);
    });

    testWidgets('says why there are no places, and reads them again', (
      tester,
    ) async {
      places.failures['refresh'] = offline;
      await pump(tester, AppRoutes.nearby);
      expect(find.byType(DataFailureCard), findsOne);
      expect(find.text('Milk'), findsNothing);

      places.failures.clear();
      await tap(tester, find.text('Try again'));
      expect(find.text('Milk'), findsOne);
    });

    testWidgets('shows that it looks for the position', (tester) async {
      final answer = Completer<void>();
      position.beforeAnswer = () => answer.future;
      await pump(tester, null);
      unawaited(
        containerOf(tester).read(appRouterProvider).push(AppRoutes.nearby),
      );
      for (var i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(find.bySemanticsLabel('Finding your position'), findsOneWidget);

      answer.complete();
      await tester.pumpAndSettle();
      expect(find.text('Milk'), findsOneWidget);
    });
  });
}
