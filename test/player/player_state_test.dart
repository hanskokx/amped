import "package:amped/src/player/player_assembly.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

import "quiet_outputs.dart";

void main() {
  late QuietAudio audio;

  setUp(() {
    audio = QuietAudio();
  });

  /// A player with one 100-second track current, kept for the test's life.
  Future<PlayerState> makePlayer() async {
    final PlayerState made = PlayerAssembly.create(
      store: MemoryKeyValueStore(),
      engine: audio,
      remoteFiles: RemoteFiles(),
    );
    await made.playlist.add(["http://radio.test/song.mp3"]);
    made.playlist
      ..setCurrent(0)
      ..updateEntry(
        made.playlist.entryAt(0),
        duration: const Duration(seconds: 100),
      );
    addTearDown(made.dispose);
    return made;
  }

  test("the time displays show the track's own seconds by default", () async {
    final PlayerState player = await makePlayer();
    player.clock.show(const Duration(seconds: 60));

    expect(player.shownElapsedSec, 60);
    expect(player.shownRemainingSec, 40);
    expect(player.shownDurationSec, 100);
  });

  test("the time displays count real seconds once the setting is on", () async {
    final PlayerState player = await makePlayer();
    player.outputs.setSpeed(2);
    player.clock.show(const Duration(seconds: 60));
    player.options.setActualTime(true);

    // Half the real time at double speed: 30 of the 50 real seconds played.
    expect(player.shownElapsedSec, 30);
    expect(player.shownRemainingSec, 20);
    expect(player.shownDurationSec, 50);
  });

  test(
    "the time displays show the track's own seconds again when off",
    () async {
      final PlayerState player = await makePlayer();
      player.outputs.setSpeed(2);
      player.clock.show(const Duration(seconds: 60));
      player.options
        ..setActualTime(true)
        ..setActualTime(false);

      expect(player.shownElapsedSec, 60);
      expect(player.shownRemainingSec, 40);
      expect(player.shownDurationSec, 100);
    },
  );

  test("the shown seconds stay the track's own at normal speed", () async {
    final PlayerState player = await makePlayer();
    player.clock.show(const Duration(seconds: 60));
    player.options.setActualTime(true);

    expect(player.shownElapsedSec, 60);
    expect(player.shownRemainingSec, 40);
    expect(player.shownDurationSec, 100);
  });
}
