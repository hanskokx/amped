import "dart:convert";
import "dart:io";

import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/foundation.dart";
import "package:flutter_test/flutter_test.dart";

/// A share kept in memory: folders end in a slash.
class _FakeShare implements RemoteFileSystem {
  _FakeShare(this.files);

  final Map<String, String> files;
  bool closed = false;

  @override
  Future<List<RemoteEntry>> list(String path) async {
    final prefix = path.endsWith("/") ? path : "$path/";
    final names = <String, bool>{};
    for (final file in files.keys) {
      if (!file.startsWith(prefix)) continue;
      final rest = file.substring(prefix.length);
      final slash = rest.indexOf("/");
      names[slash < 0 ? rest : rest.substring(0, slash)] = slash >= 0;
    }
    if (names.isEmpty) throw const RemoteFileException("No such folder");
    return [
      for (final entry in names.entries)
        RemoteEntry(entry.key, isDirectory: entry.value),
    ];
  }

  @override
  Future<void> download(
    String path,
    File destination, {
    void Function(int received, int? total)? onProgress,
  }) async {
    final content = files[path];
    if (content == null) throw const RemoteFileException("Not found");
    await destination.writeAsString(content);
    onProgress?.call(content.length, content.length);
  }

  @override
  Future<int> size(String path) async {
    final content = files[path];
    if (content == null) throw const RemoteFileException("Not found");
    return content.length;
  }

  @override
  Stream<List<int>> openRead(String path, int start, [int? end]) async* {
    final content = files[path];
    if (content == null) throw const RemoteFileException("Not found");
    yield utf8.encode(content.substring(start, end));
  }

  @override
  Future<void> close() async => closed = true;
}

class _RecordingEngine extends AudioEngine {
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
    return null;
  }

  @override
  Future<void> stop() async {}
}

void main() {
  late Directory cache;
  late _FakeShare share;
  late List<RemoteLocation> connections;
  late RemoteFiles remote;

  setUp(() {
    cache = Directory.systemTemp.createTempSync("amped_remote_test");
    share = _FakeShare({
      "/Music Videos/b.mp4": "b",
      "/Music Videos/a.mp3": "a",
      "/Music Videos/notes.txt": "x",
      "/Music Videos/Live/c.flac": "c",
      "/Music Videos/set.m3u":
          "#EXTM3U\n#EXTINF:12,Opening\na.mp3\nLive\\c.flac\n"
          "/Elsewhere/d.ogg\nhttp://station.example/live\n",
    });
    connections = [];
    remote = RemoteFiles(
      cacheDirectory: cache,
      factories: {
        for (final scheme in RemoteScheme.values)
          scheme: (location) async {
            connections.add(location);
            return share;
          },
      },
    );
  });

  tearDown(() => cache.deleteSync(recursive: true));

  group("progress", () {
    test("the player shows buffering while it fetches", () async {
      final engine = _RecordingEngine();
      final player = PlayerAssembly.create(
        store: MemoryKeyValueStore(),
        engine: engine,
        remoteFiles: remote,
      );
      final shown = <RemoteProgress?>[];
      player.buffering.addListener(() => shown.add(player.buffering.value));
      await player.playlist.add(["smb://nas/Music%20Videos/a.mp3"]);
      await player.playIndex(0);
      expect(shown.first, isNotNull);
      expect(shown.last, isNull);
      expect(player.buffering.value, isNull);
    });
  });

  test("the player plays a copy of a track on a share", () async {
    final engine = _RecordingEngine();
    final player = PlayerAssembly.create(
      store: MemoryKeyValueStore(),
      engine: engine,
      remoteFiles: remote,
    );
    await player.playlist.add(["smb://nas/Music%20Videos/a.mp3"]);
    await player.playIndex(0);
    expect(engine.played, hasLength(1));
    expect(File(engine.played.single).readAsStringSync(), "a");
  });
}
