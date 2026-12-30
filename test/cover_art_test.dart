import "dart:io";

import "package:amped/src/app/cover_art.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_tags/amped_tags.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";

import "shell_fakes.dart";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel("test/cover_art");
  late Directory dir;
  late PlayerState player;
  late CoverArt covers;
  late List<MethodCall> calls;
  late List<Map<TagField, String>> saved;
  late List<List<EmbeddedPicture>?> savedPictures;
  Uint8List? found;
  Exception? fetchFailure;
  var refreshed = 0;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync("cover_art");
    player = PlayerAssembly.create(
      store: MemoryKeyValueStore(),
      engine: QuietEngine(),
    );
    calls = [];
    saved = [];
    savedPictures = [];
    found = null;
    fetchFailure = null;
    refreshed = 0;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return null;
        });
    covers = CoverArt(
      player: player,
      channel: channel,
      refreshArt: () => refreshed++,
      saveTags: (path, changes, {pictures}) async {
        saved.add(changes);
        savedPictures.add(pictures);
      },
      fetch: ({required artist, required album}) async {
        if (fetchFailure case final Exception error) throw error;
        return found;
      },
      viaChannel: true,
    );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    dir.deleteSync(recursive: true);
  });

  String track(String name) =>
      (File("${dir.path}/$name")..writeAsBytesSync([0])).path;

  test("a cover file beside the track is its cover", () async {
    final path = track("song.mp3");
    File("${dir.path}/cover.jpg").writeAsBytesSync([1, 2, 3]);
    expect(await covers.readCoverBytes(path), Uint8List.fromList([1, 2, 3]));
  });

  test("a track with no cover anywhere has none", () async {
    expect(await covers.readCoverBytes(track("lonely.mp3")), isNull);
  });

  test("without a database a cover cannot be kept", () async {
    expect(await covers.storeCover(track("a.mp3"), Uint8List(1)), isFalse);
  });

  test("nothing can be fetched while nothing plays", () async {
    expect(covers.canGetAlbumArt, isFalse);
    await covers.getAlbumArt();
    expect(refreshed, 0);
  });

  test("a track without an artist and album cannot be looked up", () async {
    await player.playlist.add([track("untagged.mp3")]);
    expect(covers.canGetAlbumArt, isFalse);
    await covers.getAlbumArt();
    expect(calls, isEmpty);
  });

  test("a stream has no folder to open", () async {
    await player.playlist.add(["http://radio.example/s"]);
    covers.openAlbumArtFolder();
    await pumpEventQueue();
    expect(calls, isEmpty);
  });

  test("with nothing playing there is no folder to open", () async {
    covers.openAlbumArtFolder();
    await pumpEventQueue();
    expect(calls, isEmpty);
  });

  test("the track's folder is revealed in Finder", () async {
    await player.playlist.add([track("b.mp3")]);
    covers.openAlbumArtFolder();
    await pumpEventQueue();
    expect(calls.single.method, "revealInFinder");
  });

  group("the album art lookup", () {
    // A PNG's signature, enough to be told from other bytes.
    final png = Uint8List.fromList([
      0x89,
      0x50,
      0x4E,
      0x47,
      0x0D,
      0x0A,
      0x1A,
      0x0A,
      0,
      0,
      0,
      0,
    ]);

    Future<String> tagged() async {
      final path = track("tagged.mp3");
      await player.playlist.add([path]);
      player.playlist.currentEntry!
        ..artist = "Band"
        ..album = "LP";
      return path;
    }

    test("a track with an artist and album can be looked up", () async {
      await tagged();
      expect(covers.canGetAlbumArt, isTrue);
    });

    test("nothing found changes nothing", () async {
      await tagged();
      await covers.getAlbumArt();
      expect(saved, isEmpty);
      expect(refreshed, 0);
    });

    test("bytes that are no image are not kept", () async {
      await tagged();
      found = Uint8List.fromList([1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12]);
      await covers.getAlbumArt();
      expect(saved, isEmpty);
    });

    test("the cover found is embedded in the file", () async {
      await tagged();
      found = png;
      await covers.getAlbumArt();
      expect(saved, hasLength(1));
      expect(savedPictures.single!.single.mimeType, "image/png");
      expect(savedPictures.single!.single.type, ArtworkType.frontCover);
      expect(refreshed, 1);
    });

    test("a failing lookup is only logged", () async {
      await tagged();
      fetchFailure = Exception("offline");
      await covers.getAlbumArt();
      expect(saved, isEmpty);
    });
  });

  group("the database's covers", () {
    late SqliteTagCache cache;

    setUp(() async {
      cache = await SqliteTagCache.open("${dir.path}/tags.sqlite");
      player.playlist.tagCache = cache;
    });

    tearDown(() => cache.close());

    test("keep a cover for a file that cannot hold one", () async {
      final path = track("kept.wav");
      expect(await covers.storeCover(path, Uint8List.fromList([4, 5])), isTrue);
      expect(await covers.readCoverBytes(path), Uint8List.fromList([4, 5]));
    });

    test("a file that cannot hold a picture gets it in the database", () async {
      final path = track("wav.wav");
      await player.playlist.add([path]);
      player.playlist.currentEntry!
        ..artist = "Band"
        ..album = "LP";
      found = Uint8List.fromList([
        0x89,
        0x50,
        0x4E,
        0x47,
        0x0D,
        0x0A,
        0x1A,
        0x0A,
        0,
        0,
        0,
        0,
      ]);
      await covers.getAlbumArt();
      expect(refreshed, 1);
      expect(await covers.readCoverBytes(path), found);
    });
  });

  test("a source's cover is the source's own", () async {
    expect(
      await covers.readCoverBytes(SourceLocation.build("none", "x")),
      isNull,
    );
  });
}
