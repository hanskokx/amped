import "package:amped/src/app/file_actions.dart";
import "package:amped/src/app/skinned_windows.dart";
import "package:amped/src/app/window_geometry.dart";
import "package:amped/src/app/window_state.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences/shared_preferences.dart";
import "package:window_dock/window_dock.dart";

final class _Skin extends Skin {
  _Skin() : super(const SkinInfo(name: "Fake"));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _WindowState implements WindowState {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Dock implements DockManager<SkinWindow> {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Geometry implements WindowGeometry {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Files implements FileActions {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late PlayerState player;
  late SkinnedWindows windows;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    player = PlayerState(store: MemoryKeyValueStore(), engine: AudioEngine());
    windows = SkinnedWindows(
      player: player,
      windowState: _WindowState(),
      dock: _Dock(),
      geometry: _Geometry(),
      files: _Files(),
      skin: _Skin.new,
      title: (window) => window.name,
      isOpen: (_) => true,
      closeRequested: (_) {},
      changed: () {},
    );
  });

  test("no window stays on top until the player asks for it", () {
    for (final window in SkinWindow.values) {
      expect(windows.staysOnTop(window), isFalse, reason: window.name);
    }
  });

  test("Always on top puts every window above the others", () {
    player.toggleAlwaysOnTop();

    for (final window in SkinWindow.values) {
      expect(windows.staysOnTop(window), isTrue, reason: window.name);
    }
  });

  test("the Video window can stay on top by itself", () {
    player.toggleVideoAlwaysOnTop();

    expect(windows.staysOnTop(SkinWindow.video), isTrue);
    expect(windows.staysOnTop(SkinWindow.main), isFalse);
  });
}
