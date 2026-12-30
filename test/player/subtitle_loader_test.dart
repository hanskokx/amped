import "dart:async";
import "dart:io";

import "package:amped/src/player/subtitle_loader.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_logging/amped_logging.dart";
import "package:flutter_test/flutter_test.dart";

import "quiet_share.dart";

const String _password = "not-a-real-password";

String _url(String file) => "smb://ann:$_password@nas/Movies/$file";

void main() {
  late QuietShare share;
  late SubtitledVideo video;
  late SubtitleLoader loader;
  late MemoryInterface log;
  late bool wanted;

  setUp(() async {
    log = MemoryInterface(now: DateTime.now);
    Arcane.logger.reset();
    await Arcane.logger.registerInterface(log);
    addTearDown(Arcane.logger.reset);
    share = QuietShare();
    video = SubtitledVideo();
    loader = SubtitleLoader(remoteFiles: share);
    wanted = true;
  });

  /// What adding the subtitles beside [location] fails with, or null.
  Future<AppError?> add(String location, {bool ask = false}) async =>
      (await loader.add(
        location,
        video,
        ask: ask,
        isWanted: () => wanted,
      )).fold(onSuccess: (_) => null, onError: (error, _) => error);

  List<String> added() => [for (final file in video.added) file.location];

  test("a video on this machine gets the files beside it", () async {
    final dir = Directory.systemTemp.createTempSync("subtitle_loader_test");
    addTearDown(() => dir.deleteSync(recursive: true));
    File("${dir.path}/film.en.srt").createSync();
    expect(await add("${dir.path}/film.mkv"), isNull);
    expect(added(), ["${dir.path}/film.en.srt"]);
    expect(video.added.single.language, "en");
    expect(share.fetched, isEmpty);
  });

  for (final ask in [false, true]) {
    test("a video on a share gets copies, ask being $ask", () async {
      share.beside = ["film.de.srt", "other.srt", "film.mkv"];
      expect(await add(_url("film.mkv"), ask: ask), isNull);
      expect(share.listed, [(_url("film.mkv"), ask)]);
      expect(share.fetched, [(_url("film.de.srt"), ask)]);
      expect(added(), ["/copy/film.de.srt"]);
      expect(video.added.single.title, "film.de.srt");
      expect(video.added.single.language, "de");
    });
  }

  test("a video at an address has no files beside it", () async {
    expect(await add("http://radio.test/film.mkv"), isNull);
    expect(share.listed, isEmpty);
    expect(added(), isEmpty);
  });

  test("a folder that can't be read adds none, and is logged once", () async {
    expect(await add("/no/such/folder/film.mkv"), isA<AppError>());
    expect(added(), isEmpty);
    expect(
      log.entries.where((entry) => entry.level == Level.warning.name),
      hasLength(1),
    );
  });

  test("a video that is left gets none", () async {
    share
      ..beside = ["film.srt"]
      ..gate = Completer();
    final adding = add(_url("film.mkv"));
    await pumpEventQueue();
    wanted = false;
    share.gate!.complete();
    expect(await adding, isNull);
    expect(share.fetched, isEmpty);
    expect(added(), isEmpty);
  });

  test("a video that is left during a copy gets none", () async {
    share.beside = ["film.srt"];
    share.failure = (_) {
      wanted = false;
      return null;
    };
    expect(await add(_url("film.mkv")), isNull);
    expect(share.fetched, hasLength(1));
    expect(added(), isEmpty);
  });

  for (final (what, error) in [
    ("an exception", RemoteFileException("no ${_url("film.srt")}")),
    ("an Error", StateError("no ${_url("film.srt")}")),
  ]) {
    test("a copy that fails with $what keeps the password", () async {
      share
        ..beside = ["film.srt"]
        ..failure = (_) => error;
      final failure = await add(_url("film.mkv"));
      expect(failure, isA<AppError>());
      expect(failure!.message, isNot(contains(_password)));
      expect(log.text, contains("Could not look for subtitles"));
      expect(log.text, isNot(contains(_password)));
    });
  }

  test("a video engine that does not take them is a failure", () async {
    share.beside = ["film.srt"];
    video.failure = StateError("closed");
    expect(await add(_url("film.mkv")), isA<AppError>());
  });
}
