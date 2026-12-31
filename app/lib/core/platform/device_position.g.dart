// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'device_position.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// Null where the app has no way to the position: anywhere but on Android.

@ProviderFor(positionSource)
final positionSourceProvider = PositionSourceProvider._();

/// Null where the app has no way to the position: anywhere but on Android.

final class PositionSourceProvider
    extends
        $FunctionalProvider<PositionSource?, PositionSource?, PositionSource?>
    with $Provider<PositionSource?> {
  /// Null where the app has no way to the position: anywhere but on Android.
  PositionSourceProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'positionSourceProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$positionSourceHash();

  @$internal
  @override
  $ProviderElement<PositionSource?> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  PositionSource? create(Ref ref) {
    return positionSource(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PositionSource? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PositionSource?>(value),
    );
  }
}

String _$positionSourceHash() => r'0dab4c07e98fff37d7b0abd8c9b6f6cec2670ab5';
