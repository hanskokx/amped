import "dart:io";

import "package:amped/src/mobile/device_bridge.dart";
import "package:amped/src/mobile/device_music.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

class _Bridge extends DeviceBridge {
  bool allowed = true;
  List<Map<String, Object?>> songs = [];
  String? exported;
  ({bool audio, bool video})? accessAsked;

  @override
  Future<bool> musicAccess() async => allowed;
  @override
  Future<List<Map<String, Object?>>> musicSongs() async => songs;
  @override
  Future<String?> musicExport(String id, String folder) async => exported;

  @override
  Future<bool> mediaAccess({bool audio = true, bool video = false}) async {
    accessAsked = (audio: audio, video: video);
    return true;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() {
    Playlist.soLoudPlaysSystemAudio = true;
  });
  tearDown(() => Playlist.soLoudPlaysSystemAudio = false);

  Map<String, Object?> song(String id, String title) => {
    "id": id,
    "title": title,
    "artist": "Band",
    "duration": 61000,
    "track": 0,
  };

  group("the iOS Music library", () {
    late _Bridge bridge;
    late MusicAppLibrary music;

    setUp(() {
      bridge = _Bridge()..songs = [song("1", "One")];
      music = MusicAppLibrary(bridge, exportFolder: () async => "/tmp/x");
    });

    test("is read once allowed, as source tracks", () async {
      await music.load();
      final track = music.library.tracks.single;
      expect(track.path, SourceLocation.build(musicSourceId, "1"));
      expect(track.title, "One");
      expect(track.duration, const Duration(seconds: 61));
      expect(track.trackNumber, isNull);
    });

    test("is left alone when refused", () async {
      bridge.allowed = false;
      await music.load();
      expect(music.allowed, isFalse);
      expect(music.library.isEmpty, isTrue);
    });

    test("is read again when the system says it changed", () async {
      await music.load();
      bridge.songs = [song("2", "Two")];
      bridge.onMusicChanged!();
      await pumpEventQueue();
      expect(music.library.tracks.single.title, "Two");
    });

    test("says so for a song that can't be read", () async {
      await expectLater(
        music.resolve("1"),
        throwsA(isA<RemoteAuthException>()),
      );
      bridge.exported = "/tmp/x/1.m4a";
      expect(await music.resolve("1"), "/tmp/x/1.m4a");
    });
  });

  group("Android folders", () {
    late Directory root;
    late FolderMusic music;

    setUp(() async {
      root = await Directory.systemTemp.createTemp("folders");
      for (final name in [
        "Rock/a.mp3",
        "Rock/live/b.m4a",
        "Rock/cover.jpg",
        "Rock/.hidden/c.mp3",
        "Rock/clip.mp4",
        "Jazz/d.flac",
      ]) {
        await File("${root.path}/$name").create(recursive: true);
      }
      music = FolderMusic(
        store: MemoryKeyValueStore(),
        _Bridge(),
        library: MediaLibrary(
          accepts: (path) => !path.endsWith(".jpg") && !path.endsWith(".mp4"),
          readTags: (files) async => [for (final f in files) TrackTags(f)],
        ),
        videos: MediaLibrary.videos(
          readTags: (files) async => [for (final f in files) TrackTags(f)],
        ),
      );
    });
    tearDown(() async {
      music.dispose();
      await root.delete(recursive: true);
    });

    List<String> names(String folder) => [
      for (final track in music.libraryOf(folder).tracks)
        track.path.substring(root.path.length + 1),
    ];

    test("each folder is a source of its own tracks", () async {
      final rock = "${root.path}/Rock";
      await music.add(rock);
      await music.add("${root.path}/Jazz");
      expect(names(rock), containsAll(["Rock/a.mp3", "Rock/live/b.m4a"]));
      expect(names(rock), isNot(contains("Jazz/d.flac")));
    });

    test("a rescan finds what came and went", () async {
      final jazz = "${root.path}/Jazz";
      await music.add(jazz);
      await File("$jazz/e.mp3").create();
      await File("$jazz/d.flac").delete();
      await music.rescan();
      expect(names(jazz), ["Jazz/e.mp3"]);
    });

    test("removing a folder forgets its tracks alone", () async {
      await music.add("${root.path}/Rock");
      await music.add("${root.path}/Jazz");
      await music.remove("${root.path}/Rock");
      expect(music.folders, ["${root.path}/Jazz"]);
      expect(music.library.tracks, hasLength(1));
    });

    test("adding a folder to the playlist takes what plays", () async {
      final files = await playableFilesIn("${root.path}/Rock");
      expect(
        [for (final f in files) f.substring(root.path.length + 1)],
        ["Rock/a.mp3", "Rock/live/b.m4a"],
      );
    });

    test("a folder of videos keeps its videos beside its audio", () async {
      final rock = "${root.path}/Rock";
      await music.add(rock, kind: FolderKind.videos);
      // The audio library takes none of it.
      expect(music.library.tracks, isEmpty);
      expect(
        [
          for (final track in music.videoLibraryOf(rock).tracks)
            track.path.substring(root.path.length + 1),
        ],
        ["Rock/clip.mp4"],
      );
    });

    test("a mixed folder lists audio and videos apart", () async {
      final rock = "${root.path}/Rock";
      await music.add(rock);
      expect(names(rock), containsAll(["Rock/a.mp3", "Rock/live/b.m4a"]));
      expect(
        [
          for (final track in music.videoLibraryOf(rock).tracks)
            track.path.substring(root.path.length + 1),
        ],
        ["Rock/clip.mp4"],
      );
    });

    test("removing a folder takes its videos away too", () async {
      final rock = "${root.path}/Rock";
      await music.add(rock);
      await music.remove(rock);
      expect(music.folders, isEmpty);
      expect(music.videoLibraryOf(rock).tracks, isEmpty);
    });

    test("starting up asks only for what the folders take", () async {
      final store = MemoryKeyValueStore();
      final bridge = _Bridge();
      final saved = FolderMusic(
        store: store,
        _Bridge(),
        library: MediaLibrary(readTags: (files) async => const []),
        videos: MediaLibrary.videos(
          readTags: (files) async => const [],
        ),
      );
      await saved.add("${root.path}/Rock", kind: FolderKind.videos);
      saved.dispose();

      final again = FolderMusic(
        store: store,
        bridge,
        library: MediaLibrary(readTags: (files) async => const []),
        videos: MediaLibrary.videos(readTags: (files) async => const []),
      );
      addTearDown(again.dispose);
      await again.load();
      // The folder is of videos only: no ask for the audio.
      expect(bridge.accessAsked, (audio: false, video: true));
    });
  });
}
