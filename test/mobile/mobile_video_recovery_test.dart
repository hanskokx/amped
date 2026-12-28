import "package:amped/src/mobile/mobile_video_recovery.dart";
import "package:flutter_test/flutter_test.dart";

import "../shell_fakes.dart";
import "mobile_harness.dart";

void main() {
  late MobileHarness harness;
  late MobileVideoRecovery recovery;
  var reopened = 0;

  setUp(() async {
    reopened = 0;
    harness = await MobileHarness.start(video: FakeVideoEngine());
    recovery = MobileVideoRecovery(
      harness.player,
      reopen: () async => reopened++,
      delay: const Duration(milliseconds: 20),
    );
    await harness.player.playlist.add([
      "/movies/a.mp4",
      "/movies/c.mp4",
      "/music/b.mp3",
    ]);
  });
  tearDown(() {
    recovery.dispose();
    return harness.stop();
  });

  Future<void> wait() => Future<void>.delayed(const Duration(milliseconds: 60));

  test("the output is opened again after a video", () async {
    await harness.player.playIndex(0);
    harness.player.stop();
    expect(reopened, 0);
    await wait();
    expect(reopened, 1);
  });

  // The music is last: the test's engine cannot play it, and moves on.
  test("also when music follows", () async {
    await harness.player.playIndex(0);
    await harness.player.playIndex(2);
    await wait();
    expect(reopened, 1);
  });

  test("not between one video and the next", () async {
    await harness.player.playIndex(0);
    await harness.player.playIndex(1);
    await wait();
    expect(reopened, 0);
  });

  test("not when no video played", () async {
    await harness.player.playIndex(2);
    harness.player.stop();
    await wait();
    expect(reopened, 0);
  });
}
