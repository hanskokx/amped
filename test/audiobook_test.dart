import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped/src/player/video_engine.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

class _FakeAudio extends AudioEngine {
  final List<String> played = [];

  @override
  Future<Duration?> play(
    String location, {
    required double volume,
    required double speed,
    required VoidCallback onFinished,
    Duration? crossfade,
  }) async {
    played.add(location);
    return const Duration(seconds: 10);
  }

  @override
  Future<void> stop() async {}
}

class _FakeVideo extends VideoEngine {
  final List<String> played = [];
  final List<Duration> seeks = [];

  @override
  bool get active => false;

  @override
  Size? get videoSize => null;

  @override
  final ValueNotifier<int?> textureId = ValueNotifier(null);

  @override
  Future<String?> extractAudio(String location) async => null;

  @override
  Future<Duration?> play(
    String location, {
    required double volume,
    required double speed,
    required VoidCallback onFinished,
  }) async {
    played.add(location);
    return const Duration(minutes: 30);
  }

  @override
  Duration get position => Duration.zero;

  @override
  void setVolume(double volume) {}

  @override
  void setSpeed(double speed) {}

  @override
  void setPaused(bool paused) {}

  @override
  void seek(Duration position) => seeks.add(position);

  @override
  Future<void> stop() async {}
}

void main() {
  group("playing", () {
    late _FakeAudio audio;
    late _FakeVideo video;

    setUp(() {
      audio = _FakeAudio();
      video = _FakeVideo();
      SourceLocation.resolver = (location) async => "https://srv/signed";
      addTearDown(() => SourceLocation.resolver = null);
    });

    test("an m4b of a source plays in the video engine from its address, "
        "resuming where it was left", () async {
      final player = PlayerAssembly.create(
        store: MemoryKeyValueStore(),
        engine: audio,
        video: video,
      );
      addTearDown(player.stop);
      await player.playlist.add([SourceLocation.build("abs", "book1|f2.m4b")]);
      player.resumeOffer = (entry) async => const Duration(minutes: 12);
      await player.playIndex(0);
      expect(video.played, ["https://srv/signed"]);
      expect(player.videoSoundOnly.value, isTrue);
      expect(audio.played, isEmpty);
      expect(video.seeks, [const Duration(minutes: 12)]);
      expect(player.elapsedSec, 720);
    });

    test("a local file is offered where it was left, and reports how far it "
        "got", () async {
      final player = PlayerAssembly.create(
        store: MemoryKeyValueStore(),
        engine: audio,
        video: video,
      );
      addTearDown(player.stop);
      await player.playlist.add(["/books/dune.mp3"]);
      final offered = <String>[];
      player.keepsPlace = (location) => location.startsWith("/books/");
      player.resumeOffer = (entry) async {
        offered.add(entry.location);
        return null;
      };
      final reported = <String>[];
      player.progressReporter = (
        entry,
        position,
        length, {
        required finished,
      }) => reported.add(entry.location);
      await player.playIndex(0);
      player.playlist.currentEntry!.duration = const Duration(seconds: 10);
      player.stop();
      expect(offered, ["/books/dune.mp3"]);
      expect(reported, ["/books/dune.mp3"]);
    });

    test("an mp3 of a source stays with the audio engine", () async {
      final player = PlayerAssembly.create(
        store: MemoryKeyValueStore(),
        engine: audio,
        video: video,
      );
      addTearDown(player.stop);
      await player.playlist.add([SourceLocation.build("abs", "book1|f2.mp3")]);
      await player.playIndex(0);
      expect(video.played, isEmpty);
      expect(audio.played, hasLength(1));
    });
  });
}
