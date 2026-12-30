import "dart:async";
import "dart:io";

import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:flutter_test/flutter_test.dart";
// The package does not export what it throws.
// ignore: implementation_imports
import "package:smb_connect/src/exceptions.dart" show SmbConnectException;

/// A share kept in memory: what each folder holds. A folder that isn't in
/// [tree] does not exist.
class _FakeShare implements RemoteFileSystem {
  _FakeShare(this.tree);

  final Map<String, List<RemoteEntry>> tree;
  final List<String> listed = [];

  /// What listing a path throws, instead of answering.
  final Map<String, Object> failures = {};

  /// Paths whose listing never answers.
  final Set<String> silent = {};

  int closed = 0;

  @override
  Future<List<RemoteEntry>> list(String path) async {
    listed.add(path);
    if (silent.contains(path)) return Completer<List<RemoteEntry>>().future;
    final failure = failures[path];
    // The share libraries throw strings and errors, not only exceptions.
    // ignore: only_throw_errors
    if (failure != null) throw failure;
    final entries = tree[path];
    if (entries == null) {
      throw RemoteFileException.problem(
        SourceProblem.fileNotFound,
        subject: path,
      );
    }
    return entries;
  }

  @override
  Future<void> close() async => closed++;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

RemoteEntry _folder(String name) => RemoteEntry(name, isDirectory: true);
RemoteEntry _file(String name) => RemoteEntry(name, isDirectory: false);
RemoteLocation _at(String url) => RemoteLocation.tryParse(url)!;

void main() {
  late _FakeShare share;
  late List<RemoteLocation> connections;

  setUp(() {
    share = _FakeShare({});
    connections = [];
  });

  ShareProbe probe({
    Object? refuse,
    PortOpener? open,
    Duration timeout = const Duration(seconds: 15),
  }) {
    Future<RemoteFileSystem> connect(RemoteLocation location) async {
      connections.add(location);
      // The share libraries throw strings and errors, not only exceptions.
      // ignore: only_throw_errors
      if (refuse != null) throw refuse;
      return share;
    }

    return ShareProbe(
      factories: {RemoteScheme.smb: connect, RemoteScheme.webdav: connect},
      open: open ?? (_, _, _) async {},
      timeout: timeout,
    );
  }

  Matcher failsWith(ShareStep step, ShareProblem problem) => throwsA(
    isA<ShareFailure>()
        .having((failure) => failure.step, "step", step)
        .having((failure) => failure.problem, "problem", problem),
  );

  group("reach", () {
    for (final (url, port) in [
      ("smb://nas", 445),
      ("webdavs://nas", 443),
      ("webdav://nas", 80),
      ("smb://nas:1445", 445),
      ("webdavs://nas:8443", 8443),
    ]) {
      test("opens port $port for $url", () async {
        final opened = <(String, int)>[];
        await probe(
          open: (host, port, _) async => opened.add((host, port)),
        ).reach(_at(url));
        expect(opened, [("nas", port)]);
      });
    }

    for (final (error, problem) in [
      (
        const SocketException("Failed host lookup: 'nas'"),
        ShareProblem.hostNotFound,
      ),
      (const SocketException("Connection refused"), ShareProblem.unreachable),
      (TimeoutException("no answer"), ShareProblem.timedOut),
    ]) {
      test("says ${problem.name} for $error", () async {
        await expectLater(
          probe(open: (_, _, _) async => throw error).reach(_at("smb://nas")),
          failsWith(ShareStep.server, problem),
        );
      });
    }

    test("connects a real socket to the port", () async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(server.close);
      final accepted = server.first;
      await ShareProbe().reach(_at("webdav://127.0.0.1:${server.port}"));
      (await accepted).destroy();
    });

    test("gives up on a server that never answers", () async {
      await expectLater(
        probe(
          open: (_, _, _) => Completer<void>().future,
          timeout: const Duration(milliseconds: 50),
        ).reach(_at("smb://nas")),
        failsWith(ShareStep.server, ShareProblem.timedOut),
      );
    });
  });

