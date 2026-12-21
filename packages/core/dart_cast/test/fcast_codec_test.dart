import "dart:typed_data";

import "package:dart_cast/src/protocols/fcast/fcast_codec.dart";
import "package:dart_cast/src/protocols/fcast/fcast_schema.dart";
import "package:flat_buffers/flat_buffers.dart" as fb;
import "package:test/test.dart";

/// Packs [message] and unpacks it again — the codec's contract is that a
/// round trip preserves every modeled field.
FcastMessage roundTrip(FcastMessage message) =>
    unpackFcastMessage(packFcastMessage(message));

void main() {
  group("Load", () {
    test("round-trips a fully populated media item", () {
      const load = FcastLoadMessage(
        FcastMediaItem(
          container: "video/mp4",
          sourceUrl: "http://127.0.0.1:8080/stream/abc123",
          startTime: Duration(seconds: 90, milliseconds: 500),
          volume: 0.25,
          speed: 1.5,
          title: "Sample",
          thumbnailUrl: "http://127.0.0.1:8080/thumb.jpg",
        ),
      );
      final result = roundTrip(load) as FcastLoadMessage;
      final item = result.mediaItem;
      expect(item.container, "video/mp4");
      expect(item.sourceUrl, "http://127.0.0.1:8080/stream/abc123");
      expect(item.startTime, const Duration(seconds: 90, milliseconds: 500));
      expect(item.volume, closeTo(0.25, 1e-6));
      expect(item.speed, closeTo(1.5, 1e-6));
      expect(item.title, "Sample");
      expect(item.thumbnailUrl, "http://127.0.0.1:8080/thumb.jpg");
    });

    test("round-trips the required fields only", () {
      const load = FcastLoadMessage(
        FcastMediaItem(
          container: "audio/mpeg",
          sourceUrl: "http://127.0.0.1/stream/tok",
        ),
      );
      final item = (roundTrip(load) as FcastLoadMessage).mediaItem;
      expect(item.container, "audio/mpeg");
      expect(item.sourceUrl, "http://127.0.0.1/stream/tok");
      expect(item.startTime, isNull);
      expect(item.volume, isNull);
      expect(item.speed, isNull);
      expect(item.title, isNull);
      expect(item.thumbnailUrl, isNull);
    });

    test("a source that is not Single decodes to unknown", () {
      // Hand-build a Load whose MediaSource type is Queue (2), not Single.
      final b = fb.Builder();
      b.startTable(0);
      final item = b.endTable();
      b.startTable(2);
      b.addUint8(0, 2);
      b.addOffset(1, item);
      final load = b.endTable();
      b.startTable(2);
      b.addUint8(0, FcastMessageType.load.value);
      b.addOffset(1, load);
      b.finish(b.endTable());
      final result = unpackFcastMessage(b.buffer);
      expect(result, isA<FcastUnknownMessage>());
      expect((result as FcastUnknownMessage).type, FcastMessageType.load.value);
    });
  });

  group("playback controls", () {
    test("ProgressChanged round-trips position and duration", () {
      final result =
          roundTrip(
                const FcastProgressChangedMessage(
                  position: Duration(seconds: 12),
                  duration: Duration(minutes: 3),
                ),
              )
              as FcastProgressChangedMessage;
      expect(result.position, const Duration(seconds: 12));
      expect(result.duration, const Duration(minutes: 3));
    });

    test("ProgressChanged round-trips a position-only seek", () {
      final result =
          roundTrip(
                const FcastProgressChangedMessage(
                  position: Duration(milliseconds: 1500),
                ),
              )
              as FcastProgressChangedMessage;
      expect(result.position, const Duration(milliseconds: 1500));
      expect(result.duration, isNull);
    });

    test("an empty ProgressChanged decodes to unknown", () {
      expect(
        roundTrip(const FcastProgressChangedMessage()),
        isA<FcastUnknownMessage>(),
      );
    });

    test("VolumeChanged round-trips", () {
      final result = roundTrip(const FcastVolumeChangedMessage(0.75));
      expect((result as FcastVolumeChangedMessage).volume, closeTo(0.75, 1e-6));
    });

    test("PlaybackStateChanged round-trips every state", () {
      for (final state in FcastPlaybackState.values) {
        final result =
            roundTrip(FcastPlaybackStateChangedMessage(state))
                as FcastPlaybackStateChangedMessage;
        expect(result.state, state);
      }
    });

    test("SpeedChanged round-trips", () {
      final result = roundTrip(const FcastSpeedChangedMessage(2.0));
      expect((result as FcastSpeedChangedMessage).speed, closeTo(2.0, 1e-6));
    });

    test("StopPlayback round-trips", () {
      expect(
        roundTrip(const FcastStopPlaybackMessage()),
        isA<FcastStopPlaybackMessage>(),
      );
    });

    test("SetProgressUpdateInterval round-trips", () {
      final result =
          roundTrip(
                const FcastSetProgressUpdateIntervalMessage(
                  Duration(milliseconds: 500),
                ),
              )
              as FcastSetProgressUpdateIntervalMessage;
      expect(result.interval, const Duration(milliseconds: 500));
    });

    test("AddSubtitleSource round-trips url, select and name", () {
      final result =
          roundTrip(
                const FcastAddSubtitleSourceMessage(
                  url: "http://127.0.0.1/subs/en.vtt",
                  select: true,
                  name: "English",
                ),
              )
              as FcastAddSubtitleSourceMessage;
      expect(result.url, "http://127.0.0.1/subs/en.vtt");
      expect(result.select, isTrue);
      expect(result.name, "English");
    });

    test("AddSubtitleSource round-trips without select or name", () {
      final result =
          roundTrip(
                const FcastAddSubtitleSourceMessage(url: "http://x/s.vtt"),
              )
              as FcastAddSubtitleSourceMessage;
      expect(result.url, "http://x/s.vtt");
      expect(result.select, isNull);
      expect(result.name, isNull);
    });

    test("ChangeTrack round-trips with and without an id", () {
      final withId =
          roundTrip(
                const FcastChangeTrackMessage(
                  trackType: FcastTrackType.subtitle,
                  trackId: 7,
                ),
              )
              as FcastChangeTrackMessage;
      expect(withId.trackId, 7);
      expect(withId.trackType, FcastTrackType.subtitle);
      final disable =
          roundTrip(
                const FcastChangeTrackMessage(
                  trackType: FcastTrackType.subtitle,
                ),
              )
              as FcastChangeTrackMessage;
      expect(disable.trackId, isNull);
      expect(disable.trackType, FcastTrackType.subtitle);
    });
  });

  group("introductions, companions and errors", () {
    test("SenderIntroduction round-trips the device info", () {
      final result =
          roundTrip(
                const FcastSenderIntroductionMessage(
                  FcastDeviceInfo(
                    displayName: "Amped",
                    appName: "Amped",
                    appVersion: "1.2.3",
                  ),
                ),
              )
              as FcastSenderIntroductionMessage;
      expect(result.deviceInfo.displayName, "Amped");
      expect(result.deviceInfo.appName, "Amped");
      expect(result.deviceInfo.appVersion, "1.2.3");
    });

    test("ReceiverIntroduction round-trips the device info", () {
      final result =
          roundTrip(
                const FcastReceiverIntroductionMessage(
                  FcastDeviceInfo(displayName: "TV"),
                ),
              )
              as FcastReceiverIntroductionMessage;
      expect(result.deviceInfo.displayName, "TV");
      expect(result.deviceInfo.appName, isNull);
      expect(result.deviceInfo.appVersion, isNull);
    });

    test("empty DeviceInfo fields survive the round trip", () {
      final result =
          roundTrip(
                const FcastSenderIntroductionMessage(FcastDeviceInfo()),
              )
              as FcastSenderIntroductionMessage;
      expect(result.deviceInfo.displayName, isNull);
      expect(result.deviceInfo.appName, isNull);
      expect(result.deviceInfo.appVersion, isNull);
    });

    test("CompanionHelloRequest round-trips", () {
      expect(
        roundTrip(const FcastCompanionHelloRequestMessage()),
        isA<FcastCompanionHelloRequestMessage>(),
      );
    });

    test("CompanionHelloResponse round-trips the provider id", () {
      final result =
          roundTrip(
                const FcastCompanionHelloResponseMessage(providerId: 42),
              )
              as FcastCompanionHelloResponseMessage;
      expect(result.providerId, 42);
    });

    test("Error round-trips kind and packet number", () {
      final result =
          roundTrip(
                const FcastErrorMessage(
                  kind: FcastErrorKind.unsupportedFormat,
                  packetNum: 17,
                ),
              )
              as FcastErrorMessage;
      expect(result.kind, FcastErrorKind.unsupportedFormat);
      expect(result.packetNum, 17);
    });

    test("Error round-trips without a kind or packet number", () {
      final result =
          roundTrip(const FcastErrorMessage(kind: null)) as FcastErrorMessage;
      expect(result.kind, isNull);
      expect(result.packetNum, isNull);
    });
  });

  group("tracks", () {
    test("TracksAvailable round-trips the catalog in order", () {
      final result =
          roundTrip(
                const FcastTracksAvailableMessage([
                  FcastMediaTrack(id: 1, iso639: "und", title: "Video"),
                  FcastMediaTrack(id: 2, iso639: "eng", title: "Audio en"),
                  FcastMediaTrack(id: 3, iso639: "eng", title: "English"),
                ]),
              )
              as FcastTracksAvailableMessage;
      expect(result.tracks.length, 3);
      expect(result.tracks[0].id, 1);
      expect(result.tracks[0].iso639, "und");
      expect(result.tracks[0].title, "Video");
      expect(result.tracks[1].id, 2);
      expect(result.tracks[2].title, "English");
    });

    test("a track without an id round-trips", () {
      final result =
          roundTrip(
                const FcastTracksAvailableMessage([
                  FcastMediaTrack(iso639: "und"),
                ]),
              )
              as FcastTracksAvailableMessage;
      expect(result.tracks.single.id, isNull);
      expect(result.tracks.single.iso639, "und");
      expect(result.tracks.single.title, isNull);
    });
  });

  group("unknown and malformed packets", () {
    test("an unmodeled union type decodes to unknown", () {
      // Hand-build a Packet whose payload_type is queueInsert — a valid
      // type this codec does not model.
      final b = fb.Builder();
      b.startTable(0);
      final payload = b.endTable();
      b.startTable(2);
      b.addUint8(0, FcastMessageType.queueInsert.value);
      b.addOffset(1, payload);
      b.finish(b.endTable());
      final result = unpackFcastMessage(b.buffer);
      expect(result, isA<FcastUnknownMessage>());
      expect(
        (result as FcastUnknownMessage).type,
        FcastMessageType.queueInsert.value,
      );
    });

    test("packing an unknown message is refused", () {
      expect(
        () => packFcastMessage(const FcastUnknownMessage(9)),
        throwsArgumentError,
      );
    });

    test("a missing required field decodes to unknown", () {
      // A Load whose MediaItem lacks the required source_url.
      final b = fb.Builder();
      final container = b.writeString("video/mp4");
      b.startTable(11);
      b.addOffset(0, container);
      final item = b.endTable();
      b.startTable(2);
      b.addUint8(0, 1); // MediaSource.Single
      b.addOffset(1, item);
      final load = b.endTable();
      b.startTable(2);
      b.addUint8(0, FcastMessageType.load.value);
      b.addOffset(1, load);
      b.finish(b.endTable());
      expect(unpackFcastMessage(b.buffer), isA<FcastUnknownMessage>());
    });

    test("an empty buffer does not masquerade as a valid message", () {
      // The session catches whatever this throws and ignores the packet;
      // the contract is only that it never returns a real message.
      expect(() => unpackFcastMessage(Uint8List(0)), throwsRangeError);
    });
  });
}
