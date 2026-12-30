import "dart:async";
import "dart:io";
import "dart:ui" show Locale;

import "package:amped/src/app/song_title_notices.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/foundation.dart" show ValueNotifier;
import "package:flutter_test/flutter_test.dart";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late PlayerState player;
  late ValueNotifier<String?> title;
  late SongTitleNotices notices;

  setUp(() {
    player = PlayerAssembly.create(
      store: MemoryKeyValueStore(),
      engine: AudioEngine(),
    );
    title = ValueNotifier(null);
    notices = SongTitleNotices(
      player: player,
      localizations: lookupAppLocalizations(const Locale("en")),
      title: title,
    );
  });

  tearDown(() => notices.dispose());

  test("a copy that is coming along is told in the title, then removed", () {
    player.buffering.value = const RemoteProgress(
      500,
      1000,
      Duration(seconds: 2),
    );
    notices.bufferingChanged();

    expect(title.value, isNotNull);

    player.buffering.value = null;
    notices.bufferingChanged();

    expect(title.value, isNull);
  });

  test("a copy of unknown size is told too", () {
    player.buffering.value = const RemoteProgress(
      500,
      null,
      Duration(seconds: 2),
    );

    notices.bufferingChanged();

    expect(title.value, isNotNull);
  });

  test("a track that is not on this machine loading says so simply", () {
    player.engine.loading.value = true;
    notices.bufferingChanged();

    expect(title.value, notices.localizations.buffering);

    player.engine.loading.value = false;
    notices.bufferingChanged();

    expect(title.value, isNull);
  });

  test("the copy's progress takes the place of the simple notice", () {
    player.engine.loading.value = true;
    player.buffering.value = const RemoteProgress(
      500,
      1000,
      Duration(seconds: 2),
    );
    notices.bufferingChanged();

    expect(title.value, isNotNull);
    expect(title.value, isNot(notices.localizations.buffering));

    player.buffering.value = null;
    player.engine.loading.value = false;
    notices.bufferingChanged();

    expect(title.value, isNull);
  });

  test("a control that shows its own text keeps the title", () {
    title.value = "Volume: 50%";
    player.buffering.value = const RemoteProgress(
      500,
      1000,
      Duration(seconds: 2),
    );

    notices.bufferingChanged();

    expect(title.value, "Volume: 50%");

    player.buffering.value = null;
    notices.bufferingChanged();

    expect(title.value, "Volume: 50%");
  });

  test("no sort running leaves the title alone", () {
    notices.playlistChanged();

    expect(title.value, isNull);
  });

  test(
    "a URL, or a file that is not there, is no folder macOS refused",
    () async {
      expect(
        await notices.explainRefusedFolder(
          PlaylistEntry("https://example.com/a.mp3"),
          0,
        ),
        isFalse,
      );
      expect(
        await notices.explainRefusedFolder(
          PlaylistEntry("/nowhere/missing.mp3"),
          0,
        ),
        isFalse,
      );
      expect(title.value, isNull);
    },
  );

  testWidgets("a shown text takes the title for a few seconds", (tester) async {
    notices.show("Saved");
    expect(title.value, "Saved");

    await tester.pump(const Duration(seconds: 4));

    expect(title.value, isNull);
  });

  testWidgets("a sort that takes a while says so until it ends", (
    tester,
  ) async {
    // Long enough a list to be sorted in another isolate, which cannot answer
    // while only the test's clock moves.
    await tester.runAsync(
      () => player.playlist.add([
        for (var i = 0; i < 2000; i++) "http://radio.example/$i",
      ]),
    );
    var sorted = false;
    unawaited(
      player.playlist.sort(PlaylistSort.title).then((_) => sorted = true),
    );
    notices.playlistChanged();

    expect(title.value, isNull);
    await tester.pump(const Duration(milliseconds: 500));
    expect(title.value, notices.localizations.sortingPlaylist);

    while (!sorted) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 20)),
      );
      await tester.pump();
    }
    notices.playlistChanged();

    expect(title.value, isNull);
  });

  // macOS's media_kit build has no Speex decoder.
  test("a Speex track says it can't be played, and playback goes on", () async {
    final handled = await notices.explainUnplayable(
      PlaylistEntry("/music/talk.SPX"),
      0,
    );

    expect(handled, isFalse);
    expect(title.value, notices.localizations.macSpeexUnsupported);
  });

  test("Speex in an Ogg file is told by what is in it", () async {
    final dir = Directory.systemTemp.createTempSync("title_notices_speex");
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File("${dir.path}/talk.ogg")
      ..writeAsBytesSync([
        ..."OggS".codeUnits,
        ...List<int>.filled(22, 0),
        1, // One segment,
        8,
        ..."Speex   ".codeUnits,
      ]);

    await notices.explainUnplayable(PlaylistEntry(file.path), 0);

    expect(title.value, notices.localizations.macSpeexUnsupported);
  });

  test("another track that won't play says nothing about Speex", () async {
    expect(
      await notices.explainUnplayable(
        PlaylistEntry("/nowhere/missing.ogg"),
        0,
      ),
      isFalse,
    );
    expect(title.value, isNull);
  });

  group("a file on disk", () {
    late Directory dir;

    setUp(() => dir = Directory.systemTemp.createTempSync("title_notices"));

    tearDown(() {
      for (final file in dir.listSync()) {
        Process.runSync("chmod", ["644", file.path]);
      }
      dir.deleteSync(recursive: true);
    });

    test("that can be opened is no folder macOS refused", () async {
      final file = File("${dir.path}/ok.mp3")..writeAsBytesSync([0]);
      expect(
        await notices.explainRefusedFolder(PlaylistEntry(file.path), 0),
        isFalse,
      );
      expect(title.value, isNull);
    });

    test("that is refused says where to allow it, for a while", () async {
      final file = File("${dir.path}/denied.mp3")..writeAsBytesSync([0]);
      Process.runSync("chmod", ["000", file.path]);
      // A superuser reads it all the same.
      if (await file.open().then(
        (f) => f.close().then((_) => true),
        onError: (_) => false,
      )) {
        return;
      }
      final entry = PlaylistEntry(file.path);
      expect(await notices.explainRefusedFolder(entry, 0), isTrue);
      expect(title.value, isNotNull);
      // A notice that is showing keeps the title as it is.
      expect(await notices.explainRefusedFolder(entry, 0), isTrue);
    });
  }, skip: Platform.isWindows ? "no file modes" : false);
}
