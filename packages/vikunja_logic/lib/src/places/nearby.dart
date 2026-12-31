import 'dart:math' as math;

import 'package:meta/meta.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_logic/src/places/coordinates.dart';

/// A place the user is at, by the nearest of its spots.
@immutable
final class NearbyPlace {
  const new({required this.place, required this.spot, required this.distance});

  final Place place;
  final PlaceSpot spot;

  /// To the middle of [spot], in metres.
  final double distance;
}

/// At most this much of an inexact position counts in the user's favour, in
/// metres: a position known only to a few kilometres would put them at every
/// place of the town.
const maxAccuracyAllowance = 100.0;

/// The places of [places] with a spot whose radius reaches [position], known
/// to [accuracy] metres; the nearest first.
List<NearbyPlace> placesNear(
  Coordinates position,
  Iterable<Place> places, {
  double accuracy = 0,
}) {
  final allowance = accuracy.clamp(0, maxAccuracyAllowance);
  final near = <NearbyPlace>[];
  for (final place in places) {
    NearbyPlace? nearest;
    for (final spot in place.spots) {
      final distance = position.distanceTo(
        Coordinates(spot.latitude, spot.longitude),
      );
      if (distance > spot.radius + allowance) continue;
      if (nearest != null && nearest.distance <= distance) continue;
      nearest = NearbyPlace(place: place, spot: spot, distance: distance);
    }
    if (nearest != null) near.add(nearest);
  }
  return near..sort((a, b) {
    final byDistance = a.distance.compareTo(b.distance);
    return byDistance != 0 ? byDistance : a.place.id.compareTo(b.place.id);
  });
}

/// What of [tasks], the open ones, there is to do at each of [near], in both
/// orders. A task for two of the places is under both. Places without a
/// task are left out.
List<({NearbyPlace nearby, List<Task> tasks})> tasksNear(
  List<NearbyPlace> near,
  Iterable<Task> tasks,
) {
  final byPlace = <int, List<Task>>{};
  for (final task in tasks) {
    for (final id in {for (final place in task.places) place.id}) {
      (byPlace[id] ??= []).add(task);
    }
  }
  return [
    for (final nearby in near)
      if (byPlace[nearby.place.id] case final tasks?)
        (nearby: nearby, tasks: tasks),
  ];
}

/// [metres] as people say a distance: to ten metres, from a kilometre on to
/// a tenth of one, from ten on in whole ones. Exactly one of the two.
({int? metres, double? kilometres}) roundedDistance(double metres) {
  final tens = (metres / 10).round() * 10;
  if (tens < 1000) return (metres: math.max(tens, 0), kilometres: null);
  final kilometres = metres / 1000;
  return (
    metres: null,
    kilometres: kilometres < 10
        ? (kilometres * 10).round() / 10
        : kilometres.roundToDouble(),
  );
}