  group("signIn", () {
    test("connects with the location's login and names the folders", () async {
      share.tree["/"] = [
        _folder("video"),
        _file("notes.txt"),
        _folder(r"IPC$"),
        _folder("Music"),
      ];
      final names = await probe().signIn(
        _at("smb://nas").withLogin("ann", "p@ss"),
      );
      expect(names, ["Music", "video"]);
      expect(connections.single.user, "ann");
      expect(connections.single.password, "p@ss");
      expect(share.closed, 1);
    });

    for (final (error, url, problem) in [
      (
        const RemoteAuthException("no"),
        "smb://ann:x@nas",
        ShareProblem.loginRefused,
      ),
      (const RemoteAuthException("no"), "smb://nas", ShareProblem.guestRefused),
      (
        const RemoteAuthException.problem(
          SourceProblem.serverAnswered,
          status: 403,
        ),
        "webdavs://ann:x@nas/dav",
        ShareProblem.folderForbidden,
      ),
      (
        const HandshakeException("bad"),
        "webdavs://nas",
        ShareProblem.badCertificate,
      ),
      (
        SmbConnectException("no dialect"),
        "smb://nas",
        ShareProblem.noCommonVersion,
      ),
      ("Can't connect to nas", "smb://nas", ShareProblem.noCommonVersion),
      (
        const SocketException("Connection reset"),
        "smb://nas",
        ShareProblem.unreachable,
      ),
      (StateError("odd"), "smb://nas", ShareProblem.other),
    ]) {
      test("says ${problem.name} for ${error.runtimeType} at $url", () async {
        await expectLater(
          probe(refuse: error).signIn(_at(url)),
          failsWith(ShareStep.signIn, problem),
        );
      });
    }

    test("keeps the words of an unknown failure", () async {
      await expectLater(
        probe(refuse: StateError("odd")).signIn(_at("smb://nas")),
        throwsA(
          isA<ShareFailure>().having(
            (failure) => failure.detail,
            "detail",
            contains("odd"),
          ),
        ),
      );
    });

    test("a missing folder is named for the screen, not in the text", () {
      const failure = ShareFailure(
        ShareStep.folder,
        ShareProblem.folderNotFound,
        SourceFailure.problem(
          SourceProblem.fileNotFound,
          subject: "Dad's Music",
        ),
      );
      expect(failure.reason?.subject, "Dad's Music");
      expect("$failure", isNot(contains("Dad")));
    });

    test("is null when a Samba server will not list its shares", () async {
      share.failures["/"] = StateError("no share list");
      expect(await probe().signIn(_at("smb://nas")), isNull);
      expect(share.closed, 1);
    });

    test("is null when a Samba server names no shares", () async {
      // What smb_connect gives when asking for the shares fails.
      share.tree["/"] = [];
      expect(await probe().signIn(_at("smb://nas")), isNull);
    });

    test("an empty folder has no folders, and is no missing list", () async {
      share.tree
        ..["/"] = []
        ..["/music"] = [];
      expect(await probe().signIn(_at("webdavs://nas")), isEmpty);
      expect(await probe().signIn(_at("smb://nas/music")), isEmpty);
    });

    for (final (error, problem) in [
      (const SocketException("Connection reset"), ShareProblem.unreachable),
      (const RemoteAuthException("no"), ShareProblem.loginRefused),
    ]) {
      test("says ${problem.name} when listing the shares fails", () async {
        share.failures["/"] = error;
        await expectLater(
          probe().signIn(_at("smb://ann:x@nas")),
          failsWith(ShareStep.signIn, problem),
        );
        expect(share.closed, 1);
      });
    }

    test("times out when a Samba server never lists its shares", () async {
      share.silent.add("/");
      await expectLater(
        probe(
          timeout: const Duration(milliseconds: 50),
        ).signIn(_at("smb://nas")),
        failsWith(ShareStep.signIn, ShareProblem.timedOut),
      );
    });

    test("has no list of shares to go back up to, as at sign-in", () async {
      share.failures["/"] = StateError("no share list");
      expect(await probe().folders(_at("smb://nas")), isNull);
    });

    test("still fails for a folder that cannot be listed", () async {
      share.failures["/music"] = StateError("odd");
      await expectLater(
        probe().folders(_at("smb://nas/music")),
        failsWith(ShareStep.folder, ShareProblem.other),
      );
    });

    test("blames no version once it has signed in", () async {
      share.failures["/music"] = SmbConnectException("a broken answer");
      await expectLater(
        probe().folders(_at("smb://nas/music")),
        failsWith(ShareStep.folder, ShareProblem.other),
      );
    });

    test("says so when the server is gone while listing shares", () async {
      share.failures["/"] = const SocketException("Connection reset");
      await expectLater(
        probe().folders(_at("smb://nas")),
        failsWith(ShareStep.folder, ShareProblem.unreachable),
      );
    });

    test("says a WebDAV folder is not there", () async {
      share.failures["/dav"] = const HttpException("HTTP 404");
      await expectLater(
        probe().signIn(_at("webdavs://nas/dav")),
        failsWith(ShareStep.signIn, ShareProblem.folderNotFound),
      );
      expect(share.closed, 1);
    });

    test("times out on a list that never answers", () async {
      share.silent.add("/dav");
      await expectLater(
        probe(
          timeout: const Duration(milliseconds: 50),
        ).signIn(_at("webdavs://nas/dav")),
        failsWith(ShareStep.signIn, ShareProblem.timedOut),
      );
      expect(share.closed, 1);
    });

    test("closes a connection that opens after the time ran out", () async {
      final opening = Completer<RemoteFileSystem>();
      final slow = ShareProbe(
        factories: {RemoteScheme.smb: (_) => opening.future},
        timeout: const Duration(milliseconds: 50),
      );
      await expectLater(
        slow.signIn(_at("smb://nas")),
        failsWith(ShareStep.signIn, ShareProblem.timedOut),
      );
      opening.complete(share);
      await pumpEventQueue();
      expect(share.closed, 1);
    });
  });

