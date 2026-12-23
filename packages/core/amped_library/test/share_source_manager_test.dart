import "dart:async";
import "dart:io";

import "package:amped_downloads/amped_downloads.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

import "fake_share.dart";

class _Credentials implements RemoteCredentialStore {
  final Map<String, RemoteLogin> logins = {};

  @override
  Future<RemoteLogin?> read(String server) async => logins[server];

  @override
  Future<void> write(String server, RemoteLogin login) async =>
      logins[server] = login;

  @override
  Future<void> delete(String server) async => logins.remove(server);
}

class _Fetcher implements Downloader {
  @override
  Future<int> fetch(
    Uri url,
    File target, {
    required void Function(int received, int? total) onProgress,
    required bool Function() isCancelled,
  }) async {
    target.writeAsBytesSync([1]);
    return 1;
  }
}

void main() {
  late FakeShare share;
  late _Credentials credentials;
  late MemoryKeyValueStore store;
  late LibrarySourceManager manager;

  LibrarySourceManager managerOf() {
    final created = LibrarySourceManager(
      store: store,
      credentials: credentials,
      local: MediaLibrary(readTags: (files) async => const []),
      localVideos: MediaLibrary.videos(readTags: (files) async => const []),
      remoteFactory: (config, password) => ShareSource(
        config.connection,
        password,
        kind: config.kind,
        factories: share.factories,
      ),
    );
    addTearDown(created.dispose);
    return created;
  }

  setUp(() async {
    share = FakeShare(["/Music/Artist/Album/a.mp3", "/Music/clip.mkv"]);
    credentials = _Credentials();
    store = MemoryKeyValueStore();
    manager = managerOf();
    await manager.restore();
  });

  Future<RemoteSourceConfig> add({
    String name = "NAS",
    String url = "smb://nas/Music",
    FolderKind kind = FolderKind.mixed,
  }) => manager.addShare(
    type: RemoteSourceType.smb,
    name: name,
    url: url,
    user: "ann",
    password: "p@ss",
    kind: kind,
  );

  Future<void> settle() =>
      Future<void>.delayed(const Duration(milliseconds: 400));

  List<LibrarySource> listed() => [
    for (final section in manager.sections(localLabel: "Local"))
      ...section.sources,
  ];

  /// The sources of [config] in the tree, by the section they are in.
  Map<String, LibrarySource> places(RemoteSourceConfig config) => {
    for (final section in manager.sections(localLabel: "Local"))
      for (final source in section.sources)
        if (source.id.contains(config.id)) section.id: source,
  };

  test("saves the address without the login, the password apart", () async {
    final config = await add(url: " smb://ann:p%40ss@nas/Music ");
    expect(config.server, "smb://nas/Music");
    expect(config.user, "ann");
    expect(store.getString("amped.library_sources"), isNot(contains("p@ss")));
    expect(store.getString("amped.library_sources"), isNot(contains("p%40")));
    expect(credentials.logins["source:${config.id}"]?.password, "p@ss");
  });

  test("gives the saved password of a source, for editing it", () async {
    final config = await add();
    expect(await manager.savedPassword(config.id), "p@ss");
    expect(await manager.savedPassword("gone"), isNull);
  });

  test("adds nothing when the check fails", () async {
    share.refuse = const RemoteAuthException("no");
    await expectLater(add(), throwsA(isA<RemoteAuthException>()));
    expect(manager.remotes, isEmpty);
    expect(credentials.logins, isEmpty);
  });

  test("an empty name is the last folder, else the host", () async {
    expect((await add(name: " ")).name, "Music");
    expect((await add(name: "", url: "smb://nas")).name, "nas");
  });

  test("restore brings the source and its kind back", () async {
    final config = await add(kind: FolderKind.audiobooks);
    final restored = managerOf();
    await restored.restore();
    final back = restored.remotes.single;
    expect(
      (back.id, back.type, back.name, back.server, back.user, back.kind),
      (
        config.id,
        RemoteSourceType.smb,
        "NAS",
        "smb://nas/Music",
        "ann",
        FolderKind.audiobooks,
      ),
    );
  });

  test("a source saved without a kind is mixed", () {
    final config = RemoteSourceConfig.fromJson(const {
      "id": "1",
      "type": "webdav",
      "name": "NAS",
      "server": "webdavs://nas/dav",
      "user": "",
    });
    expect(config.kind, FolderKind.mixed);
  });

  test("shareUrl signs a share's item in and nothing else", () async {
    final config = await add();
    final item = SourceLocation.build(config.id, "Artist/Album/a.mp3");
    expect(
      await manager.shareUrl(item),
      "smb://ann:p%40ss@nas/Music/Artist/Album/a.mp3",
    );
    expect(manager.isShareItem(item), isTrue);
    expect(manager.isShareItem("/music/a.mp3"), isFalse);
    expect(await manager.shareUrl("/music/a.mp3"), isNull);
    expect(await manager.shareUrl(SourceLocation.build("gone", "a")), isNull);

    final plex = RemoteSourceConfig(
      id: "plex-1",
      type: RemoteSourceType.plex,
      name: "Plex",
      server: "https://plex.example",
      user: "token",
    );
    await store.setString(
      "amped.library_sources",
      '[{"id":"${plex.id}","type":"plex","name":"Plex",'
          '"server":"${plex.server}","user":"token"}]',
    );
    await manager.restore();
    expect(await manager.shareUrl(SourceLocation.build(plex.id, "1")), isNull);
    expect(manager.isShareItem(SourceLocation.build(plex.id, "1")), isFalse);
  });

  test("a share's items are not downloaded", () async {
    final dir = Directory.systemTemp.createTempSync("amped_share");
    final downloads = DownloadManager(
      store: MemoryKeyValueStore(),
      directory: () async => dir,
      urlOf: (location) async => "http://audio/file",
      downloader: _Fetcher(),
    );
    await downloads.restore();
    addTearDown(() {
      downloads.dispose();
      dir.deleteSync(recursive: true);
    });
    manager.downloads = downloads;
    final config = await add();
    final item = SourceLocation.build(config.id, "Artist/Album/a.mp3");
    expect(manager.canDownload(item), isFalse);
    await manager.download([item]);
    expect(downloads.records, isEmpty);
    expect(manager.canDownload(SourceLocation.build("plex-1", "1")), isTrue);
  });

  test("a downloaded item has no share URL", () async {
    final dir = Directory.systemTemp.createTempSync("amped_share");
    final downloads = DownloadManager(
      store: MemoryKeyValueStore(),
      directory: () async => dir,
      urlOf: (location) async => "http://audio/file",
      downloader: _Fetcher(),
    );
    await downloads.restore();
    addTearDown(() {
      downloads.dispose();
      dir.deleteSync(recursive: true);
    });
    final config = await add();
    final item = SourceLocation.build(config.id, "Artist/Album/a.mp3");
    await downloads.enqueue([
      DownloadRequest(
        location: item,
        title: "a",
        group: config.id,
        groupName: "NAS",
        extension: "mp3",
      ),
    ]);
    await settle();
    manager.downloads = downloads;
    expect(await manager.shareUrl(item), isNull);
  });

  test("remove forgets the login", () async {
    final config = await add();
    await manager.remove(config.id);
    expect(manager.remotes, isEmpty);
    expect(credentials.logins, isEmpty);
  });

  test("a music share is a remote source", () async {
    final config = await add(kind: FolderKind.music);
    expect(places(config).keys, [remoteSectionId]);
    await manager.open(config.id);
    expect(places(config)[remoteSectionId]!.library!.tracks, hasLength(1));
  });

  test("a mixed share's videos are listed once it has some", () async {
    final config = await add();
    expect(places(config).keys, [remoteSectionId]);
    await manager.openVideos(config.id);
    await settle();
    expect(places(config).keys, [videosSectionId, remoteSectionId]);
    expect(places(config)[videosSectionId]!.movies, isTrue);
  });

  test("an audiobooks share is only under audiobooks", () async {
    final config = await add(kind: FolderKind.audiobooks);
    final books = places(config)[audiobooksSectionId]!;
    expect(places(config).keys, [audiobooksSectionId]);
    expect((books.id, books.audiobooks), ("books:${config.id}", true));
    books.onOpen!();
    await settle();
    final track = places(config)[audiobooksSectionId]!.library!.tracks.single;
    expect(manager.isBook(track.path), isTrue);
  });

  test("a podcasts share is only under podcasts", () async {
    final config = await add(kind: FolderKind.podcasts);
    final podcasts = places(config)["podcasts"]!;
    expect(places(config).keys, ["podcasts"]);
    expect(podcasts.podcast, isTrue);
    expect(config.settings, const SourceSettings());
    await manager.open(config.id);
    final track = places(config)["podcasts"]!.library!.tracks.single;
    expect(manager.isPodcast(track.path), isTrue);
  });

  for (final (kind, suffix) in [
    (FolderKind.movies, "movies"),
    (FolderKind.shows, "shows"),
  ]) {
    test("a $suffix share is under videos before it was read", () async {
      final config = await add(kind: kind);
      final video = places(config)[videosSectionId]!;
      expect(places(config).keys, [videosSectionId]);
      expect(video.id, "videos:${config.id}:$suffix");
      expect(video.library!.isEmpty, isTrue);
      expect(manager.remoteOf(video.id)?.id, config.id);
      video.onOpen!();
      await settle();
      expect(
        places(config)[videosSectionId]!.library!.tracks,
        hasLength(1),
      );
    });
  }

  for (final (kind, section) in [
    (FolderKind.movies, videosSectionId),
    (FolderKind.audiobooks, audiobooksSectionId),
  ]) {
    test("a ${kind.name} share that can't be read says why", () async {
      final config = await add(kind: kind);
      share.refuse = const RemoteAuthException("Logon failure");
      share.connections.clear();
      await manager.open(config.id);
      expect(manager.errorOf(config.id)?.english, "Logon failure");
      expect(manager.needsLogin(config.id), isTrue);
      final source = places(config)[section]!;
      expect((source.library, source.needsLogin), (null, true));
      expect(share.connections, hasLength(1));

      share.refuse = null;
      await manager.reload(config.id);
      expect(manager.errorOf(config.id), isNull);
      expect(places(config)[section]!.library!.tracks, hasLength(1));
    });
  }

  test("a refresh sees what was added to each kind", () async {
    for (final (kind, section, file) in [
      (FolderKind.movies, videosSectionId, "/Music/more.mkv"),
      (FolderKind.audiobooks, audiobooksSectionId, "/Music/more.mp3"),
    ]) {
      final config = await add(kind: kind);
      await manager.open(config.id);
      share.add(file);
      await manager.reload(config.id);
      expect(
        places(config)[section]!.library!.tracks,
        hasLength(2),
        reason: kind.name,
      );
      share.add(file.replaceFirst("more", "most"));
      manager.startRefreshing(
        firstAfter: Duration.zero,
        every: const Duration(
          milliseconds: 50,
        ),
      );
      await settle();
      expect(
        places(config)[section]!.library!.tracks,
        hasLength(3),
        reason: kind.name,
      );
      await manager.remove(config.id);
      share = FakeShare(["/Music/Artist/Album/a.mp3", "/Music/clip.mkv"]);
    }
  });

  test("All combines the shares of each kind", () async {
    await add(name: "one", kind: FolderKind.audiobooks);
    await add(name: "two", kind: FolderKind.audiobooks);
    await add(name: "three", kind: FolderKind.music);
    await add(name: "four", kind: FolderKind.movies);
    final all = {for (final source in listed()) source.id: source};
    expect(all.keys, contains(LibrarySourceManager.allBooksSourceId));
    expect(all.keys, isNot(contains(LibrarySourceManager.allPodcastsSourceId)));
    share.connections.clear();
    all[LibrarySourceManager.allMusicSourceId]!.onOpen!();
    await settle();
    // Only the music share is read for all the music.
    expect(share.connections, hasLength(1));
    expect(manager.allMusic.tracks, hasLength(1));
    all[LibrarySourceManager.allBooksSourceId]!.onOpen!();
    await settle();
    expect(manager.allBooks.tracks, isNotEmpty);
  });

  test("changing the kind reads the share again", () async {
    final config = await add(kind: FolderKind.music);
    await manager.open(config.id);
    await manager.edit(config.id, kind: FolderKind.audiobooks);
    await settle();
    expect(manager.remotes.single.kind, FolderKind.audiobooks);
    expect(manager.tagsOf(SourceLocation.build(config.id, "clip.mkv")), isNull);
    expect(places(config).keys, [audiobooksSectionId]);
    expect(places(config)[audiobooksSectionId]!.library!.tracks, hasLength(1));

    await manager.edit(config.id, kind: FolderKind.movies);
    await settle();
    expect(places(config)[videosSectionId]!.library!.tracks, hasLength(1));
    expect(manager.isBook(SourceLocation.build(config.id, "a.mp3")), isFalse);

    final restored = managerOf();
    await restored.restore();
    expect(restored.remotes.single.kind, FolderKind.movies);
  });

  test("a second open of a share waits for the first", () async {
    for (final kind in [
      FolderKind.music,
      FolderKind.movies,
      FolderKind.audiobooks,
    ]) {
      final config = await add(kind: kind);
      final gate = Completer<void>();
      share.gate = gate.future;
      var done = false;
      final first = manager.open(config.id);
      final second = manager.open(config.id).then((_) => done = true);
      await settle();
      expect(done, isFalse, reason: kind.name);
      gate.complete();
      await Future.wait([first, second]);
      share.gate = null;
    }
  });

  test(
    "a connection lost mid-walk changes nothing and notifies none",
    () async {
      share = FakeShare(["/Music/A/1.mp3", "/Music/B/2.mp3"]);
      final notified = <String>[];
      manager.onNewEpisodes = (source, episodes) => notified.add(source);
      final config = await add(kind: FolderKind.podcasts);
      await manager.open(config.id);
      List<TrackTags> tracks() => places(config)["podcasts"]!.library!.tracks;
      share.failures["/Music/B"] = "Can't read 4 from Socket";
      await manager.refreshPodcasts();
      expect(tracks(), hasLength(2));
      share.failures.clear();
      await manager.refreshPodcasts();
      expect(tracks(), hasLength(2));
      expect(notified, isEmpty);
    },
  );

  test("a folder that may not be read is not tried again", () async {
    manager.retryAfter = const Duration(milliseconds: 20);
    for (final kind in [
      FolderKind.music,
      FolderKind.movies,
      FolderKind.audiobooks,
    ]) {
      final config = await add(kind: kind);
      share.failures["/Music"] = "Access is denied.";
      share.connections.clear();
      await manager.open(config.id);
      await settle();
      expect(manager.needsLogin(config.id), isTrue, reason: kind.name);
      expect(share.connections, hasLength(1), reason: kind.name);
      share.failures.clear();
    }
  });

  for (final (from, to, section, count) in [
    (FolderKind.music, FolderKind.podcasts, "podcasts", 2),
    (FolderKind.movies, FolderKind.shows, videosSectionId, 1),
    (FolderKind.audiobooks, FolderKind.movies, videosSectionId, 1),
  ]) {
    test("$from changed to $to while being read is read again", () async {
      share = FakeShare([
        "/Music/A/1.mp3",
        "/Music/B/2.mp3",
        "/Music/clip.mkv",
      ]);
      final config = await add(kind: from);
      final gate = Completer<void>();
      share.gate = gate.future;
      final first = manager.open(config.id);
      await settle();
      share.gate = null;
      await manager.edit(config.id, kind: to);
      gate.complete();
      await first;
      await settle();
      expect(places(config)[section]!.library!.tracks, hasLength(count));
      expect(manager.errorOf(config.id), isNull);
      // What the first read found is nowhere.
      expect(
        manager.itemOf(SourceLocation.build(config.id, "A/1.mp3")) == null,
        !to.takesAudio,
      );
      // And the source still counts as read: nothing is asked for again.
      share.connections.clear();
      await manager.open(config.id);
      expect(share.connections, isEmpty);
    });
  }

  test("a refresh in flight during a change of kind is dropped", () async {
    final config = await add(kind: FolderKind.podcasts);
    await manager.open(config.id);
    final gate = Completer<void>();
    share.gate = gate.future;
    final refresh = manager.refreshPodcasts();
    await settle();
    share.gate = null;
    await manager.edit(config.id, kind: FolderKind.movies);
    gate.complete();
    await refresh;
    await settle();
    expect(
      manager.itemOf(
        SourceLocation.build(config.id, "Artist/Album/a.mp3"),
      ),
      isNull,
    );
    expect(places(config)[videosSectionId]!.library!.tracks, hasLength(1));
  });
}
