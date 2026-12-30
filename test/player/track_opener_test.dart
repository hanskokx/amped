import "dart:async";
import "dart:io";

import "package:amped/src/player/opened_track.dart";
import "package:amped/src/player/track_opener.dart";
import "package:amped/src/player/video_engine.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:flutter_test/flutter_test.dart";

import "quiet_outputs.dart";
import "quiet_share.dart";

const String _password = "not-a-real-password";

String _url(String file) => "smb://ann:$_password@nas/Music/$file";

/// An item of a share source, or of a media server when nothing resolves it.
String _item(String file) => SourceLocation.build("nas", file);

void main() {
  late QuietShare share;
  late MemoryInterface log;
  late TrackOpener opener;
  late bool wanted;
  late Future<String?> Function(String location) resolveShare;
  late Future<String> Function(String location) resolveSource;

  /// The errors a login was asked for, and what comes of asking.
  late List<Object> asked;
  late Future<ShareSignIn> Function() answer;
  late bool Function() isAskWanted;
  late void Function({required bool checking}) check;

  TrackOpener openerWith(VideoEngine? video) {
    final made = TrackOpener(
      remoteFiles: share,
      resolveShare: (location) => resolveShare(location),
      signIn: (location, error, {required isWanted, required onChecking}) {
        asked.add(error);
        isAskWanted = isWanted;
        check = onChecking;
        return answer();
      },
      resolveSource: (location) => resolveSource(location),
      video: video,
    );
    addTearDown(made.dispose);
    return made;
  }

  setUp(() async {
    // The routes are a computer's, whatever runs the tests.
    final phone = MediaFiles.soLoudPlaysSystemAudio;
    MediaFiles.soLoudPlaysSystemAudio = false;
    addTearDown(() => MediaFiles.soLoudPlaysSystemAudio = phone);
    log = MemoryInterface(now: DateTime.now);
    Arcane.logger.reset();
    await Arcane.logger.registerInterface(log);
    addTearDown(Arcane.logger.reset);
    share = QuietShare();
    wanted = true;
    resolveShare = (location) async =>
        _url(SourceLocation.parse(location)!.itemId);
    resolveSource = (location) async =>
        "https://server.test/${SourceLocation.parse(location)!.itemId}";
    asked = [];
    answer = () async => ShareSignIn.unavailable;
    opener = openerWith(QuietVideo());
  });

  Future<Object> openWith(TrackOpener opener, String location) async =>
      (await opener.open(
        PlaylistEntry(location),
        isWanted: () => wanted,
      )).fold<Object>(
        onSuccess: (track) => track,
        onError: (failure, _) => failure,
      );

  /// The track that opening [location] gives, or the failure.
  Future<Object> open(String location) => openWith(opener, location);

  Future<OpenedTrack> opened(String location) async =>
      await open(location) as OpenedTrack;

  int count(String message) =>
      log.entries.where((entry) => entry.message == message).length;

  group("a track on a share", () {
    test("comes back as its copy", () async {
      final track = await opened(_item("a.mp3"));
      expect(track.location, "/copy/a.mp3");
      expect(track.videoLocation, "/copy/a.mp3");
      expect(track.route, TrackRoute.audio);
      expect(track.share, _url("a.mp3"));
    });

    test("of a source never asks for a login by itself", () async {
      await opened(_item("a.mp3"));
      await opened(_item("a.mkv"));
      expect(share.fetched, [(_url("a.mp3"), false)]);
      expect(share.streamed, [(_url("a.mkv"), false)]);
    });

    test("typed as an address may ask for one", () async {
      final track = await opened(_url("a.mp3"));
      await opened(_url("a.mkv"));
      expect(track.share, isNull);
      expect(share.fetched, [(_url("a.mp3"), true)]);
      expect(share.streamed, [(_url("a.mkv"), true)]);
    });

    test("shows how its copy comes along", () async {
      share.gate = Completer();
      final opening = open(_item("a.mp3"));
      await pumpEventQueue();
      const first = RemoteProgress(1, 9, Duration.zero);
      share.onProgress!(first);
      expect(opener.buffering.value, first);
      // Too soon after the first to be shown.
      share.onProgress!(const RemoteProgress(2, 9, Duration.zero));
      expect(opener.buffering.value, first);
      const last = RemoteProgress(9, 9, Duration.zero);
      share.onProgress!(last);
      expect(opener.buffering.value, last);
      share.gate!.complete();
      await opening;
      expect(opener.buffering.value, isNull);
    });

    test("that fails takes its progress away", () async {
      share
        ..gate = Completer()
        ..failure = (_) => const RemoteFileException("gone");
      final opening = open(_item("a.mp3"));
      await pumpEventQueue();
      share.onProgress!(const RemoteProgress(1, 9, Duration.zero));
      share.gate!.complete();
      expect(await opening, isA<TrackCannotOpen>());
      expect(opener.buffering.value, isNull);
    });
  });

  group("a login that is refused", () {
    setUp(
      () =>
          share.failure = (location) =>
              RemoteAuthException("Logon failure for $location"),
    );

    test("is asked for once, and the track tried again", () async {
      answer = () async {
        share.failure = null;
        return ShareSignIn.signedIn;
      };
      expect(await open(_item("a.mp3")), isA<OpenedTrack>());
      expect(asked.single, isA<RemoteAuthException>());
      expect(share.fetched, hasLength(2));
    });

    test("again is not asked for twice", () async {
      answer = () async => ShareSignIn.signedIn;
      expect(await open(_item("a.mp3")), isA<TrackCannotOpen>());
      expect(asked, hasLength(1));
      expect(share.fetched, hasLength(2));
    });

    test("is not asked for a typed address", () async {
      expect(await open(_url("a.mp3")), isA<TrackCannotOpen>());
      expect(asked, isEmpty);
    });

    for (final result in [ShareSignIn.cancelled, ShareSignIn.later]) {
      test("and ${result.name} is declined, which is no failure", () async {
        answer = () async => result;
        expect(await open(_item("a.mp3")), isA<TrackSignInDeclined>());
        expect(share.fetched, hasLength(1));
        expect(count("Could not open the entry"), 0);
        expect(count("Leaving the entry, as its sign-in did not go on"), 1);
      });
    }

    test("shows while it is tried, for as long as it is wanted", () async {
      final gate = Completer<ShareSignIn>();
      answer = () => gate.future;
      final opening = open(_item("a.mp3"));
      await pumpEventQueue();
      expect(isAskWanted(), isTrue);
      check(checking: true);
      expect(opener.checkingLogin.value, isTrue);
      check(checking: false);
      expect(opener.checkingLogin.value, isFalse);

      wanted = false;
      expect(isAskWanted(), isFalse);
      check(checking: true);
      expect(opener.checkingLogin.value, isFalse);
      gate.complete(ShareSignIn.signedIn);
      expect(await opening, isA<TrackSuperseded>());
    });

    test("and can't be asked for is a track that can't be opened", () async {
      answer = () async {
        check(checking: true);
        throw StateError("no dialog for ${_url("a.mp3")}");
      };
      expect(await open(_item("a.mp3")), isA<TrackCannotOpen>());
      expect(opener.checkingLogin.value, isFalse);
      expect(count("Could not ask for the login of a network share"), 1);
      expect(log.text, isNot(contains(_password)));
    });
  });

  group("no longer wanted, a track is superseded", () {
    for (final fails in [false, true]) {
      final how = fails ? "that fails" : "that comes";

      test("at a share's address $how", () async {
        final gate = Completer<String?>();
        resolveShare = (_) => gate.future;
        final opening = open(_item("a.mp3"));
        wanted = false;
        fails ? gate.completeError(StateError("gone")) : gate.complete(null);
        expect(await opening, isA<TrackSuperseded>());
        expect(share.fetched, isEmpty);
        expect(asked, isEmpty);
        expect(count("Could not open the entry"), 0);
      });

      for (final file in ["a.mp3", "a.mkv"]) {
        test("at the share's $file $how", () async {
          share.gate = Completer();
          if (fails) share.failure = (_) => StateError("gone");
          final opening = open(_item(file));
          await pumpEventQueue();
          wanted = false;
          share.gate!.complete();
          expect(await opening, isA<TrackSuperseded>());
          expect(asked, isEmpty);
          expect(count("Could not open the entry"), 0);
        });
      }

      test("at a media server's address $how", () async {
        resolveShare = (_) async => null;
        final gate = Completer<String>();
        resolveSource = (_) => gate.future;
        final opening = open(_item("a.m4a"));
        await pumpEventQueue();
        wanted = false;
        fails ? gate.completeError(StateError("gone")) : gate.complete("");
        expect(await opening, isA<TrackSuperseded>());
        expect(count("Could not open the entry"), 0);
      });
    }

    test("and its progress no longer shows", () async {
      share.gate = Completer();
      final opening = open(_item("a.mp3"));
      await pumpEventQueue();
      share.onProgress!(const RemoteProgress(1, 9, Duration.zero));
      wanted = false;
      opener.giveUp();
      share.onProgress!(const RemoteProgress(9, 9, Duration.zero));
      expect(opener.buffering.value, isNull);
      share.gate!.complete();
      await opening;
      expect(opener.buffering.value, isNull);
    });
  });

  test("giving up takes back what shows", () {
    opener.buffering.value = const RemoteProgress(1, 9, Duration.zero);
    opener.checkingLogin.value = true;
    opener.giveUp();
    expect(opener.buffering.value, isNull);
    expect(opener.checkingLogin.value, isFalse);
  });

  group("the route of", () {
    late Directory dir;

    setUp(() {
      dir = Directory.systemTemp.createTempSync("track_opener_test");
      addTearDown(() => dir.deleteSync(recursive: true));
      share.copies = dir.path;
    });

    String file(String name, int bytes) {
      final file = File("${dir.path}/$name");
      file.openSync(mode: FileMode.write)
        ..truncateSync(bytes)
        ..closeSync();
      return file.path;
    }

    const long = MediaFiles.longSystemAudioBytes + 1;

    for (final (phone, routes) in [
      (
        false,
        (
          long: TrackRoute.videoSoundOnly,
          short: TrackRoute.decodedAudio,
          server: TrackRoute.videoSoundOnly,
        ),
      ),
      (
        true,
        (
          long: TrackRoute.audio,
          short: TrackRoute.audio,
          server: TrackRoute.audio,
        ),
      ),
    ]) {
      group(phone ? "on a phone," : "on a computer,", () {
        setUp(() => MediaFiles.soLoudPlaysSystemAudio = phone);

        test("a sound file", () async {
          final track = await opened(file("a.mp3", 1));
          expect(track.route, TrackRoute.audio);
          expect(track.location, "${dir.path}/a.mp3");
        });

        test("a video", () async {
          final track = await opened(file("a.mkv", 1));
          expect(track.route, TrackRoute.video);
          expect(track.videoLocation, "${dir.path}/a.mkv");
        });

        test("a video on a share", () async {
          final track = await opened(_item("a.mkv"));
          expect(track.route, TrackRoute.video);
          expect(track.videoLocation, "http://127.0.0.1/0/a.mkv");
          expect(share.fetched, isEmpty);
        });

        test("a long AAC file", () async {
          final track = await opened(file("a.m4a", long));
          expect(track.route, routes.long);
          expect(track.videoLocation, "${dir.path}/a.m4a");
        });

        test("a short AAC file", () async {
          expect((await opened(file("a.m4a", 1))).route, routes.short);
        });

        test("a long AAC file on a share, known by its copy", () async {
          file("a.m4a", long);
          final track = await opened(_item("a.m4a"));
          expect(track.route, routes.long);
          expect(track.videoLocation, "${dir.path}/a.m4a");
          expect(share.streamed, isEmpty);
        });

        test("an audiobook on a share", () async {
          final track = await opened(_item("a.m4b"));
          expect(track.route, routes.long);
          // Only the video engine reads it as it plays.
          expect(share.streamed, hasLength(phone ? 0 : 1));
          expect(share.fetched, hasLength(phone ? 1 : 0));
        });

        test("a media server's AAC", () async {
          resolveShare = (_) async => null;
          final track = await opened(_item("a.m4a"));
          expect(track.route, routes.server);
          expect(track.location, _item("a.m4a"));
          expect(
            track.videoLocation,
            phone ? _item("a.m4a") : "https://server.test/a.m4a",
          );
          expect(track.share, isNull);
        });

        test("a format that needs decoding", () async {
          final track = await opened(file("a.ape", 1));
          expect(track.route, TrackRoute.decodedAudio);
          expect(track.videoLocation, "${dir.path}/a.ape");
        });

        test("one that needs decoding, at an address", () async {
          final track = await opened("http://radio.test/a.ape");
          expect(track.route, TrackRoute.audio);
        });
      });
    }
  });

  test("a video can't be opened without a video engine", () async {
    final silent = openerWith(null);
    expect(await openWith(silent, "/m/a.mkv"), isA<TrackCannotOpen>());
    expect(count("There is no video engine to play the entry"), 1);
  });

  group("a resolver that throws an Error", () {
    test("of a share is a track that can't be opened", () async {
      resolveShare = (_) async => throw StateError("no ${_url("a.mp3")}");
      expect(await open(_item("a.mp3")), isA<TrackCannotOpen>());
      expect(count("Could not open the entry"), 1);
      expect(log.text, isNot(contains(_password)));
    });

    test("of a media server is one too, with no login asked for", () async {
      resolveShare = (_) async => null;
      resolveSource = (_) async => throw StateError("no ${_url("a.m4a")}");
      expect(await open(_item("a.m4a")), isA<TrackCannotOpen>());
      expect(asked, isEmpty);
      expect(count("Could not open the entry"), 1);
      expect(log.text, isNot(contains(_password)));
    });
  });

  for (final location in [
    "webdavs://bob@corp.com:$_password@nas/x.mp3",
    "smb://bob:a/$_password@nas/x.mp3",
    "smb://work/bob:$_password@nas/x.mp3",
    "smb://bob:a $_password@nas/x.mp3",
    "smb://bob:a@$_password@nas/x.mp3",
    "smb://bob:P@ss/$_password@nas/x.mp3",
    "smb://bob:P@ss?$_password@nas/x.mp3",
    "smb://bob:P@ss#$_password@nas/x.mp3",
  ]) {
    final shape = location.replaceAll(_password, "...");
    test("no password is logged of $shape", () async {
      await open(location);
      share.failure = (_) => RemoteFileException("no $location");
      await open(location);
      await openWith(openerWith(null), location.replaceAll(".mp3", ".mkv"));
      expect(log.entries, hasLength(greaterThanOrEqualTo(3)));
      expect(log.text, isNot(contains(_password)));
    });
  }

  test("an address is logged without its login", () async {
    await open("smb://ann:$_password@nas/Music/a.mp3");
    expect(log.text, contains("smb://nas/Music/a.mp3"));
  });

  test("no password is logged, however a track opens or fails", () async {
    for (final location in [
      _url("a.mp3"),
      _item("a.mp3"),
      _url("a.mkv"),
      _item("a.mkv"),
    ]) {
      share.failure = null;
      await open(location);
      share.failure = (location) => RemoteFileException("no $location");
      await open(location);
    }
    expect(count("Opened the entry"), 4);
    expect(count("Could not open the entry"), 4);
    expect(log.text, isNot(contains(_password)));
  });
}
