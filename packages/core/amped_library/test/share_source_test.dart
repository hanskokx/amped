import "dart:async";
import "dart:io";

import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:flutter_test/flutter_test.dart";
// The package does not export what it throws.
// ignore: implementation_imports
import "package:smb_connect/src/exceptions.dart" show SmbException;

import "fake_share.dart";

void main() {
  late FakeShare share;

  setUp(() {
    share = FakeShare([
      "/Music/Miles Davis/Kind of Blue/01 So What.mp3",
      "/Music/Miles Davis/Kind of Blue/cover.jpg",
      "/Music/#1 ?%/a b.flac",
    ]);
  });

  ShareSource source({
    String url = "smb://nas/Music",
    String user = "ann",
    String password = "p@ss",
    FolderKind kind = FolderKind.mixed,
    Duration timeout = const Duration(seconds: 30),
  }) => ShareSource(
    SourceConnection(id: "smb-1", server: url, user: user),
    password,
    kind: kind,
    factories: share.factories,
    timeout: timeout,
  );

  Future<List<TrackTags>> read(
    Future<void> Function(
      void Function(List<TrackTags>) add,
      bool Function() isCancelled,
    )
    loader,
  ) async {
    final found = <TrackTags>[];
    await loader(found.addAll, () => false);
    return found;
  }

  String itemOf(TrackTags track) => SourceLocation.parse(track.path)!.itemId;

  /// What [kind] takes of the share, as [tracks, books, videos] item ids.
  Future<List<List<String>>> taken(
    FolderKind kind,
  ) async {
    share = FakeShare(["/Media/a.mp3", "/Media/b.mkv", "/Media/c.txt"]);
    final from = source(url: "smb://nas/Media", kind: kind);
    return [
      for (final loader in [from.load, from.loadBooks, from.loadVideos])
        [for (final t in await read(loader)) itemOf(t)],
    ];
  }

  test(
    "tracks are named from their folders, ids are paths below the source",
    () async {
      final tracks = await read(source().load);
      final track = tracks.firstWhere((t) => t.artist == "Miles Davis");
      expect(
        (track.artist, track.album, track.title),
        ("Miles Davis", "Kind of Blue", "01 So What"),
      );
      expect(
        SourceLocation.parse(track.path),
        (
          sourceId: "smb-1",
          itemId: "Miles Davis/Kind of Blue/01 So What.mp3",
        ),
      );
      expect(tracks.map(itemOf), contains("#1 ?%/a b.flac"));
      expect(tracks.length, 2);
    },
  );

  test("the folders above a file name its artist and album", () async {
    share = FakeShare(["/Music/top.mp3", "/Music/Album/one.mp3"]);
    final tracks = {
      for (final t in await read(source().load)) t.title: (t.artist, t.album),
    };
    expect(tracks, {
      "top": (null, null),
      "one": (null, "Album"),
    });
  });

  test("streamUrl carries the login and keeps reserved signs", () async {
    final url = await source().streamUrl("#1 ?%/a b.flac");
    final location = RemoteLocation.tryParse(url)!;
    expect(location.segments, ["Music", "#1 ?%", "a b.flac"]);
    expect((location.user, location.password), ("ann", "p@ss"));
  });

  test("streamUrl keeps the port, the scheme and SMB 1", () async {
    final dav = await source(url: "webdavs://nas:8443/dav").streamUrl("a.mp3");
    expect(dav, "webdavs://ann:p%40ss@nas:8443/dav/a.mp3");
    final smb = await source(url: "smb://nas/Music?smb=1").streamUrl("a.mp3");
    expect(RemoteLocation.tryParse(smb)!.smb1Only, isTrue);
  });

  test("a guest's URL names no one", () async {
    final url = await source(user: "", password: "").streamUrl("a.mp3");
    expect(url, "smb://nas/Music/a.mp3");
  });

  test("each kind takes its own files", () async {
    const none = <String>[];
    expect(await taken(FolderKind.mixed), [
      ["a.mp3"],
      none,
      ["b.mkv"],
    ]);
    expect(await taken(FolderKind.music), [
      ["a.mp3"],
      none,
      none,
    ]);
    expect(await taken(FolderKind.podcasts), [
      ["a.mp3"],
      none,
      none,
    ]);
    expect(await taken(FolderKind.audiobooks), [
      none,
      ["a.mp3"],
      none,
    ]);
    expect(await taken(FolderKind.movies), [
      none,
      none,
      ["b.mkv"],
    ]);
    expect(await taken(FolderKind.shows), [
      none,
      none,
      ["b.mkv"],
    ]);
  });

  test("a mixed video has a title and no artist or album", () async {
    share = FakeShare(["/Media/Trips/2020/beach.mkv"]);
    final video = (await read(source(url: "smb://nas/Media").loadVideos))
        .single;
    expect((video.artist, video.album, video.title), (null, null, "beach"));
  });

  test("books, episodes and movies are named as local folders are", () async {
    share = FakeShare([
      "/Media/Author/The Book/1.mp3",
      "/Films/Heat.mkv",
      "/TV/Lost/1x02 Tabula.mkv",
    ]);
    final book = (await read(
      source(url: "smb://nas/Media", kind: FolderKind.audiobooks).loadBooks,
    )).single;
    expect(
      (book.artist, book.album, book.title),
      ("Author", "The Book", "1"),
    );
    final movie = (await read(
      source(url: "smb://nas/Films", kind: FolderKind.movies).loadVideos,
    )).single;
    expect((movie.artist, movie.album, movie.title), (null, null, "Heat"));
    final shows = source(url: "smb://nas/TV", kind: FolderKind.shows)
      ..seasonLabel = (season) => "Staffel $season";
    final episode = (await read(shows.loadVideos)).single;
    expect(
      (episode.artist, episode.album, episode.title, episode.trackNumber),
      ("Lost", "Staffel 1", "Tabula", 2),
    );
    expect(itemOf(episode), "Lost/1x02 Tabula.mkv");
  });

  test("a podcast file at the top takes the folder's name", () async {
    share = FakeShare(["/Pods/My%20Show/e1.mp3"]);
    final episode = (await read(
      source(url: "smb://nas/Pods/My%2520Show", kind: FolderKind.podcasts).load,
    )).single;
    expect(episode.album, "My%20Show");
  });

  test("an unreadable subfolder is skipped", () async {
    share.failures["/Music/Miles Davis"] = "Access is denied";
    final tracks = await read(source().load);
    expect(tracks.map(itemOf), ["#1 ?%/a b.flac"]);
  });

  RemoteFileException missing() => const RemoteFileException.problem(
    SourceProblem.fileNotFound,
    subject: "/x",
  );
  RemoteAuthException answered(int status) => RemoteAuthException.problem(
    SourceProblem.serverAnswered,
    status: status,
  );

  test("a folder below that refuses this user is skipped", () async {
    for (final Object refusal in [
      "Access is denied.",
      missing(),
      answered(403),
      const HttpException("HTTP 403"),
      const HttpException("HTTP 404"),
    ]) {
      share.failures["/Music/Miles Davis"] = refusal;
      final tracks = await read(source().load);
      expect(tracks.map(itemOf), ["#1 ?%/a b.flac"], reason: "$refusal");
    }
  });

  test("any other failure below the folder throws", () async {
    for (final Object failure in [
      "Can't read 4 from Socket",
      // smb_connect's own timeout.
      SmbException("SmbTransport cant send request"),
      const SocketException("reset"),
      TimeoutException("no answer"),
      const HandshakeException("bad certificate"),
      const HttpException("HTTP 500"),
      const HttpException("Connection closed while receiving data"),
      answered(401),
      const RemoteAuthException("Logon failure"),
    ]) {
      share.failures["/Music/Miles Davis"] = failure;
      await expectLater(
        read(source().load),
        throwsA(same(failure)),
        reason: "$failure",
      );
    }
  });

  test(
    "a folder of the source that may not be read asks for a login",
    () async {
      for (final Object refusal in [
        "Access is denied.",
        // A share this user may not use answers as if it were not there.
        missing(),
      ]) {
        share.failures["/Music"] = refusal;
        for (final call in [
          source().check(),
          read(source().load),
          read(source().loadVideos),
          read(source(kind: FolderKind.audiobooks).loadBooks),
        ]) {
          await expectLater(
            call,
            throwsA(isA<RemoteAuthException>()),
            reason: "$refusal",
          );
        }
      }
    },
  );

  test("an unreadable folder of the source throws", () async {
    share.failures["/Music"] = "Can't read 4 from Socket";
    await expectLater(
      read(source().load),
      throwsA("Can't read 4 from Socket"),
    );
    expect(share.closed, 1);
  });

  test(
    "a server lost while listing the source's folder is not a refusal",
    () async {
      for (final Object failure in [
        const SocketException("reset"),
        TimeoutException("no answer"),
      ]) {
        share.failures["/Music"] = failure;
        for (final call in [source().check(), read(source().load)]) {
          await expectLater(call, throwsA(same(failure)), reason: "$failure");
        }
        share.failures.clear();
        share.refuse = failure;
        await expectLater(source().check(), throwsA(same(failure)));
        share.refuse = null;
      }
    },
  );

  test("a guest who is refused is told once", () async {
    share.refuse = const RemoteAuthException("Logon failure");
    final guest = source(user: "", password: "");
    await expectLater(guest.check(), throwsA(isA<RemoteAuthException>()));
    expect(share.connections, hasLength(1));
    expect(share.connections.single.user, isNull);
  });

  test("every call closes its connection", () async {
    final from = source();
    await from.check();
    await read(from.load);
    await read(from.loadVideos);
    expect(share.closed, share.connections.length);
    expect(share.closed, 3);
  });

  test("a server that stops answering is given up on", () async {
    const soon = Duration(milliseconds: 20);
    for (final path in ["/Music", "/Music/Miles Davis"]) {
      share.silent
        ..clear()
        ..add(path);
      await expectLater(
        read(source(timeout: soon).load),
        throwsA(isA<TimeoutException>()),
        reason: path,
      );
    }
    expect(share.closed, 2);
    share.unreachable = true;
    await expectLater(
      source(timeout: soon).check(),
      throwsA(isA<TimeoutException>()),
    );
  });

  test("the time limit is for a folder, not for the whole read", () async {
    share = FakeShare([for (var i = 0; i < 8; i++) "/Music/$i/a.mp3"])
      ..delay = const Duration(milliseconds: 50);
    final tracks = await read(
      source(timeout: const Duration(milliseconds: 300)).load,
    );
    expect(tracks, hasLength(8));
  });

  test("a connection that closes badly does not spoil the read", () async {
    share.closeFailure = StateError("gone");
    expect(await read(source().load), hasLength(2));
    await source().check();
    expect(share.closed, 2);
  });

  test("createRemote builds both share types", () {
    for (final type in [RemoteSourceType.smb, RemoteSourceType.webdav]) {
      final config = RemoteSourceConfig(
        id: "1",
        type: type,
        name: "NAS",
        server: "smb://nas/Music",
        user: "",
      );
      expect(createRemote(config, ""), isA<ShareSource>());
    }
  });
}
