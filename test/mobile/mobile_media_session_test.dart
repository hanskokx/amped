import "dart:io";
import "dart:typed_data";

import "package:amped/src/mobile/mobile_media_session.dart";
import "package:audio_service/audio_service.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  late Directory folder;
  late AmpedAudioHandler handler;
  late MobileMediaSession session;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp("media_session");
    handler = AmpedAudioHandler();
    session = MobileMediaSession(
      handler,
      artFolder: () async => folder,
      stopDelay: const Duration(milliseconds: 20),
    );
  });
  tearDown(() async {
    await session.dispose();
    await folder.delete(recursive: true);
  });

  Map<String, Object?> info(
    String title, {
    Object? track,
    String state = "playing",
    int? duration = 200,
    int elapsed = 0,
  }) => {
    "track": track ?? title,
    "state": state,
    "title": title,
    "artist": "Artist",
    "album": "Album",
    "duration": duration,
    "elapsed": elapsed,
  };

  test("the controls show the track, its state and where it is", () async {
    await session.setNowPlaying(info("One", elapsed: 12));
    final item = handler.mediaItem.value!;
    expect(item.title, "One");
    expect(item.artist, "Artist");
    expect(item.duration, const Duration(seconds: 200));
    final state = handler.playbackState.value;
    expect(state.playing, isTrue);
    expect(state.updatePosition, const Duration(seconds: 12));
    expect(state.controls, contains(MediaControl.pause));
    expect(state.systemActions, contains(MediaAction.seek));

    await session.setNowPlaying(info("One", state: "paused", elapsed: 12));
    expect(handler.playbackState.value.playing, isFalse);
    expect(handler.playbackState.value.controls, contains(MediaControl.play));
  });

  test("a stream has nothing to seek in", () async {
    await session.setNowPlaying(info("Radio", duration: 0));
    expect(handler.mediaItem.value!.duration, isNull);
    expect(handler.playbackState.value.systemActions, isEmpty);
  });

  test("the cover goes along as a file, and not to the next track", () async {
    await session.setNowPlaying(info("One"));
    await session.setArtwork(Uint8List.fromList([1, 2, 3]));
    final art = handler.mediaItem.value!.artUri!;
    expect(await File.fromUri(art).readAsBytes(), [1, 2, 3]);

    // A pause keeps it.
    await session.setNowPlaying(info("One", state: "paused"));
    expect(handler.mediaItem.value!.artUri, art);

    await session.setNowPlaying(info("Two"));
    expect(handler.mediaItem.value!.artUri, isNull);

    await session.setArtwork(Uint8List.fromList([4, 5, 6]));
    expect(handler.mediaItem.value!.artUri, isNot(art));
  });

  test(
    "a track announced as stopped before it starts keeps its cover",
    () async {
      // The cover is on its way when the track is announced as playing.
      await session.setNowPlaying(info("One", state: "stopped"));
      final cover = session.setArtwork(Uint8List.fromList([7]));
      await session.setNowPlaying(info("One"));
      await cover;
      expect(handler.mediaItem.value!.artUri, isNotNull);
      expect(handler.playbackState.value.playing, isTrue);
    },
  );

  test("and so does one whose cover came first", () async {
    await session.setNowPlaying(info("One", state: "stopped"));
    await session.setArtwork(Uint8List.fromList([7]));
    await session.setNowPlaying(info("One"));
    expect(handler.mediaItem.value!.artUri, isNotNull);
  });

  test("a title that changes within a track keeps its cover", () async {
    await session.setNowPlaying(info("One", track: 1));
    await session.setArtwork(Uint8List.fromList([7]));
    await session.setNowPlaying(info("One, retagged", track: 1));
    expect(handler.mediaItem.value!.title, "One, retagged");
    expect(handler.mediaItem.value!.artUri, isNotNull);
  });

  test("only a few covers are kept", () async {
    for (var i = 0; i < 6; i++) {
      await session.setNowPlaying(info("Track $i"));
      await session.setArtwork(Uint8List.fromList([i]));
    }
    expect(folder.listSync(), hasLength(3));
  });

  test("a passing stop does not end the service; a lasting one does", () async {
    await session.setNowPlaying(info("One"));
    await session.setNowPlaying(info("One", state: "stopped"));
    await session.setNowPlaying(info("Two"));
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(handler.playbackState.value.playing, isTrue);

    await session.setNowPlaying(info("Two", state: "stopped"));
    await Future<void>.delayed(const Duration(milliseconds: 60));
    expect(
      handler.playbackState.value.processingState,
      AudioProcessingState.idle,
    );
  });

  test("the system's buttons reach the player", () async {
    final commands = <(String, double?)>[];
    handler.onCommand = (command, {position}) =>
        commands.add((command, position));
    await handler.play();
    await handler.pause();
    await handler.skipToNext();
    await handler.skipToPrevious();
    await handler.seek(const Duration(milliseconds: 1500));
    expect(commands, [
      ("play", null),
      ("pause", null),
      ("next", null),
      ("previous", null),
      ("seek", 1.5),
    ]);
  });
}
