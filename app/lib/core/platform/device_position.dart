import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:logging/logging.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:vikunja_logic/vikunja_logic.dart';

part 'device_position.g.dart';

final _log = Logger('DevicePosition');

/// Where the device is, to within `accuracy` metres. It is compared on the
/// device and leaves it only as a location the user saves; it is neither
/// stored nor logged.
typedef DevicePosition = ({Coordinates point, double accuracy});

enum PositionProblem {
  /// The user said no; the next request asks again.
  denied,

  /// The system no longer asks, so only its settings can allow it.
  blocked,

  /// Location is turned off for the whole device.
  off,

  /// No fix in time, or none at all.
  unavailable,
}

final class PositionFailure implements Exception {
  const new(this.problem);

  final PositionProblem problem;

  @override
  String toString() => 'PositionFailure(${problem.name})';
}

abstract interface class PositionSource {
  /// Whether [current] can answer without asking the user.
  Future<bool> isAllowed();

  /// Asks the user first where they have not allowed it. Throws a
  /// [PositionFailure].
  Future<DevicePosition> current();
}

/// `PositionChannel.kt`: Android's own location service, without Google's.
final class ChannelPositionSource implements PositionSource {
  const new([this._channel = const MethodChannel(channelName)]);

  static const channelName = 'io.vikunja.app/position';

  final MethodChannel _channel;

  @override
  Future<bool> isAllowed() async {
    try {
      return await _channel.invokeMethod<bool>('isAllowed') ?? false;
    } on Object catch (error) {
      _log.warning('Could not read the permission: ${error.runtimeType}');
      return false;
    }
  }

  @override
  Future<DevicePosition> current() async {
    final Map<String, Object?>? answer;
    try {
      answer = await _channel.invokeMapMethod<String, Object?>('current');
    } on PlatformException catch (error) {
      _log.info('No position: ${error.code}');
      throw PositionFailure(
        PositionProblem.values.asNameMap()[error.code] ??
            PositionProblem.unavailable,
      );
    } on MissingPluginException {
      throw const PositionFailure(PositionProblem.unavailable);
    }
    if (answer case {
      'latitude': final double latitude,
      'longitude': final double longitude,
      'accuracy': final double accuracy,
    }) {
      return (point: Coordinates(latitude, longitude), accuracy: accuracy);
    }
    throw const PositionFailure(PositionProblem.unavailable);
  }
}

/// Null where the app has no way to the position: anywhere but on Android.
@Riverpod(keepAlive: true)
PositionSource? positionSource(Ref ref) =>
    defaultTargetPlatform == TargetPlatform.android
    ? const ChannelPositionSource()
    : null;
