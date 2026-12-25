import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_video_cast/amped_video_cast.dart";
import "package:flutter_test/flutter_test.dart";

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
    player = PlayerState(store: MemoryKeyValueStore(), engine: AudioEngine());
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
    final device = _Device()..position = const Duration(minutes: 40);
    final reported = <Duration>[];
    player
      ..cast = device
      ..keepsPlace = ((_) => true)
      ..progressReporter = (entry, at, length, {required finished}) =>
          reported.add(at);
    await player.playlist.add(["/no/book.m4b"]);
    player.playlist
      ..setCurrent(0)
      ..updateEntry(
        player.playlist.currentEntry!,
        duration: const Duration(hours: 1),
      );
    player
      ..playing = true
      ..pause();
    expect(reported, [const Duration(minutes: 40)]);

    device.active = false;
    player.castEnded(const Duration(minutes: 41), true);

    expect(reported.last, const Duration(minutes: 41));
  });
}
