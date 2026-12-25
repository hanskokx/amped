import "dart:typed_data";

import "package:amped/src/app/cast_playback.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_video_cast/amped_video_cast.dart";
import "package:flutter_test/flutter_test.dart";

class _Cast implements VideoCastController {
  final List<String> calls = [];
  String? castLocation;
  Uint8List? castPicture;

  @override
  bool holding = false;

  @override
  void failed() => calls.add("failed");

  @override
  Future<void> stop({bool silent = false}) async => calls.add("stop");

  @override
  Future<void> drop() async => calls.add("drop");

  @override
  Future<void> cast(
    CastTarget target,
    String location, {
    required String title,
    Uint8List? picture,
    Duration from = Duration.zero,
    double volume = 1,
    bool paused = false,
  }) async {
    calls.add("cast");
    castLocation = location;
    castPicture = picture;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Target implements CastTarget {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late PlayerState player;
  late _Cast chromecast;
  late Uint8List? cover;
  late bool found;
  late CastPlayback casting;

  setUp(() {
    player = PlayerState(store: MemoryKeyValueStore(), engine: AudioEngine());
    chromecast = _Cast();
    cover = null;
    found = true;
    casting = CastPlayback(
      player: player,
      chromecast: chromecast,
      readCover: (_) async => cover,
      resolve: (location) async =>
          found ? "https://signed.example/$location" : null,
    );
  });

  Future<void> play(String location) async {
    await player.playlist.add([location]);
    player.playing = true;
  }

  test("with nothing playing nothing is cast", () async {
    await casting.castTo(_Target());

    expect(chromecast.calls, isEmpty);
  });

  test("a track a device can play is cast with its cover", () async {
    cover = Uint8List.fromList([1, 2, 3]);
    await play("https://example.com/song.mp3");

    await casting.castTo(_Target());

    expect(chromecast.calls, ["cast"]);
    expect(chromecast.castLocation, "https://example.com/song.mp3");
    expect(chromecast.castPicture, cover);
  });

  test("a media server's track is cast by its signed address", () async {
    final location = SourceLocation.build("abs", "book1|f2.mp3");
    await play(location);

    await casting.castTo(_Target());

    expect(chromecast.castLocation, "https://signed.example/$location");
  });

  test("a track whose address is not found ends the cast", () async {
    chromecast.holding = true;
    found = false;
    await play(SourceLocation.build("abs", "book1|f2.mp3"));

    await casting.castTo(_Target());
    await pumpEventQueue();

    expect(chromecast.calls, ["failed", "drop"]);
  });

  test("a share's track gives the device no address", () async {
    SourceLocation.shareResolver = (_) async => "smb://ann:pw@nas/Music/a.mp3";
    addTearDown(() => SourceLocation.shareResolver = null);
    chromecast.holding = true;
    await play(SourceLocation.build("nas", "a.mp3"));

    await casting.castTo(_Target());
    await pumpEventQueue();

    expect(chromecast.calls, ["failed", "drop"]);
    expect(chromecast.castLocation, isNull);
  });

  test("an uncastable track drops the cast after the player is done", () async {
    chromecast.holding = true;
    found = false;
    await play(SourceLocation.build("abs", "book1|f2.mp3"));
    SourceLocation.shareResolver = (_) async => "smb://nas/Music/a.mp3";
    addTearDown(() => SourceLocation.shareResolver = null);
    SourceLocation.shareCheck = (_) => true;
    addTearDown(() => SourceLocation.shareCheck = null);

    final casted = casting.castTo(_Target());
    chromecast.calls.add("the player goes on");
    await casted;
    await pumpEventQueue();

    expect(chromecast.calls, ["failed", "the player goes on", "drop"]);
  });
}
