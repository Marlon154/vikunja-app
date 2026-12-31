// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'place_repository_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The active account's; null while nobody is signed in, for a link-share
/// guest, who has no places, and on a server without them.

@ProviderFor(placeRepository)
final placeRepositoryProvider = PlaceRepositoryProvider._();

/// The active account's; null while nobody is signed in, for a link-share
/// guest, who has no places, and on a server without them.

final class PlaceRepositoryProvider
    extends
        $FunctionalProvider<
          PlaceRepository?,
          PlaceRepository?,
          PlaceRepository?
        >
    with $Provider<PlaceRepository?> {
  /// The active account's; null while nobody is signed in, for a link-share
  /// guest, who has no places, and on a server without them.
  PlaceRepositoryProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'placeRepositoryProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$placeRepositoryHash();

  @$internal
  @override
  $ProviderElement<PlaceRepository?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  PlaceRepository? create(Ref ref) {
    return placeRepository(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PlaceRepository? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PlaceRepository?>(value),
    );
  }
}

String _$placeRepositoryHash() => r'3113e674c6ad28dfc26e79d4d1c12e3f92de0562';

/// Null until they were read once.

@ProviderFor(storedPlaces)
final storedPlacesProvider = StoredPlacesProvider._();

/// Null until they were read once.

final class StoredPlacesProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<Place>?>,
          List<Place>?,
          Stream<List<Place>?>
        >
    with $FutureModifier<List<Place>?>, $StreamProvider<List<Place>?> {
  /// Null until they were read once.
  StoredPlacesProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'storedPlacesProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$storedPlacesHash();

  @$internal
  @override
  $StreamProviderElement<List<Place>?> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<List<Place>?> create(Ref ref) {
    return storedPlaces(ref);
  }
}

String _$storedPlacesHash() => r'e27fcc0322f8629a1e00d05f2e6227f005ef6ee7';
