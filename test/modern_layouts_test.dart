import "dart:ui";

import "package:amped/src/app/modern_layouts.dart";
import "package:amped/src/app/skinned_windows.dart";
import "package:amped/src/app/window_geometry.dart";
import "package:amped/src/app/window_state.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_wasabi/amped_wasabi.dart" show WasabiLayout;
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences/shared_preferences.dart";
import "package:window_dock/window_dock.dart";

final class _Classic extends Skin {
  _Classic() : super(const SkinInfo(name: "Classic"));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _WindowState implements WindowState {
  @override
  double mainScale = 1;

  @override
  final Map<SkinWindow, AppWindowController> controllers = {};

  final List<Size> scaledCalls = [];

  @override
  Size scaled(SkinWindow window) {
    scaledCalls.add(const Size(275, 116));
    return const Size(275, 116);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Dock implements DockManager<SkinWindow> {
  final List<SkinWindow> resized = [];

  @override
  void resize(SkinWindow window, Size size, {bool repin = true}) =>
      resized.add(window);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Geometry implements WindowGeometry {
  int shapes = 0;

  @override
  void applyShapes() => shapes++;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Windows implements SkinnedWindows {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Controller implements AppWindowController {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _WindowState windowState;
  late _Dock dock;
  late _Geometry geometry;
  late List<String> calls;
  late ModernLayouts layouts;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    windowState = _WindowState();
    dock = _Dock();
    geometry = _Geometry();
    calls = [];
    layouts = ModernLayouts(
      player: PlayerState(store: MemoryKeyValueStore(), engine: AudioEngine()),
      windowState: windowState,
      dock: dock,
      geometry: geometry,
      skinnedWindows: _Windows(),
      skin: _Classic.new,
      scripts: () => null,
      fitToAlbumArt: (
        window,
        size,
        frame, {
        min = Size.zero,
        max = Size.zero,
      }) => null,
      fitToVideo: (layout, size) => null,
      isShaded: (_) => false,
      toggleShade: (window) => calls.add("shade ${window.name}"),
      scriptsChanged: () => calls.add("scripts changed"),
      playerChanged: () => calls.add("player changed"),
      scheduleSave: () => calls.add("save"),
      changed: () => calls.add("changed"),
    );
  });

  test("a classic skin has no layout to switch to", () {
    expect(layouts.switchLayout(SkinWindow.main, "shade"), isFalse);
    expect(layouts.switchLayout(SkinWindow.main, null), isFalse);
    expect(calls, isEmpty);
  });

  test("shading with a classic skin toggles the player's flag only", () {
    layouts.toggleShade(SkinWindow.pl);

    expect(calls, ["shade pl"]);
  });

  test("a resize handle does nothing on a classic skin", () {
    layouts.resize("main", _FakeLayout(), const Size(300, 200));

    expect(calls, isEmpty);
  });

  test("the main window takes a new scale, and is saved", () {
    windowState.controllers[SkinWindow.main] = _Controller();

    layouts.setMainScale(2);

    expect(windowState.mainScale, 2);
    expect(dock.resized, [SkinWindow.main]);
    expect(geometry.shapes, 1);
    expect(calls, ["save", "changed"]);
  });

  test("the same scale again changes nothing", () {
    layouts.setMainScale(1);

    expect(calls, isEmpty);
    expect(dock.resized, isEmpty);
  });

  test("a scale before the main window is there is kept and saved", () {
    layouts.setMainScale(1.5);

    expect(windowState.mainScale, 1.5);
    expect(dock.resized, isEmpty);
    expect(calls, ["save", "changed"]);
  });
}

class _FakeLayout implements WasabiLayout {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
