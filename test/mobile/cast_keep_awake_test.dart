import "package:amped/src/mobile/cast_keep_awake.dart";
import "package:amped/src/mobile/device_bridge.dart";
import "package:amped_video_cast/amped_video_cast.dart";
import "package:fake_async/fake_async.dart";
import "package:flutter/foundation.dart";
import "package:flutter_test/flutter_test.dart";

class _Cast extends ChangeNotifier implements VideoCastController {
  @override
  bool active = false;
  @override
  bool connecting = false;
  @override
  bool paused = false;

  void changed() => notifyListeners();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Bridge extends Fake implements DeviceBridge {
  final List<bool> calls = [];
  bool fails = false;

  @override
  Future<void> setCastAwake(bool awake) async {
    calls.add(awake);
    if (fails) throw Exception("no channel");
  }
}

void main() {
  late _Cast cast;
  late _Bridge bridge;
  late CastKeepAwake awake;

  setUp(() {
    cast = _Cast();
    bridge = _Bridge();
    awake = CastKeepAwake(cast, bridge);
  });

  test("awake from connecting to the end, told once each way", () async {
    cast
      ..connecting = true
      ..changed();
    cast
      ..connecting = false
      ..active = true
      ..changed();
    cast.changed();
    cast
      ..active = false
      ..changed();
    await pumpEventQueue();

    expect(bridge.calls, [true, false]);
  });

  test("disposing during a cast lets the phone sleep", () async {
    cast
      ..active = true
      ..changed();

    awake.dispose();
    cast.changed();

    expect(bridge.calls, [true, false]);
  });

  test("a cast left paused lets the phone sleep, until it plays", () {
    fakeAsync((async) {
      awake.dispose();
      awake = CastKeepAwake(
        cast,
        bridge,
        pausedLimit: const Duration(minutes: 5),
      );
      bridge.calls.clear();
      cast
        ..active = true
        ..paused = true
        ..changed();
      async.elapse(const Duration(minutes: 4));
      cast.changed();
      expect(awake.awake.value, isTrue);

      async.elapse(const Duration(minutes: 1));
      cast.changed();
      expect(awake.awake.value, isFalse);
      // Still a cast: a dimmed screen stays dim until it locks.
      expect(awake.casting.value, isTrue);

      cast
        ..paused = false
        ..changed();
      expect(awake.awake.value, isTrue);
      expect(bridge.calls, [true, false, true]);
    });
  });

  test("a phone that does not answer breaks nothing", () async {
    bridge.fails = true;

    cast
      ..active = true
      ..changed();
    await pumpEventQueue();

    expect(bridge.calls, [true]);
  });
}
