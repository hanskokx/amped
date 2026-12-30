import "dart:async";
import "dart:io";

import "package:amped/src/app/playlist_persistence.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel("plugins.flutter.io/path_provider");
  late Directory dir;

  setUp(() {
    dir = Directory.systemTemp.createTempSync("playlist_persistence_test");
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async => dir.path);
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    dir.deleteSync(recursive: true);
  });

  test("a quit waits for a save that is still being written", () async {
    final store = MemoryKeyValueStore();
    final player = PlayerState(store: store, engine: AudioEngine());
    final playlist = player.playlist;
    await playlist.add(["https://example.com/a.mp3"]);
    final file = File("${dir.path}/l.m3u");

    unawaited(playlist.save(file.path).then((saved) => saved.isSuccess));
    // The save has its text, so nothing counts as changed any more.
    await Future<void>.delayed(Duration.zero);
    expect(playlist.modified, isFalse);
    await PlaylistPersistence.playlistOnly(player, store).savePlaylist(
      playlist,
    );

    expect(file.existsSync(), isTrue);
  });
}
