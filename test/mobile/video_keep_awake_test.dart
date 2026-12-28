import "package:amped/src/mobile/video_keep_awake.dart";
import "package:flutter_test/flutter_test.dart";

import "../shell_fakes.dart";
import "mobile_harness.dart";

void main() {
  late MobileHarness harness;
  late VideoKeepAwake keeper;
  final said = <bool>[];

  setUp(() async {
    said.clear();
    harness = await MobileHarness.start(video: FakeVideoEngine());
    keeper = VideoKeepAwake(
      harness.player,
      setAwake: (awake) async => said.add(awake),
    );
    await harness.player.playlist.add(["/movies/a.mp4", "/music/b.mp3"]);
  });
  tearDown(() => harness.stop());

  test("the screen stays on while a video plays, not paused", () async {
    await harness.player.playIndex(0);
    harness.player.pause();
    harness.player.pause();
    harness.player.stop();
    expect(said, [true, false, true, false]);
  });

  test("music does not hold the screen", () async {
    await harness.player.playIndex(1);
    expect(said, isEmpty);
  });

  test("moving to music lets the screen sleep", () async {
    await harness.player.playIndex(0);
    await harness.player.playIndex(1);
    expect(said, [true, false]);
  });

  test("leaving lets the screen sleep", () async {
    await harness.player.playIndex(0);
    keeper.dispose();
    expect(said, [true, false]);
  });
}
