import "dart:async";

import "package:amped/src/mobile/mobile_system_volume.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_video_cast/amped_video_cast.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:volume_controller/volume_controller.dart";

class _Device extends VideoCast {
  final List<double> volumes = [];

  @override
  bool get active => true;

  @override
  void setVolume(double volume) => volumes.add(volume);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A phone whose volume has fifteen steps.
class _Phone implements VolumeController {
  late void Function(double) changed;
  double level = 0;

  @override
  StreamSubscription<double> addListener(
    void Function(double)? onData, {
    bool fetchInitialVolume = true,
  }) {
    changed = onData!;
    return const Stream<double>.empty().listen(null);
  }

  @override
  Future<void> setVolume(double volume) async =>
      level = (volume * 15).round() / 15;

  @override
  Future<double> getVolume() async => level;

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

/// A system that has no volume to give, as webOS.
class _NoVolume extends _Phone {
  @override
  Future<double> getVolume() async => throw MissingPluginException("getVolume");

  @override
  StreamSubscription<double> addListener(
    void Function(double)? onData, {
    bool fetchInitialVolume = true,
  }) => fail("Nothing to listen to");
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test("without a system volume the slider keeps the app's own", () async {
    final player = PlayerState(
      store: MemoryKeyValueStore(),
      engine: AudioEngine(),
    );

    await MobileSystemVolume(player, controller: _NoVolume()).start();

    expect(player.followsSystemVolume, isFalse);
    expect(player.onVolumeSet, isNull);
  });

  test("the rounded volume the phone echoes is not sent on", () async {
    final player = PlayerState(
      store: MemoryKeyValueStore(),
      engine: AudioEngine(),
    );
    final phone = _Phone();
    await MobileSystemVolume(player, controller: phone).start();
    final device = _Device();
    player
      ..cast = device
      ..setVolume(128);
    await pumpEventQueue();

    phone.changed(8 / 15);

    expect(device.volumes, [128 / 255]);
    expect(player.volume, 128);

    phone.changed(9 / 15);

    expect(device.volumes.last, closeTo(9 / 15, 0.01));
  });

  test("near its ends the phone keeps a step for its buttons", () async {
    final player = PlayerState(
      store: MemoryKeyValueStore(),
      engine: AudioEngine(),
    );
    final phone = _Phone();
    await MobileSystemVolume(player, controller: phone).start();
    final device = _Device();
    player.cast = device;

    player.setVolume(5);
    await pumpEventQueue();

    // At zero, Volume Down would report nothing.
    expect(phone.level, 1 / 15);
    expect(device.volumes, [5 / 255]);
    phone.changed(0);
    expect(device.volumes.last, 0);

    player.setVolume(250);
    await pumpEventQueue();

    expect(phone.level, 14 / 15);
  });
}
