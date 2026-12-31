import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:vikunja_logic/vikunja_logic.dart';
import 'package:vikunja_mobile/core/platform/device_position.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel(ChannelPositionSource.channelName);
  const source = ChannelPositionSource();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  void answer(Future<Object?>? Function(MethodCall call)? handler) =>
      messenger.setMockMethodCallHandler(channel, handler);

  tearDown(() => answer(null));

  Matcher failsWith(PositionProblem problem) => throwsA(
    isA<PositionFailure>().having((e) => e.problem, 'problem', problem),
  );

  test('a position comes with how exact it is', () async {
    answer(
      (call) async => {'latitude': 49.4, 'longitude': 7.7, 'accuracy': 12.5},
    );

    final position = await source.current();

    expect(position.point, const Coordinates(49.4, 7.7));
    expect(position.accuracy, 12.5);
  });

  test(
    "the platform's reasons are told apart, any other is no position",
    () async {
      for (final (code, problem) in [
        ('denied', PositionProblem.denied),
        ('blocked', PositionProblem.blocked),
        ('off', PositionProblem.off),
        ('unavailable', PositionProblem.unavailable),
        ('busy', PositionProblem.unavailable),
      ]) {
        answer((call) async => throw PlatformException(code: code));
        await expectLater(source.current(), failsWith(problem), reason: code);
      }
      answer((call) async => <String, Object?>{'latitude': 1});
      await expectLater(
        source.current(),
        failsWith(PositionProblem.unavailable),
      );
      answer(null);
      await expectLater(
        source.current(),
        failsWith(PositionProblem.unavailable),
      );
    },
  );

  test('whether it may be read, not allowed when that is unknown', () async {
    answer((call) async => call.method == 'isAllowed');
    expect(await source.isAllowed(), isTrue);
    answer((call) async => throw PlatformException(code: 'gone'));
    expect(await source.isAllowed(), isFalse);
    answer(null);
    expect(await source.isAllowed(), isFalse);
  });

  test('a position is never in a failure or its text', () {
    expect(
      const PositionFailure(PositionProblem.off).toString(),
      'PositionFailure(off)',
    );
  });

  test('only Android has a source', () {
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    for (final platform in TargetPlatform.values) {
      debugDefaultTargetPlatformOverride = platform;
      final container = ProviderContainer();
      addTearDown(container.dispose);
      expect(
        container.read(positionSourceProvider),
        platform == TargetPlatform.android
            ? isA<ChannelPositionSource>()
            : isNull,
        reason: platform.name,
      );
    }
  });
}
