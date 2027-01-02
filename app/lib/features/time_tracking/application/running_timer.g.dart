// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'running_timer.dart';

// **************************************************************************
// RiverpodGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// ignore_for_file: type=lint, type=warning
/// The active account where it can track time; null while nobody is signed
/// in, for a link-share guest and on a server without time tracking.

@ProviderFor(timeTrackingAccount)
final timeTrackingAccountProvider = TimeTrackingAccountProvider._();

/// The active account where it can track time; null while nobody is signed
/// in, for a link-share guest and on a server without time tracking.

final class TimeTrackingAccountProvider
    extends
        $FunctionalProvider<
          ({String id, int userId})?,
          ({String id, int userId})?,
          ({String id, int userId})?
        >
    with $Provider<({String id, int userId})?> {
  /// The active account where it can track time; null while nobody is signed
  /// in, for a link-share guest and on a server without time tracking.
  TimeTrackingAccountProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'timeTrackingAccountProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$timeTrackingAccountHash();

  @$internal
  @override
  $ProviderElement<({String id, int userId})?> $createElement(
    $ProviderPointer pointer,
  ) => $ProviderElement(pointer);

  @override
  ({String id, int userId})? create(Ref ref) {
    return timeTrackingAccount(ref);
  }

  /// {@macro riverpod.override_with_value}
  Override overrideWithValue(({String id, int userId})? value) {
    return $ProviderOverride(
      origin: this,
      providerOverride: $SyncValueProvider<({String id, int userId})?>(value),
    );
  }
}

String _$timeTrackingAccountHash() =>
    r'f1d4508a3dd638f9b9f49e5dd5316d62c6d7e6ed';

/// The user's timer as the server last said; null while none runs or it is
/// not known. Online only, and read again after each sync, as the timer may
/// be started and stopped on the web.

@ProviderFor(RunningTimer)
final runningTimerProvider = RunningTimerProvider._();

/// The user's timer as the server last said; null while none runs or it is
/// not known. Online only, and read again after each sync, as the timer may
/// be started and stopped on the web.
final class RunningTimerProvider
    extends $AsyncNotifierProvider<RunningTimer, TimeEntry?> {
  /// The user's timer as the server last said; null while none runs or it is
  /// not known. Online only, and read again after each sync, as the timer may
  /// be started and stopped on the web.
  RunningTimerProvider._()
    : super(
        from: null,
        argument: null,
        retry: null,
        name: r'runningTimerProvider',
        isAutoDispose: false,
        dependencies: null,
        $allTransitiveDependencies: null,
      );

  @override
  String debugGetCreateSourceHash() => _$runningTimerHash();

  @$internal
  @override
  RunningTimer create() => RunningTimer();
}

String _$runningTimerHash() => r'291b89f733ce516639bb24dfa6f2dcb514510811';

/// The user's timer as the server last said; null while none runs or it is
/// not known. Online only, and read again after each sync, as the timer may
/// be started and stopped on the web.

abstract class _$RunningTimer extends $AsyncNotifier<TimeEntry?> {
  FutureOr<TimeEntry?> build();
  @$mustCallSuper
  @override
  WhenComplete runBuild() {
    final ref = this.ref as $Ref<AsyncValue<TimeEntry?>, TimeEntry?>;
    final element =
        ref.element
            as $ClassProviderElement<
              AnyNotifier<AsyncValue<TimeEntry?>, TimeEntry?>,
              AsyncValue<TimeEntry?>,
              Object?,
              Object?
            >;
    return element.handleCreate(ref, build);
  }
}
