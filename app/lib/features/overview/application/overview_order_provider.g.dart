// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'overview_order_provider.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning

@ProviderFor(overviewOrder)
final overviewOrderProvider = OverviewOrderProvider._();

final class OverviewOrderProvider
    extends
        $FunctionalProvider<
          AsyncValue<OverviewOrder>,
          OverviewOrder,
          Stream<OverviewOrder>
        >
    with $FutureModifier<OverviewOrder>, $StreamProvider<OverviewOrder> {
  OverviewOrderProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'overviewOrderProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$overviewOrderHash();

  @$internal
  @override
  $StreamProviderElement<OverviewOrder> $createElement(
    $ProviderPointer pointer,
  ) => $StreamProviderElement(pointer);

  @override
  Stream<OverviewOrder> create(Ref ref) {
    return overviewOrder(ref);
  }
}

String _$overviewOrderHash() => r'0dc227b1396311b80d4daf2ff203c76caf58c0e0';