  group("folders", () {
    test("names the subfolders, sorted without regard to case", () async {
      share.tree["/music"] = [
        _folder("b"),
        _file("a.mp3"),
        _folder(r"admin$"),
        _folder("C"),
        _folder("A"),
      ];
      expect(await probe().folders(_at("smb://nas/music")), ["A", "b", "C"]);
      expect(share.closed, 1);
    });

    test("says a missing folder is not there", () async {
      await expectLater(
        probe().folders(_at("smb://nas/gone")),
        failsWith(ShareStep.folder, ShareProblem.folderNotFound),
      );
      expect(share.closed, 1);
    });

    for (final (error, url) in [
      (
        const RemoteAuthException.problem(
          SourceProblem.serverAnswered,
          status: 403,
        ),
        "webdavs://ann:x@nas/private",
      ),
      (const RemoteAuthException("no"), "smb://ann:x@nas/private"),
      (const HttpException("HTTP 403"), "webdavs://nas/private"),
      ("Access is denied.", "smb://nas/private"),
    ]) {
      test("says a folder is forbidden for $error", () async {
        share.failures["/private"] = error;
        await expectLater(
          probe().folders(_at(url)),
          failsWith(ShareStep.folder, ShareProblem.folderForbidden),
        );
        expect(share.closed, 1);
      });
    }
  });

  group("a Samba share the account may not use", () {
    setUp(() => share.tree["/"] = [_folder("Private"), _folder("music")]);

    test("is forbidden at the folder step", () async {
      await expectLater(
        probe().folders(_at("smb://ann:x@nas/private/sub")),
        failsWith(ShareStep.folder, ShareProblem.folderForbidden),
      );
      expect(share.listed, ["/private/sub", "/", "/Private"]);
      expect(share.closed, 1);
    });

    test("is forbidden at sign-in and at the contents step", () async {
      await expectLater(
        probe().signIn(_at("smb://ann:x@nas/private")),
        failsWith(ShareStep.signIn, ShareProblem.folderForbidden),
      );
      await expectLater(
        probe().hasPlayable(_at("smb://nas/private"), FolderKind.music),
        failsWith(ShareStep.contents, ShareProblem.folderForbidden),
      );
    });

    for (final (what, url) in [
      ("a share that is not listed", "smb://nas/gone/sub"),
      ("a missing folder in a readable share", "smb://nas/music/gone"),
    ]) {
      test("is not mistaken for $what", () async {
        share.tree["/music"] = [];
        await expectLater(
          probe().folders(_at(url)),
          failsWith(ShareStep.folder, ShareProblem.folderNotFound),
        );
      });
    }

    test("stays not found when the shares cannot be listed", () async {
      share.failures["/"] = StateError("no share list");
      await expectLater(
        probe().folders(_at("smb://nas/private")),
        failsWith(ShareStep.folder, ShareProblem.folderNotFound),
      );
    });

    test("is not looked for on WebDAV", () async {
      await expectLater(
        probe().folders(_at("webdavs://nas/private")),
        failsWith(ShareStep.folder, ShareProblem.folderNotFound),
      );
      expect(share.listed, ["/private"]);
    });
  });

