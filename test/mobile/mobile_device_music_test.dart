import "dart:io";

import "package:amped/src/mobile/device_bridge.dart";
import "package:amped/src/mobile/device_music.dart";
import "package:amped/src/mobile/mobile_device_music.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

class _Bridge implements DeviceBridge {
  int asked = 0;

  @override
  Future<bool> audioAccess() async {
    asked++;
    return false;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Sources implements LibrarySourceManager {
  @override
  final KeyValueStore store = MemoryKeyValueStore();

  @override
  void attachFolders(WatchFolders folders, {required MediaLibrary library}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Bridge bridge;
  late int needed;
  late MobileDeviceMusic device;

  setUp(() {
    bridge = _Bridge();
    needed = 0;
    device = MobileDeviceMusic(
      bridge: bridge,
      player: PlayerState(store: MemoryKeyValueStore(), engine: AudioEngine()),
      sources: _Sources(),
      music: null,
      keepTags: (_) async {},
      accessNeeded: () => needed++,
    );
  });

  test("without the phone's music no location is a song of it", () {
    expect(device.music, isNull);
    expect(device.song("/a/b.mp3"), isNull);
    expect(device.song("amped-source://music/1"), isNull);
  });

  test("an address that is a URL is not an access problem", () async {
    final entry = PlaylistEntry("https://example.com/a.mp3");

    expect(await device.recoverAccess(entry, 0), isFalse);
    expect(bridge.asked, 0);
    expect(needed, 0);
  });

  test("a file that is not there is not an access problem either", () async {
    final entry = PlaylistEntry("/nowhere/missing.mp3");

    expect(await device.recoverAccess(entry, 0), isFalse);
    expect(bridge.asked, 0);
  });

  test("a file that is readable is not an access problem", () async {
    final dir = Directory.systemTemp.createTempSync("device_music");
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File("${dir.path}/a.mp3")..writeAsBytesSync([0]);
    expect(await device.recoverAccess(PlaylistEntry(file.path), 0), isFalse);
    expect(needed, 0);
  });

  test("a file refused to Amped says access is needed, once asked", () async {
    final dir = Directory.systemTemp.createTempSync("device_music");
    final file = File("${dir.path}/a.mp3")..writeAsBytesSync([0]);
    Process.runSync("chmod", ["000", file.path]);
    addTearDown(() {
      Process.runSync("chmod", ["644", file.path]);
      dir.deleteSync(recursive: true);
    });
    // A superuser reads it all the same.
    if (await file.open().then(
      (f) => f.close().then((_) => true),
      onError: (_) => false,
    )) {
      return;
    }
    expect(await device.recoverAccess(PlaylistEntry(file.path), 0), isTrue);
    expect(bridge.asked, 1);
    expect(needed, 1);
    // Asked before: no second question, only the notice.
    expect(await device.recoverAccess(PlaylistEntry(file.path), 0), isTrue);
    expect(bridge.asked, 1);
    expect(needed, 2);
  }, skip: Platform.isWindows ? "no file modes" : false);

  test(
    "on webOS folders are watched, and nobody is asked for access",
    () async {
      final dir = Directory.systemTemp.createTempSync("webos_music");
      addTearDown(() => dir.deleteSync(recursive: true));
      final webOS = MobileDeviceMusic(
        bridge: bridge,
        player: PlayerState(
          store: MemoryKeyValueStore(),
          engine: AudioEngine(),
        ),
        sources: _Sources(),
        music: null,
        keepTags: (_) async {},
        accessNeeded: () => needed++,
        webOS: true,
      );
      final music = webOS.music! as FolderMusic;
      addTearDown(music.dispose);

      await music.add(dir.path);
      await music.load();

      expect(music.folders, [dir.path]);
      expect(bridge.asked, 0);
    },
  );
}
