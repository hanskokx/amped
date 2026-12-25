import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_video_cast/amped_video_cast.dart";
import "package:flutter_test/flutter_test.dart";

class _Device extends VideoCast {
  final List<double> volumes = [];

  @override
  bool get active => true;

  @override
  void setVolume(double volume) => volumes.add(volume);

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
}