  group("hasPlayable", () {
    for (final (kind, name, found) in [
      (FolderKind.movies, "a.mkv", true),
      (FolderKind.movies, "a.mp3", false),
      (FolderKind.shows, "a.mp4", true),
      (FolderKind.shows, "a.flac", false),
      (FolderKind.music, "a.mp3", true),
      (FolderKind.music, "a.mkv", false),
      (FolderKind.audiobooks, "a.ogg", true),
      (FolderKind.audiobooks, "a.mp4", false),
      (FolderKind.podcasts, "a.opus", true),
      (FolderKind.podcasts, "a.avi", false),
      (FolderKind.mixed, "a.mp3", true),
      (FolderKind.mixed, "a.mkv", true),
      (FolderKind.mixed, "a.txt", false),
    ]) {
      test("is $found for $name among ${kind.name}", () async {
        share.tree["/m"] = [_file(name)];
        expect(await probe().hasPlayable(_at("smb://nas/m"), kind), found);
        expect(share.closed, 1);
      });
    }

    test("stops at the first playable file, breadth first", () async {
      share.tree
        ..["/m"] = [_folder("one"), _folder("two")]
        ..["/m/one"] = [_folder("deep")]
        ..["/m/two"] = [_file("a.mp3")]
        ..["/m/one/deep"] = [_file("b.mp3")];
      expect(
        await probe().hasPlayable(_at("smb://nas/m"), FolderKind.music),
        isTrue,
      );
      expect(share.listed, ["/m", "/m/one", "/m/two"]);
    });

    test("is false for a tree with nothing to play", () async {
      share.tree
        ..["/"] = [_folder("one"), _file("a.txt"), _folder(r"IPC$")]
        ..["/one"] = [];
      expect(
        await probe().hasPlayable(_at("smb://nas"), FolderKind.music),
        isFalse,
      );
      expect(share.listed, ["/", "/one"]);
    });

    test("goes no deeper than 16 folders", () async {
      var path = "/m";
      for (var depth = 0; depth < 20; depth++) {
        share.tree[path] = [_folder("d")];
        path = "$path/d";
      }
      expect(
        await probe().hasPlayable(_at("smb://nas/m"), FolderKind.music),
        isFalse,
      );
      expect(share.listed, hasLength(17));
    });

    test("looks past a folder it cannot list", () async {
      share.tree
        ..["/m"] = [_folder("locked"), _folder("open")]
        ..["/m/open"] = [_file("a.mp3")];
      share.failures["/m/locked"] = "Access is denied.";
      expect(
        await probe().hasPlayable(_at("smb://nas/m"), FolderKind.music),
        isTrue,
      );
    });

    test("cannot tell when a folder it cannot list may hold it", () async {
      share.tree["/m"] = [_folder("locked")];
      share.failures["/m/locked"] = "Access is denied.";
      expect(
        await probe().hasPlayable(_at("smb://nas/m"), FolderKind.music),
        isNull,
      );
    });

    test("is null when the time runs out first", () async {
      share.silent.add("/m");
      expect(
        await probe(
          timeout: const Duration(milliseconds: 50),
        ).hasPlayable(_at("smb://nas/m"), FolderKind.music),
        isNull,
      );
      expect(share.closed, 1);
    });

    test("fails when the folder itself cannot be listed", () async {
      await expectLater(
        probe().hasPlayable(_at("smb://nas/gone"), FolderKind.music),
        failsWith(ShareStep.contents, ShareProblem.folderNotFound),
      );
      expect(share.closed, 1);
    });
  });
}
