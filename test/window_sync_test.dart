import "dart:ui";

import "package:amped/src/app/dialog_manager.dart";
import "package:amped/src/app/modern_scripts.dart";
import "package:amped/src/app/modern_video.dart";
import "package:amped/src/app/skinned_windows.dart";
import "package:amped/src/app/video_window.dart";
import "package:amped/src/app/vis_controller.dart";
import "package:amped/src/app/window_geometry.dart";
import "package:amped/src/app/window_openness.dart";
import "package:amped/src/app/window_state.dart";
import "package:amped/src/app/window_sync.dart";
import "package:amped/src/common/amped_dialog.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_notifications/amped_notifications.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_wasabi/amped_wasabi.dart" show WasabiScriptRuntime;
import "package:flutter_test/flutter_test.dart";
import "package:shared_preferences/shared_preferences.dart";
import "package:window_dock/window_dock.dart";

final class _Classic extends Skin {
  _Classic() : super(const SkinInfo(name: "Classic"));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Native implements NativeWindow {
  _Native({required this.visible});

  bool visible;
  int hidden = 0;

  @override
  bool get isVisible => visible;

  @override
  void hide() => hidden++;

  @override
  void setSkipTaskbar(bool value) {}

  @override
  void setAlwaysOnTop(bool value) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _WindowState implements WindowState {
  _WindowState(this.player);

  final PlayerState player;

  @override
  final Map<SkinWindow, AppWindowController> controllers = {};

  @override
  double get scale => player.uiScale;

  @override
  Size scaled(SkinWindow window) => const Size(275, 116);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Dock implements DockManager<SkinWindow> {
  final Map<SkinWindow, _Native> natives = {};
  final Set<SkinWindow> visible = {};

  @override
  Iterable<SkinWindow> get windows => natives.keys;

  @override
  bool isVisible(SkinWindow id) => visible.contains(id);

  @override
  NativeWindow? nativeWindowOf(SkinWindow id) => natives[id];

  @override
  Rect? rectOf(SkinWindow id) => const Rect.fromLTWH(0, 0, 275, 116);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Windows implements SkinnedWindows {
  final List<SkinWindow> created = [];

  @override
  void create(SkinWindow window) => created.add(window);

  @override
  bool staysOnTop(SkinWindow window) => false;

  @override
  void applyLayoutFlags(SkinWindow window) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Video implements ModernVideo {
  @override
  bool windowShows = false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _VideoWindow implements VideoWindow {
  @override
  bool get shows => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Vis implements VisController {
  @override
  bool isOpen = false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Notifications implements NotificationsBloc {
  @override
  bool windowShows({required bool skinShown}) => false;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Controller implements AppWindowController {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Geometry implements WindowGeometry {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Scripts implements ModernScripts {
  @override
  WasabiScriptRuntime? get runtime => null;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _Dialogs implements DialogManager {
  @override
  final Map<AmpedDialog, AppWindowController> windows = {};

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late PlayerState player;
  late _WindowState windowState;
  late _Dock dock;
  late _Windows windows;
  late WindowSync sync;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    player = PlayerState(store: MemoryKeyValueStore(), engine: AudioEngine());
    windowState = _WindowState(player);
    dock = _Dock();
    windows = _Windows();
    final skin = _Classic();
    sync = WindowSync(
      player: player,
      windowState: windowState,
      dock: dock,
      skinnedWindows: windows,
      geometry: _Geometry(),
      dialogs: _Dialogs(),
      openness: WindowOpenness(
        player: player,
        modernVideo: _Video(),
        visualization: _Vis(),
        notifications: _Notifications(),
        skin: () => skin,
        scripts: () => null,
        playerChanged: () {},
        menusChanged: () {},
      ),
      videoWindow: _VideoWindow(),
      modernScripts: _Scripts(),
      skin: () => skin,
      trayHidden: () => false,
      ownNotifier: () => false,
      skipTaskbar: () => false,
    );
  });

  test("a window that should be open but is not there is created", () {
    sync.follow();

    expect(windows.created, [SkinWindow.main]);
  });

  test("a window that is there is not created again", () {
    windowState.controllers[SkinWindow.main] = _Controller();
    dock.visible.add(SkinWindow.main);
    dock.natives[SkinWindow.main] = _Native(visible: true);

    sync.follow();

    expect(windows.created, isEmpty);
  });

  test("a window the app hid that Flutter showed is hidden again", () {
    final shown = _Native(visible: true);
    final hidden = _Native(visible: false);
    windowState.controllers[SkinWindow.main] = _Controller();
    windowState.controllers[SkinWindow.pl] = _Controller();
    dock.natives[SkinWindow.main] = shown;
    dock.natives[SkinWindow.pl] = hidden;

    sync.keepClosedHidden();

    expect(shown.hidden, 1);
    expect(hidden.hidden, 0);
  });

  test("a window that is meant to show is left alone", () {
    final shown = _Native(visible: true);
    windowState.controllers[SkinWindow.main] = _Controller();
    dock.natives[SkinWindow.main] = shown;
    dock.visible.add(SkinWindow.main);

    sync.keepClosedHidden();

    expect(shown.hidden, 0);
  });
}
