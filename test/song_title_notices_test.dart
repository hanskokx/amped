import "dart:ui" show Locale;

import "package:amped/src/app/song_title_notices.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/foundation.dart" show ValueNotifier;
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences/shared_preferences.dart";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late PlayerState player;
  late ValueNotifier<String?> title;
  late SongTitleNotices notices;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    player = PlayerState(store: MemoryKeyValueStore(), engine: AudioEngine());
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
}
