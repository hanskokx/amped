import "dart:ui" show Size;

import "package:amped/src/mobile/mobile_window_state.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_skins/amped_skins.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

class _Skins implements SkinManager {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late PlayerState player;
  late int changes;
  late MobileWindowState state;
  late KeyValueStore settings;

  setUp(() {
    settings = MemoryKeyValueStore();
    player = PlayerAssembly.create(store: settings, engine: AudioEngine());
    changes = 0;
    state = MobileWindowState(
      player: player,
      skins: _Skins(),
      store: settings,
      changed: () => changes++,
    );
  });

  test("only the main window is there to start with", () {
    expect(state.isWindowVisible(SkinWindow.main), isTrue);
    expect(state.isWindowVisible(SkinWindow.pl), isFalse);
    expect(state.isWindowVisible(SkinWindow.library), isFalse);
    expect(state.visOpen, isFalse);
  });

  test("a window opens and closes, and the toggle follows it", () {
    state.setOpen(SkinWindow.pl, true);
    expect(state.isWindowVisible(SkinWindow.pl), isTrue);

    state.toggle(SkinWindow.pl);
    expect(state.isWindowVisible(SkinWindow.pl), isFalse);
  });

  test("the main window cannot be closed", () {
    state.setOpen(SkinWindow.main, false);

    expect(state.isWindowVisible(SkinWindow.main), isTrue);
  });

  test("opening the library or the visualizer tells listeners once", () {
    state.setLibraryOpen(true);
    state.setLibraryOpen(true);
    state.setVisOpen(true);

    expect(state.libraryOpen, isTrue);
    expect(state.visOpen, isTrue);
    expect(changes, 2);
  });

  test("which of the app's windows were open is kept", () async {
    state.setLibraryOpen(true);
    state.setVisOpen(true);
    await pumpEventQueue();

    final again = MobileWindowState(
      player: player,
      skins: _Skins(),
      store: settings,
      changed: () {},
    );
    await again.load();

    expect(again.libraryOpen, isTrue);
    expect(again.visOpen, isTrue);
  });

  test("a shaded window is as tall as the shade, and as wide as it was", () {
    final full = state.fullSize(SkinWindow.pl);
    expect(state.baseSize(SkinWindow.pl), full);

    player.togglePlShade();

    expect(state.isShaded(SkinWindow.pl), isTrue);
    expect(
      state.baseSize(SkinWindow.pl),
      Size(full.width, SkinWindow.shadeHeight),
    );
  });

  test("the sizes the screen sets are the ones the windows have", () {
    state.playlistSize = const Size(300, 400);

    expect(state.fullSize(SkinWindow.pl), const Size(300, 400));
  });
}
