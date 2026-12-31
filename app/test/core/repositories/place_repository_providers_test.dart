import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vikunja_domain/vikunja_domain.dart';
import 'package:vikunja_mobile/core/auth/auth_providers.dart';
import 'package:vikunja_mobile/core/repositories/online/online_place_repository.dart';
import 'package:vikunja_mobile/core/repositories/place_repository.dart';
import 'package:vikunja_mobile/core/repositories/place_repository_providers.dart';
import 'package:vikunja_mobile/core/repositories/repository_providers.dart';

import '../../helpers/auth_fakes.dart';
import '../../helpers/guest_fakes.dart';
import '../../helpers/place_fakes.dart';
import '../../helpers/server_connections.dart';
import '../../helpers/test_database.dart';

void main() {
  late AuthFakes auth;

  setUp(() => auth = AuthFakes());

  Future<void> signIn(ServerConnection connection) => auth.seedAccount(
    connection,
    tokens: issueTokens(issuedAt: DateTime.now().toUtc()),
  );

  Future<PlaceRepository?> repository() async {
    final container = ProviderContainer(
      overrides: [
        ...auth.overrides,
        appDatabaseProvider.overrideWith((ref, _) => testDatabase()),
        placesPortProvider.overrideWith((ref, _) => FakePlacesPort()),
      ],
    );
    addTearDown(container.dispose);
    await container.read(accountsProvider.future);
    final repository = container.read(placeRepositoryProvider);
    return repository;
  }

  test("a user of the fork's server has places", () async {
    await signIn(forkServer());

    expect(await repository(), isA<OnlinePlaceRepository>());
  });

  test('another server, a guest and nobody have none', () async {
    expect(await repository(), isNull);

    await signIn(fullServer291());
    expect(await repository(), isNull);

    auth = AuthFakes();
    await auth.seedGuest(
      forkServer(),
      token: issueLinkShareToken(issuedAt: DateTime.now().toUtc()),
    );
    expect(await repository(), isNull);
  });

  test('without the feature the server has none either', () async {
    await signIn(forkServer(features: const {'task_duration'}));

    expect(await repository(), isNull);
  });

  test('nothing is stored before an account is there', () async {
    final container = ProviderContainer(overrides: auth.overrides);
    addTearDown(container.dispose);
    container.listen(storedPlacesProvider, (_, _) {});
    await container.pump();

    expect(
      container.read(storedPlacesProvider),
      const AsyncLoading<List<Place>?>(),
    );
  });
}
