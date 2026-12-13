import "dart:io";
import "dart:typed_data";

import "package:amped/src/app/cover_art.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_storage/amped_storage.dart";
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
  var refreshed = 0;

  setUp(() async {
    dir = Directory.systemTemp.createTempSync("cover_art");
    player = PlayerState(store: MemoryKeyValueStore(), engine: QuietEngine());
    calls = [];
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
      saveTags: (path, changes, {pictures}) async {},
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
  }, skip: !Platform.isMacOS);
}
