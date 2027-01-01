import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/vikunja_logic.dart';
import 'package:vikunja_mobile/app/l10n/l10n.dart';
import 'package:vikunja_mobile/features/common/presentation/action_failure_text.dart';

/// Why a change of a place, or of a task's places with [onTask], failed.
String placeFailureText(
  AppLocalizations l10n,
  Object error, {
  bool onTask = false,
}) {
  final shared = actionFailureText(l10n, error);
  final noOutage = noOutageFailureText(l10n, error);
  return switch (error) {
    _ when noOutage != null => noOutage,
    // The server may have made the change before the answer was lost.
    NetworkFailure() when mayHaveApplied(error) => l10n.forkPlaceUnconfirmed,
    NetworkFailure() => l10n.forkPlaceNeedsConnection,
    VikunjaFailure(code: 21001) => l10n.forkPlaceGone,
    Forbidden() when onTask => l10n.forkPlaceForbidden,
    ValidationFailed() || VikunjaFailure(code: 21002) => l10n.forkPlaceInvalid,
    _ when shared != null => shared,
    _ => l10n.forkPlaceFailed,
  };
}

/// Why the server's address search failed. Its map service answers through
/// it, so its failures are not the server's own.
String placeSearchFailureText(AppLocalizations l10n, Object error) =>
    switch (error) {
      VikunjaFailure(code: 21005) || RateLimited() => l10n.forkPlaceSearchBusy,
      _ =>
        noOutageFailureText(l10n, error) ??
            sessionEndFailureText(l10n, error) ??
            l10n.forkPlaceSearchFailed,
    };

/// Whether a position known to [accuracy] metres may be outside a place the
/// user is at, as where only the approximate location is allowed.
bool isInexact(double accuracy) => accuracy > PlaceSpot.defaultRadius;

String distanceText(AppLocalizations l10n, double metres) =>
    switch (roundedDistance(metres)) {
      (kilometres: final kilometres?, metres: _) => l10n.forkDistanceKilometers(
        kilometres,
      ),
      (:final metres, kilometres: _) => l10n.forkDistanceMeters(metres ?? 0),
    };

String radiusText(AppLocalizations l10n, int radius) => l10n.forkPlaceRadius(
  radius < 1000
      ? l10n.forkDistanceMeters(radius)
      : l10n.forkDistanceKilometers(radius / 1000),
);

/// "49.4401, 7.7491": as the app reads coordinates too.
String coordinatesText(PlaceSpot spot) =>
    '${_degrees(spot.latitude)}, ${_degrees(spot.longitude)}';

/// Five decimals are a metre.
String _degrees(double degrees) => degrees.toStringAsFixed(5);

/// What names [spot] in a line: its address, else its coordinates.
String spotText(PlaceSpot spot) {
  final address = spot.address.trim();
  return address.isEmpty ? coordinatesText(spot) : address;
}
