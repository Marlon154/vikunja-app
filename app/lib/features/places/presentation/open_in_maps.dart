import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/vikunja_logic.dart';
import 'package:vikunja_mobile/app/l10n/l10n.dart';
import 'package:vikunja_mobile/core/links/map_opener.dart';

/// Shows [spot] of the place called [title] in the device's map app, or
/// answers false when none opened.
Future<bool> openSpotInMaps(WidgetRef ref, PlaceSpot spot, String title) => ref
    .read(mapOpenerProvider)
    .open(Coordinates(spot.latitude, spot.longitude), name: title);

/// [openSpotInMaps], or a snackbar that no app could show the map.
Future<void> openSpotInMapsOrSay(
  BuildContext context,
  WidgetRef ref,
  PlaceSpot spot,
  String title,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final l10n = context.l10n;
  if (await openSpotInMaps(ref, spot, title)) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(l10n.forkPlaceNoMapApp)));
}
