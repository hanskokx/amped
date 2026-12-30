import "package:amped_logging/amped_logging.dart";
import "package:amped_video_cast/amped_video_cast.dart";
import "package:dart_cast/dart_cast.dart";
import "package:fake_async/fake_async.dart";
import "package:flutter_test/flutter_test.dart";

import "fake_cast.dart";

VideoCastController _controller(FakeDiscovery discovery) => VideoCastController(
  service: CastService(discoveryProviders: [discovery]),
);

void main() {
  test("the log gets what dart_cast did, not what it sent", () async {
    Arcane.logger.reset();
    final log = MemoryInterface(now: DateTime.now);
    await Arcane.logger.registerInterface(log);
    addTearDown(Arcane.logger.reset);
    addTearDown(_controller(FakeDiscovery([])).dispose);

    CastLogger.debug("DLNA: SOAP Play request body:\nSecret Song");
    CastLogger.info("DLNA: Play response");
    CastLogger.warning("Chromecast: LOAD_FAILED \u2014 payload: Secret Song");
    CastLogger.error("MediaProxy: mux failed\nSecret Song");

    expect(log.text, contains("DLNA: Play response"));
    expect(log.text, contains("LOAD_FAILED"));
    expect(log.text, contains("mux failed"));
    expect(log.text, isNot(contains("Secret")));
  });

  test("a device's kind comes from what it says of itself", () {
    CastDeviceKind kind(
      Map<String, String> txt, [
      CastProtocol protocol = CastProtocol.chromecast,
    ]) => VideoCastController.kindOf(
      device("1", "d", protocol: protocol, metadata: txt),
    );

    expect(kind({"md": "Chromecast", "ca": "4101"}), CastDeviceKind.tv);
    expect(kind({"md": "Google Home", "ca": "2052"}), CastDeviceKind.speaker);
    expect(
      kind({"md": "Google Cast Group", "ca": "2084"}),
      CastDeviceKind.group,
    );
    expect(kind({}), CastDeviceKind.tv);
    expect(kind({}, CastProtocol.fcast), CastDeviceKind.receiver);
  });

  group("what a device plays", () {
    test("MP4, M4V, MOV and WebM files, and music a Chromecast plays", () {
      for (final path in [
        "/v/a.mp4",
        "/v/a.M4V",
        "/v/a.mov",
        "/v/a.webm",
        "/m/a.mp3",
        "/m/a.flac",
        "/m/a.opus",
      ]) {
        expect(
          VideoCastController.mediaType(path),
          CastMediaType.mp4,
          reason: path,
        );
      }
    });

    test("not Matroska for a Chromecast, other containers, or a playlist", () {
      for (final path in [
        "/v/a.mkv",
        "/v/a.avi",
        "/v/a.wmv",
        "/m/a.ape",
        "/m/a.m3u",
        "/m/a.pls",
        "/v/noextension",
        "/v/a.xyz",
      ]) {
        expect(VideoCastController.mediaType(path), isNull, reason: path);
      }
    });

    test("an FCast receiver takes Matroska and transport stream", () {
      expect(
        VideoCastController.mediaType("/v/a.mkv", protocol: CastProtocol.fcast),
        CastMediaType.mkv,
        reason: "a local Matroska file",
      );
      expect(
        VideoCastController.mediaType(
          "https://e.com/a.mkv",
          protocol: CastProtocol.fcast,
        ),
        CastMediaType.mkv,
        reason: "a Matroska address",
      );
      expect(
        VideoCastController.mediaType(
          "/v/a.ts",
          protocol: CastProtocol.fcast,
        ),
        CastMediaType.mpegTs,
        reason: "a transport stream file",
      );
      expect(
        VideoCastController.mediaType(
          "/v/a.m2ts",
          protocol: CastProtocol.fcast,
        ),
        CastMediaType.mpegTs,
        reason: "a transport stream file",
      );
      // What no container type describes stays out, for every device.
      for (final path in ["/v/a.avi", "/m/a.wma", "/m/a.pls", "/v/a.xyz"]) {
        expect(
          VideoCastController.mediaType(path, protocol: CastProtocol.fcast),
          isNull,
          reason: path,
        );
      }
    });

    test("addresses are tried, except the formats a device can't play", () {
      expect(
        VideoCastController.mediaType("https://example.com/stream"),
        CastMediaType.mp4,
      );
      expect(
        VideoCastController.mediaType("http://example.com/a.mp4?x=1"),
        CastMediaType.mp4,
      );
      expect(
        VideoCastController.mediaType("https://example.com/a.mkv"),
        isNull,
      );
    });

    test("HLS is only for addresses", () {
      expect(
        VideoCastController.mediaType("https://example.com/live.m3u8"),
        CastMediaType.hls,
      );
      expect(VideoCastController.mediaType("/files/live.m3u8"), isNull);
    });

    test("a dot in a folder's name is not an extension", () {
      expect(VideoCastController.mediaType("/my.mkv/clip"), isNull);
      expect(
        VideoCastController.mediaType("https://e.com/v1.2/stream"),
        CastMediaType.mp4,
      );
    });

    test("canCast takes what any device takes", () {
      expect(VideoCastController.canCast("/v/a.mp4"), isTrue);
      // A Chromecast cannot play Matroska; an FCast receiver can, so the
      // cast may start and the device chosen decides.
      expect(VideoCastController.canCast("/v/a.mkv"), isTrue);
      expect(VideoCastController.canCast("/v/a.ts"), isTrue);
      expect(VideoCastController.canCast("/v/a.avi"), isFalse);
      expect(VideoCastController.canCast("/m/a.pls"), isFalse);
    });
  });

  group("the type a device is told", () {
    test("music is audio, by its extension", () async {
      expect(await VideoCastController.audioType("/m/a.mp3"), "audio/mpeg");
      expect(await VideoCastController.audioType("/m/a.M4A"), "audio/mp4");
      expect(await VideoCastController.audioType("/m/a.opus"), "audio/ogg");
    });

    test("video and unknown files are not audio", () async {
      expect(await VideoCastController.audioType("/v/a.mp4"), isNull);
      expect(await VideoCastController.audioType("/v/noextension"), isNull);
    });
  });

  group("looking for devices", () {
    test("lists what is found, then stops looking when the time is up", () {
      fakeAsync((async) {
        final cast = _controller(
          FakeDiscovery([device("1", "Living room"), device("2", "Kitchen")]),
        );

        cast.discover();
        expect(cast.discovering, isTrue);
        async.flushMicrotasks();
        expect(cast.targets.map((t) => t.name), ["Living room", "Kitchen"]);
        expect(cast.discovering, isTrue);

        async.elapse(const Duration(seconds: 7));
        expect(cast.discovering, isFalse);
        expect(cast.targets, hasLength(2));
        cast.dispose();
      });
    });

    test("a search under way is not started twice", () async {
      final discovery = FakeDiscovery([device("1", "Living room")]);
      final cast = _controller(discovery);
      addTearDown(cast.dispose);

      cast
        ..discover()
        ..discover();
      await pumpEventQueue();

      expect(discovery.scans, 1);
    });

    test("it is not casting until it is told to", () {
      final cast = _controller(FakeDiscovery(const []));
      addTearDown(cast.dispose);

      expect(cast.active, isFalse);
      expect(cast.connecting, isFalse);
      expect(cast.current, isNull);
      expect(cast.failure, isNull);
    });
  });
}
