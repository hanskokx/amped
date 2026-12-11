import "dart:ui" show Locale;

import "package:amped/src/mobile/mobile_saved_playlists.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences/shared_preferences.dart";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final text = lookupAppLocalizations(const Locale("en"));
  late SavedPlaylists store;
  late List<String> messages;
  late MobileSavedPlaylists saving;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    store = SavedPlaylists();
    messages = [];
    saving = MobileSavedPlaylists(
      player: PlayerState(store: MemoryKeyValueStore(), engine: AudioEngine()),
      playlists: store,
      localizations: text,
      showMessage: messages.add,
      context: () => null,
      supportFolder: () async => "/nowhere",
      goHome: () {},
      showPlaylists: () {},
    );
  });

  test("an empty playlist is not saved, and says so", () async {
    await saving.saveList();

    expect(messages, [text.mobilePlaylistEmpty]);
    expect(store.playlists, isEmpty);
  });

  test("with no screen to ask on, a name is not given", () async {
    expect(await saving.askName("Name", "Mine"), isNull);
  });
}
