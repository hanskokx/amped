import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_video_cast/amped_video_cast.dart";
import "package:flutter_test/flutter_test.dart";

import "player_bench.dart";

class _Device extends VideoCast {
  final List<double> volumes = [];
  final List<String> calls = [];

  @override
  bool active = true;

  @override
  bool connecting = false;

  @override
  Duration position = Duration.zero;

  @override
  double? volume;

  @override
  bool switching = false;

  void report() => notifyListeners();

  @override
  void setVolume(double volume) => volumes.add(volume);

  @override
  void hold() => calls.add("hold");

  @override
  Future<void> stop({bool silent = false}) async => calls.add("stop");

  @override
  void setPaused(bool paused) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late PlayerState player;

  setUp(() {
    player = PlayerAssembly.create(
      store: MemoryKeyValueStore(),
      engine: AudioEngine(),
    );
  });

  test("the phone's volume buttons set the device's volume", () {
    final device = _Device();
    player.cast = device;

    player.systemVolumeChanged(0.5);

    expect(device.volumes, [closeTo(0.5, 0.01)]);
  });

  test("a cast that comes back paused leaves the player paused", () {
    player
      ..playing = true
      ..playIcon = 0;

    player.castEnded(Duration.zero, true);

    expect(
      (player.playing, player.paused, player.playIcon),
      (false, true, 1),
    );
  });

  test("an unplayable track is skipped without leaving the device", () async {
    final device = _Device();
    player.cast = device;
    await player.playlist.add(["/no/a.mp3", "/no/b.mp3"]);

    await player.playIndex(0);
    // Looking for the files takes real time.
    for (var i = 0; i < 500 && !device.calls.contains("stop"); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }

    // Held for both tracks, and ended only when none was left.
    expect(device.calls, ["hold", "hold", "stop"]);
  });

  test("a track chosen while connecting goes to the device too", () async {
    final device = _Device()
      ..active = false
      ..connecting = true;
    player.cast = device;
    await player.playlist.add(["/no/a.mp3"]);

    await player.playIndex(0);
    await pumpEventQueue();

    expect(device.calls.first, "hold");
  });

  test("a place kept while casting is the device's", () async {
    final device = _Device()..position = const Duration(seconds: 40);
    final reported = <Duration>[];
    final bench = PlayerBench();
    final player = bench.player
      ..keepsPlace = ((_) => true)
      ..progressReporter = (entry, at, length, {required finished}) =>
          reported.add(at);
    addTearDown(player.stop);
    await bench.playlist.add(["http://radio.test/book.mp3"]);
    await player.playIndex(0);
    player
      ..cast = device
      ..pause();
    expect(reported, [const Duration(seconds: 40)]);

    device.active = false;
    player.castEnded(const Duration(seconds: 41), true);

    expect(reported.last, const Duration(seconds: 41));
  });

  group("while casting, the player's volume is the device's", () {
    late _Device device;
    late List<double> system;

    setUp(() {
      player.setVolume(200);
      system = [];
      player.onVolumeSet = system.add;
      device = _Device()..active = false;
      player.cast = device;
    });

    void report({double? level, bool active = true}) => device
      ..volume = level
      ..active = active
      ..report();

    test("it takes the level, sends none, and gets its own back", () {
      report(level: 0.2);
      expect(player.volume, 51);
      expect(system, [51 / 255]);
      expect(device.volumes, isEmpty);

      report(active: false);
      expect(player.volume, 200);
      expect(system.last, 200 / 255);
    });

    test("a device still being connected to changes nothing", () {
      device.connecting = true;
      report(level: 0.2, active: false);

      expect(player.volume, 200);
    });

    test("a device that says no level leaves the volume alone", () {
      report();
      expect(player.volume, 200);

      player.setVolume(100);
      report(active: false);

      expect(player.volume, 200);
    });

    test("taking the device away restores it", () {
      report(level: 0.2);

      player.cast = null;

      expect(player.volume, 200);
    });

    test("moving between devices is still casting", () {
      report(level: 0.2);
      device
        ..connecting = true
        ..switching = true;

      report(active: false);

      expect(player.casting, isTrue);
      expect(player.volume, 51);
    });
  });
}
