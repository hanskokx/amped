import "package:amped/src/mobile/device_bridge.dart";
import "package:amped/src/mobile/mobile_device_music.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences/shared_preferences.dart";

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
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _Bridge bridge;
  late int needed;
  late MobileDeviceMusic device;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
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
}
