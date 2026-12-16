import "dart:async";
import "dart:io";

import "package:dart_cast/dart_cast.dart";
import "package:test/test.dart";

import "support/fake_cast_channel.dart";

/// These wait out the session's real 15 second timeouts, so they live in
/// their own file and run in parallel with the rest of the suite.
void main() {
  CastDevice device() => CastDevice(
    id: "cc",
    name: "Slow",
    protocol: CastProtocol.chromecast,
    address: InternetAddress("127.0.0.1"),
    port: 8009,
  );

  test("connect gives up when the receiver never answers", () async {
    final ch = FakeCastChannel()..answerLaunch = false;
    final s = ChromecastSession.withMocks(device: device(), channel: ch);
    await expectLater(s.connect(), throwsA(isA<TimeoutException>()));
    expect(s.state, SessionState.disconnected);
    s.dispose();
  }, timeout: const Timeout(Duration(seconds: 40)));

  test("load gives up when the receiver stays silent", () async {
    final ch = FakeCastChannel();
    final s = ChromecastSession.withMocks(device: device(), channel: ch);
    await s.connect();
    ch.onLoad = (_, _) => null;
    await expectLater(
      s.loadMedia(
        const CastMedia(
          url: "http://example.test/v.mp4",
          type: CastMediaType.mp4,
        ),
      ),
      throwsA(isA<MediaLoadFailedException>()),
    );
    s.dispose();
  }, timeout: const Timeout(Duration(seconds: 40)));
}
