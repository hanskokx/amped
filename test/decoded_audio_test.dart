import "dart:io";

import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped/src/player/video_engine.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_playlist/amped_playlist.dart";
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

/// Decodes to "<location>.wav" and never shows a picture.
class _FakeDecoder extends VideoEngine {
  final List<String> extracted = [];
  final List<String> opened = [];
  final List<Duration> seeks = [];

  /// What [play] answers: null for a file it cannot play.
  Duration? length;

  @override
  bool get active => false;

  @override
  Size? get videoSize => null;

  @override
  final ValueNotifier<int?> textureId = ValueNotifier(null);

  @override
  Future<String?> extractAudio(String location) async {
    extracted.add(location);
    return "$location.wav";
  }

  @override
  Future<Duration?> play(
    String location, {
    required double volume,
    required double speed,
    required VoidCallback onFinished,
  }) async {
    opened.add(location);
    return length;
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

/// A first Ogg page whose packet starts with [packet].
List<int> _ogg(List<int> packet) => [
  ..."OggS".codeUnits,
  ...List.filled(22, 0),
  1, // One segment,
  packet.length,
  ...packet,
];

void main() {
  late Directory dir;
  late _FakeAudio audio;
  late _FakeDecoder decoder;
  late PlayerState player;

  String file(String name, [List<int> bytes = const []]) =>
      (File("${dir.path}/$name")..writeAsBytesSync(bytes)).path;

  setUp(() {
    dir = Directory.systemTemp.createTempSync("decoded_audio_test");
    audio = _FakeAudio();
    decoder = _FakeDecoder();
    player = PlayerAssembly.create(
      store: MemoryKeyValueStore(),
      engine: audio,
      video: decoder,
    );
  });

  tearDown(() {
    player.stop();
    dir.deleteSync(recursive: true);
  });

  test("formats SoLoud cannot decode are told by extension", () {
    for (final name in [
      "a.ape",
      "a.MPC",
      "a.wv",
      "a.tta",
      "a.tak",
      "a.spx",
    ]) {
      expect(Playlist.isAudio(name), isTrue, reason: name);
      expect(Playlist.needsDecoder(name), isTrue, reason: name);
    }
    for (final name in ["a.mp3", "a.wav", "a.flac", "a.opus", "a.txt"]) {
      expect(Playlist.needsDecoder(name), isFalse, reason: name);
    }
  });

  test("OptimFROG is not taken: the media engine cannot decode it", () {
    expect(Playlist.isAudio("a.ofr"), isFalse);
    expect(Playlist.needsDecoder("a.ofr"), isFalse);
  });

  test("Ogg Speex and Ogg FLAC are told from Vorbis by content", () {
    final speex = file("s.ogg", _ogg("Speex   ".codeUnits));
    final flac = file("f.oga", _ogg([0x7f, ..."FLAC".codeUnits]));
    final vorbis = file("v.ogg", _ogg([1, ..."vorbis".codeUnits]));
    final opus = file("o.oga", _ogg("OpusHead".codeUnits));
    expect(Playlist.needsDecoder(speex), isTrue);
    expect(Playlist.needsDecoder(flac), isTrue);
    expect(Playlist.needsDecoder(vorbis), isFalse);
    expect(Playlist.needsDecoder(opus), isFalse);
    expect(Playlist.needsDecoder("${dir.path}/missing.ogg"), isFalse);
  });

  test("the playlist takes them, also from folders", () async {
    final ape = file("a.ape");
    final mp3 = file("b.mp3");
    final playlist = Playlist();
    await playlist.add([dir.path]);
    expect(playlist.entries.map((e) => e.location), [ape, mp3]);
  });

  test("they play decoded, with no picture", () async {
    final ape = file("a.ape");
    final mp3 = file("b.mp3");
    await player.playlist.add([ape, mp3]);
    await player.playIndex(0);
    expect(decoder.extracted, [ape]);
    expect(audio.played, ["$ape.wav"]);
    expect(decoder.opened, isEmpty);
    expect(player.videoPlaying, isFalse);
    expect(player.playing, isTrue);
    await player.playIndex(1);
    expect(decoder.extracted, [ape]);
    expect(audio.played.last, mp3);
  });

  test("Ogg FLAC plays decoded; Vorbis stays with SoLoud", () async {
    final flac = file("f.oga", _ogg([0x7f, ..."FLAC".codeUnits]));
    final vorbis = file("v.ogg", _ogg([1, ..."vorbis".codeUnits]));
    await player.playlist.add([flac, vorbis]);
    await player.playIndex(0);
    expect(audio.played, ["$flac.wav"]);
    await player.playIndex(1);
    expect(audio.played.last, vorbis);
  });

  test("without a decoder they are skipped", () async {
    final ape = file("a.ape");
    final mp3 = file("b.mp3");
    final bare = PlayerAssembly.create(
      store: MemoryKeyValueStore(),
      engine: audio,
    );
    await bare.playlist.add([ape, mp3]);
    await bare.playIndex(0);
    // The next one starts in the background.
    await pumpEventQueue();
    expect(audio.played, [mp3]);
    bare.stop();
  });

  group("AAC on a computer", () {
    /// A file of [bytes] bytes, sparse where the file system allows it.
    String sized(String name, int bytes) {
      final path = file(name);
      File(path).openSync(mode: FileMode.write)
        ..truncateSync(bytes)
        ..closeSync();
      return path;
    }

    setUp(() => decoder.length = const Duration(hours: 9));

    test("an m4b plays in the video engine from its file and seeks", () async {
      final book = file("book.m4b");
      await player.playlist.add([book]);
      await player.playIndex(0);
      expect(decoder.opened, [book]);
      expect(decoder.extracted, isEmpty);
      expect(audio.played, isEmpty);
      expect(player.playing, isTrue);
      player.seekTo(const Duration(hours: 4));
      expect(decoder.seeks, [const Duration(hours: 4)]);
      player.seekBy(const Duration(seconds: 5));
      expect(decoder.seeks.last, const Duration(hours: 4, seconds: 5));
      player.pause();
      expect(player.paused, isTrue);
      player.pause();
      expect(player.playing, isTrue);
      expect(player.paused, isFalse);
      expect(decoder.opened, [book]);
    });

    test("a song is decoded, so it keeps the equalizer", () async {
      final song = file("song.m4a");
      final raw = file("raw.aac");
      await player.playlist.add([song, raw]);
      await player.playIndex(0);
      await player.playIndex(1);
      expect(decoder.extracted, [song, raw]);
      expect(audio.played, ["$song.wav", "$raw.wav"]);
      expect(decoder.opened, isEmpty);
    });

    test("a long m4a plays in the video engine, not decoded to disk", () async {
      final book = sized("book.m4a", MediaFiles.longSystemAudioBytes + 1);
      await player.playlist.add([book]);
      await player.playIndex(0);
      expect(decoder.opened, [book]);
      expect(decoder.extracted, isEmpty);
    });

    test("the playlist takes them from a folder", () async {
      final paths = [file("a.aac"), file("b.m4a"), file("c.m4b")];
      final playlist = Playlist();
      await playlist.add([dir.path]);
      expect(playlist.entries.map((e) => e.location), paths);
    });

    test("a phone's SoLoud plays them itself", () {
      MediaFiles.soLoudPlaysSystemAudio = true;
      addTearDown(() => MediaFiles.soLoudPlaysSystemAudio = false);
      for (final name in ["a.m4a", "a.m4b", "a.aac"]) {
        expect(Playlist.needsDecoder(name), isFalse, reason: name);
        expect(Playlist.playsInVideoEngine(name), isFalse, reason: name);
      }
    });
  });
}
