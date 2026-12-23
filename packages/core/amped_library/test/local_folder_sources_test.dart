import "dart:io";

import "package:amped_library/amped_library.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

class _Credentials implements RemoteCredentialStore {
  @override
  Future<RemoteLogin?> read(String server) async => null;

  @override
  Future<void> write(String server, RemoteLogin login) async {}

  @override
  Future<void> delete(String server) async {}
}

void main() {
  late Directory dir;
  late MediaLibrary local;
  late MediaLibrary videos;
  late WatchFolders folders;
  late MemoryTagCache cache;
  late LibrarySourceManager manager;

  String file(String path) {
    final created = File("${dir.path}/$path")..createSync(recursive: true);
    return created.path;
  }

  Future<List<TrackTags?>> read(List<String> files) async => [
    for (final f in files) TrackTags(f, duration: const Duration(hours: 1)),
  ];

  setUp(() async {
    dir = Directory.systemTemp.createTempSync("typed_test");
    final store = MemoryKeyValueStore();
    local = MediaLibrary(readTags: read);
    videos = MediaLibrary.videos(readTags: read);
    folders = WatchFolders(store: store, library: local, videos: videos);
    cache = MemoryTagCache();
    manager = LibrarySourceManager(
      store: store,
      local: local,
      localVideos: videos,
      folders: folders,
      progressStore: () => cache,
      credentials: _Credentials(),
    );
    await manager.restore();
  });

  tearDown(() {
    manager.dispose();
    folders.dispose();
    local.dispose();
    videos.dispose();
    dir.deleteSync(recursive: true);
  });

  Future<void> addEach() async {
    for (final (path, kind) in [
      ("music/song.mp3", FolderKind.music),
      ("books/The Book/1.mp3", FolderKind.audiobooks),
      ("pods/Show/e1.mp3", FolderKind.podcasts),
      ("films/Heat.mkv", FolderKind.movies),
      ("tv/Lost/Season 1/1x01.mkv", FolderKind.shows),
    ]) {
      file(path);
      await folders.add("${dir.path}/${path.split("/").first}", kind: kind);
    }
    await Future<void>.delayed(const Duration(milliseconds: 400));
  }

  LibrarySource? source(String id) => manager
      .sections(localLabel: "Local")
      .expand((section) => section.sources)
      .where((source) => source.id == id)
      .firstOrNull;

  test("each kind of folder has its own place", () async {
    await addEach();
    List<String?> albums(String id) => [
      for (final t in source(id)!.library!.tracks) t.album,
    ];
    expect(albums(localSourceId), [null]);
    expect(
      source(localSourceId)!.library!.tracks.single.path,
      contains("song"),
    );
    expect(albums(localBooksSourceId), ["The Book"]);
    expect(source(localBooksSourceId)!.audiobooks, isTrue);
    expect(albums(localPodcastsSourceId), ["Show"]);
    expect(source(localPodcastsSourceId)!.podcast, isTrue);
    expect(source("videos:local:movies")!.library!.tracks, hasLength(1));
    expect(source("videos:local:shows")!.library!.tracks.single.artist, "Lost");
    expect(source("videos:local"), isNull);
    expect(manager.allShows.tracks.single.album, "Season 1");
  });

  test("without typed folders the local source is the local library", () async {
    file("plain/song.mp3");
    await folders.add("${dir.path}/plain");
    expect(source(localSourceId)!.library, same(local));
    expect(source(localBooksSourceId), isNull);
  });

  test("a local book keeps and shows how far it was heard", () async {
    await addEach();
    final path = "${dir.path}/books/The Book/1.mp3";
    await manager.saveProgress(
      path,
      const Duration(minutes: 30),
      const Duration(hours: 1),
    );
    expect(manager.isBook(path), isTrue);
    expect(await manager.resumePosition(path), const Duration(minutes: 30));
    expect(source(localBooksSourceId)!.library!.tracks.single.progress, 0.5);

    await manager.markPlayed([path], played: true);
    expect(await manager.resumePosition(path), isNull);
    expect(source(localBooksSourceId)!.library!.tracks.single.progress, 1);
  });

  test("a music file keeps no progress", () async {
    await addEach();
    final path = "${dir.path}/music/song.mp3";
    await manager.saveProgress(
      path,
      const Duration(minutes: 30),
      const Duration(hours: 1),
    );
    expect(await manager.resumePosition(path), isNull);
  });
}
