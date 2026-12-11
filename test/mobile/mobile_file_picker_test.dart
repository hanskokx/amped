import "dart:ui" show Locale;

import "package:amped/src/mobile/device_bridge.dart";
import "package:amped/src/mobile/mobile_file_picker.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences/shared_preferences.dart";

class _Bridge implements DeviceBridge {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late PlayerState player;
  late List<String> messages;
  late List<List<String>> played;
  late MobileFilePicker picker;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    player = PlayerState(store: MemoryKeyValueStore(), engine: AudioEngine());
    messages = [];
    played = [];
    picker = MobileFilePicker(
      player: player,
      bridge: _Bridge(),
      localizations: lookupAppLocalizations(const Locale("en")),
      music: () => null,
      supportFolder: () async => "/nowhere",
      showMessage: messages.add,
      accessNeeded: () => messages.add("access"),
      context: () => null,
      play: (locations) async => played.add(locations),
    );
  });

  test(
    "without the music folders of Android, adding a folder does nothing",
    () async {
      await picker.addMusicFolder();

      expect(messages, isEmpty);
    },
  );

  test("with no screen to ask on, a typed URL adds nothing", () async {
    await picker.addUrl();
    await picker.openUrl();

    expect(player.playlist.isEmpty, isTrue);
    expect(played, isEmpty);
  });
}
