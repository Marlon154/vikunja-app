// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'planner_providers.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The account's working hours and steps of the planner, as set on the web.

@ProviderFor(plannerSettings)
final plannerSettingsProvider = PlannerSettingsProvider._();

/// The account's working hours and steps of the planner, as set on the web.

final class PlannerSettingsProvider
    extends
        $FunctionalProvider<PlannerSettings, PlannerSettings, PlannerSettings>
    with $Provider<PlannerSettings> {
  /// The account's working hours and steps of the planner, as set on the web.
  PlannerSettingsProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'plannerSettingsProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$plannerSettingsHash();

  @$internal
  @override
  $ProviderElement<PlannerSettings> $createElement($ProviderPointer pointer) =>
      $ProviderElement(pointer);

  @override
  PlannerSettings create(Ref ref) {
    return plannerSettings(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(PlannerSettings value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<PlannerSettings>(value),
    );
  }
}

String _$plannerSettingsHash() => r'1776eeca79a8296d4c99afdc31b5194012bed429';

/// The done tasks a day of the planner still shows; none while the account
/// hides them there.

@ProviderFor(donePlannedTasks)
final donePlannedTasksProvider = DonePlannedTasksProvider._();

/// The done tasks a day of the planner still shows; none while the account
/// hides them there.

final class DonePlannedTasksProvider
    extends
        $FunctionalProvider<
          AsyncValue<List<Task>>,
          List<Task>,
          Stream<List<Task>>
        >
    with $FutureModifier<List<Task>>, $StreamProvider<List<Task>> {
  /// The done tasks a day of the planner still shows; none while the account
  /// hides them there.
  DonePlannedTasksProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'donePlannedTasksProvider',
        isAutoDispose: true,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$donePlannedTasksHash();

  @$internal
  @override
  $StreamProviderElement<List<Task>> $createElement($ProviderPointer pointer) =>
      $StreamProviderElement(pointer);

  @override
  Stream<List<Task>> create(Ref ref) {
    return donePlannedTasks(ref);
  }
}

String _$donePlannedTasksHash() => r'a7a16bbd283cc5a9191927685d2f59642693fced';
