import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_mobile/core/auth/auth_providers.dart';
import 'package:vikunja_mobile/core/repositories/online/online_place_repository.dart';
import 'package:vikunja_mobile/core/repositories/place_repository.dart';
import 'package:vikunja_mobile/core/repositories/repository_providers.dart';

part 'place_repository_providers.g.dart';

/// The active account's; null while nobody is signed in, for a link-share
/// guest, who has no places, and on a server without them.
@Riverpod(keepAlive: true)
PlaceRepository? placeRepository(Ref ref) {
  final accountId = ref.watch(
    accountsProvider.select((accounts) {
      final entry = accounts.value?.activeAccount;
      return entry == null ||
              entry.account.isLinkShare ||
              !entry.connection.capabilities.has(Capability.places)
          ? null
          : entry.account.id;
    }),
  );
  if (accountId == null) return null;
  return OnlinePlaceRepository(
    ref.watch(appDatabaseProvider(accountId)),
    ref.watch(placesPortProvider(accountId)),
  );
}

/// Null until they were read once.
@riverpod
Stream<List<Place>?> storedPlaces(Ref ref) =>
    ref.watch(placeRepositoryProvider)?.watchAll() ?? const Stream.empty();
