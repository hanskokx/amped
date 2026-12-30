import "dart:convert";
import "dart:io";

import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped/src/player/video_engine.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

class _Share implements RemoteFileSystem {
  _Share(this.content);

  final String content;
  int closed = 0;

  @override
  Future<List<RemoteEntry>> list(String path) async => const [];

  @override
  Future<void> download(
    String path,
    File destination, {
    void Function(int received, int? total)? onProgress,
  }) async => throw StateError("a stream is not a download");

  @override
  Future<int> size(String path) async {
    if (path != "/s/movie.mp4") throw const RemoteFileException("Not found");
    return content.length;
  }

  @override
  Stream<List<int>> openRead(String path, int start, [int? end]) async* {
    yield utf8.encode(content.substring(start, end));
  }

  @override
  Future<void> close() async => closed++;
}

class _Video extends VideoEngine {
  final List<String> played = [];

  @override
  bool active = false;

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
    active = true;
    return const Duration(seconds: 10);
  }

  @override
  Duration get position => Duration.zero;

  @override
  void setPaused(bool paused) {}

  @override
  void seek(Duration position) {}

  @override
  void setVolume(double volume) {}

  @override
  void setSpeed(double speed) {}

  @override
  Future<void> stop() async => active = false;
}

class _Audio extends AudioEngine {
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

void main() {
  group("on a share", () {
    late _Share share;
    late RemoteFiles remote;

    setUp(() {
      share = _Share("0123456789");
      remote = RemoteFiles(
        factories: {
          for (final scheme in RemoteScheme.values)
            scheme: (location) async => share,
        },
      );
    });

    tearDown(() => remote.dispose());

    test("the player streams a video from a share, with no copy", () async {
      final video = _Video();
      final audio = _Audio();
      final player = PlayerAssembly.create(
        store: MemoryKeyValueStore(),
        engine: audio,
        video: video,
        remoteFiles: remote,
      );
      addTearDown(player.stop);
      await player.playlist.add(["smb://nas/s/movie.mp4"]);
      await player.playIndex(0);
      expect(video.played, hasLength(1));
      expect(video.played.single, startsWith("http://127.0.0.1:"));
      expect(player.buffering.value, isNull);
      expect(player.playing, isTrue);
    });
  });
}
