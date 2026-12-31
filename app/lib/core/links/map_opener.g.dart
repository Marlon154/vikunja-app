// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'map_opener.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(mapOpener)
final mapOpenerProvider = MapOpenerProvider._();

final class MapOpenerProvider
    extends $FunctionalProvider<MapOpener, MapOpener, MapOpener>
    with $Provider<MapOpener> {
  MapOpenerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'mapOpenerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$mapOpenerHash();

  @$internal
  @override
  $ProviderElement<MapOpener> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  MapOpener create(Ref ref) {
    return mapOpener(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(MapOpener value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<MapOpener>(value),
    );
  }
}

String _$mapOpenerHash() => r'c81c855844f6f6748147499c9a9a6c35b1f3220f';
