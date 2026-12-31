import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/vikunja_logic.dart';
import 'package:vikunja_mobile/app/l10n/l10n.dart';
import 'package:vikunja_mobile/app/router/app_router.dart';
import 'package:vikunja_mobile/core/platform/device_position.dart';
import 'package:vikunja_mobile/core/repositories/place_repository_providers.dart';
import 'package:vikunja_mobile/features/home/presentation/home_shell.dart';
import 'package:vikunja_mobile/features/places/presentation/place_picker.dart';
import 'package:vikunja_mobile/features/places/presentation/place_sheet.dart';
import 'package:vikunja_mobile/features/places/presentation/spot_picker.dart';

import '../features/teams/organise_harness.dart';
import '../helpers/place_fakes.dart';
import '../helpers/pump_app.dart';
import '../helpers/sample_data.dart';
import '../helpers/server_connections.dart';

// The fork's places at 200 % text in dark mode on a small phone, in English
// and German, as accessibility_smoke_organise_test.dart does for labels.
void main() {
  const smallPhone = Size(320, 640);
  const here = Coordinates(49.44009, 7.74913);
  const longTitle = 'The supermarket with the rather long name in the old town';
  final place = Place(
    id: 1,
    title: longTitle,
    spots: [
      spotAt(
        north(here, 120),
        address: 'An address that goes on and on, building 4, Old Town',
        radius: 2000,
      ),
      spotAt(north(here, 5000)),
    ],
  );
  final task = sampleTask(
    id: 1,
    title: 'Something to buy there that also has a long title',
    places: [
      place.reference,
      const TaskPlace(id: 9, title: 'Their cellar'),
    ],
  );

  for (final locale in const [Locale('en'), Locale('de')]) {
    late OrganiseHarness harness;
    late FakePlaceRepository places;
    late FakePositionSource position;
    final l10n = lookupAppLocalizations(locale);

    Future<void> pump(WidgetTester tester, String? location) async {
      useAccessibilityExtremes(tester);
      useLocale(tester, locale);
      harness = OrganiseHarness();
      harness.data.projects.all = [sampleProject(id: 1, title: 'Home')];
      harness.data.tasks.all = [task];
      places = FakePlaceRepository(places: [place]);
      position = FakePositionSource(position: (point: here, accuracy: 10));
      await harness.pump(
        tester,
        location: location,
        size: smallPhone,
        connection: forkServer(placeSearch: true),
        overrides: [
          placeRepositoryProvider.overrideWithValue(places),
          positionSourceProvider.overrideWithValue(position),
        ],
      );
    }

    Future<void> reach(WidgetTester tester, Finder finder) async {
      await tester.scrollUntilVisible(
        finder,
        150,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
    }

    testWidgets('the places and the delete question '
        '(${locale.languageCode})', (tester) async {
      await pump(tester, AppRoutes.places);
      await reach(tester, find.byTooltip(l10n.forkPlaceOptionsFor(longTitle)));
      await tester.tap(find.byTooltip(l10n.forkPlaceOptionsFor(longTitle)));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.forkPlaceDelete));
      await tester.pumpAndSettle();
      expect(find.text(l10n.forkPlaceDeleteBody), findsOneWidget);
    });

    testWidgets('no places, and the form with its location picker '
        '(${locale.languageCode})', (tester) async {
      await pump(tester, null);
      places.places = [];
      await harness.push(tester, AppRoutes.places);
      expect(find.text(l10n.forkPlacesEmptyTitle), findsOneWidget);
      places.places = [place];
      await places.refresh();
      await harness.push(tester, AppRoutes.placeEdit(1));
      await reach(tester, find.text(l10n.forkPlaceAddLocation));
      await tester.tap(find.text(l10n.forkPlaceAddLocation));
      await tester.pumpAndSettle();
      expect(find.byType(SpotPicker), findsOneWidget);
      expect(find.text(l10n.forkPlaceSearchNote), findsOneWidget);
    });

    testWidgets('near me, before and after the position '
        '(${locale.languageCode})', (tester) async {
      await pump(tester, null);
      position
        ..allowed = false
        ..problem = PositionProblem.blocked;
      await harness.push(tester, AppRoutes.nearby);
      await tester.ensureVisible(find.text(l10n.forkNearbyStart));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.forkNearbyStart));
      await tester.pumpAndSettle();
      expect(find.text(l10n.forkPositionBlocked), findsOneWidget);

      position.problem = null;
      containerOf(tester).read(appRouterProvider).pop();
      await tester.pumpAndSettle();
      position.allowed = true;
      await harness.push(tester, AppRoutes.nearby);
      expect(find.text(task.title), findsOneWidget);
    });

    testWidgets("a task's place and the picker "
        '(${locale.languageCode})', (tester) async {
      await pump(tester, null);
      final context = tester.element(find.byType(HomeShell));
      unawaited(showPlaceSheet(context, place.reference));
      await tester.pumpAndSettle();
      expect(find.byType(PlaceSheet), findsOneWidget);
      Navigator.of(tester.element(find.byType(PlaceSheet))).pop();
      await tester.pumpAndSettle();
      unawaited(editTaskPlaces(context, task));
      await tester.pumpAndSettle();
      expect(find.byType(PlacePicker), findsOneWidget);
      expect(find.text(longTitle), findsOneWidget);
    });
  }
}
