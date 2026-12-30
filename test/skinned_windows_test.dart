import "package:amped/src/app/file_actions.dart";
import "package:amped/src/app/skinned_windows.dart";
import "package:amped/src/app/window_geometry.dart";
import "package:amped/src/app/window_state.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_classic_skin/amped_classic_skin.dart" hide VideoWindow;
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_notifications/amped_notifications.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart";

import "fake_windows.dart";
import "shell_fakes.dart";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeWindowHost host;
  late PlayerState player;
  late DockManager<SkinWindow> dock;
  late WindowState state;
  late SkinnedWindows windows;
  late List<SkinWindow> closed;
  var open = <SkinWindow>{SkinWindow.main};
  var changes = 0;
  late List<bool> minimized;

  final skin = ClassicSkin(
    const SkinInfo(name: "Amped Classic"),
    ClassicSkinData(name: "Amped Classic", images: const {}),
  );

  FakeWindow of(SkinWindow window) => state.controllers[window]! as FakeWindow;

  setUp(() {
    host = FakeWindowHost();
    final store = MemoryKeyValueStore();
    player = PlayerAssembly.create(store: store, engine: QuietEngine());
    dock = DockManager(primary: SkinWindow.main, workAreas: host.areas);
    closed = [];
    open = {SkinWindow.main};
    changes = 0;
    minimized = [];
    state = WindowState(
      dock: dock,
      store: store,
      skin: () => skin,
      isShaded: (_) => false,
      ownNotifier: () => true,
      ownNotifierOrigin: (_) => Offset.zero,
      changed: () {},
      savedPositions: {},
      sizes: {},
      scale: 1,
      mainScale: 1,
      workAreas: host.areas,
    );
    final geometry = WindowGeometry(
      dock: dock,
      windowState: state,
      skin: () => skin,
      scripts: () => null,
      position: () => NotificationPosition.bottomRight,
      ownNotifier: () => true,
      changed: () {},
      workAreas: host.areas,
    );
    windows = SkinnedWindows(
      player: player,
      windowState: state,
      dock: dock,
      geometry: geometry,
      files: FileActions(
        player: player,
        store: store,
        localizations: lookupAppLocalizations(const Locale("en")),
        channel: const MethodChannel("test/skinned_windows"),
        owner: () => null,
        installSkin: (path) async {},
        addPreset: (path) async {},
      ),
      skin: () => skin,
      title: (window) => "Amped ${window.name}",
      isOpen: (window) => open.contains(window),
      closeRequested: closed.add,
      changed: () => changes++,
      minimizedChanged: () => minimized.add(windows.isMinimized),
      nativeOf: host.nativeOf,
      createWindow: host.create,
    );
  });

  test("a window is made at its size, flagged and registered", () {
    windows.create(SkinWindow.main);
    final window = of(SkinWindow.main);
    expect(window.title, "Amped main");
    expect(window.size, state.scaled(SkinWindow.main));
    expect(window.native.transparent, isTrue);
    expect(window.native.alwaysOnTop, isFalse);
    expect(dock.rectOf(SkinWindow.main), isNotNull);
    expect(changes, 1);
  });

  test("the notifier floats above the others", () {
    windows.create(SkinWindow.notifier);
    expect(of(SkinWindow.notifier).native.alwaysOnTop, isTrue);
  });

  test("always on top puts every window above", () {
    player.setAlwaysOnTop(true);
    windows.create(SkinWindow.eq);
    expect(of(SkinWindow.eq).native.alwaysOnTop, isTrue);
    expect(windows.staysOnTop(SkinWindow.pl), isTrue);
  });

  test("the video window can stay on top alone", () {
    expect(windows.staysOnTop(SkinWindow.video), isFalse);
    player.toggleVideoAlwaysOnTop();
    expect(windows.staysOnTop(SkinWindow.video), isTrue);
    expect(windows.staysOnTop(SkinWindow.eq), isFalse);
  });

  test("a classic skin has no layout flags", () {
    expect(windows.layoutFlag(SkinWindow.main, "ontop"), isFalse);
    windows.applyLayoutFlags(SkinWindow.notifier);
    windows.applyLayoutFlags(SkinWindow.main);
  });

  test("the user's close is handed on, not done", () {
    windows.create(SkinWindow.eq);
    of(SkinWindow.eq).requestClose();
    expect(closed, [SkinWindow.eq]);
    expect(of(SkinWindow.eq).destroyed, isFalse);
  });

  group("the focus", () {
    test("goes to the next open window", () {
      open = {SkinWindow.main, SkinWindow.eq, SkinWindow.pl};
      windows.create(SkinWindow.main);
      windows.create(SkinWindow.eq);
      windows.create(SkinWindow.pl);
      of(SkinWindow.main).isActivated = true;
      windows.focusNext();
      expect(of(SkinWindow.eq).native.calls, contains("focus"));
      of(SkinWindow.main).isActivated = false;
      of(SkinWindow.pl).isActivated = true;
      windows.focusNext();
      expect(of(SkinWindow.main).native.calls, contains("focus"));
    });

    test("stays with one open window", () {
      windows.create(SkinWindow.main);
      windows.focusNext();
      expect(of(SkinWindow.main).native.calls, isNot(contains("focus")));
    });
  });

  group("the player's own window", () {
    test("is not minimized before it exists", () {
      expect(windows.isMinimized, isFalse);
      windows.activate();
      windows.minimize();
    });

    test("is brought back from minimized and to the front", () {
      windows.create(SkinWindow.main);
      of(SkinWindow.main).isMinimized = true;
      expect(windows.isMinimized, isTrue);
      windows.activate();
      expect(of(SkinWindow.main).isMinimized, isFalse);
      expect(of(SkinWindow.main).activations, 1);
      windows.minimize();
      expect(of(SkinWindow.main).native.calls, contains("minimize"));
    });

    test("tells when it is minimized or restored, by any means", () {
      windows.create(SkinWindow.main);
      // The window system reports resizes and focus the same way.
      of(SkinWindow.main).report();
      expect(minimized, isEmpty);
      of(SkinWindow.main).setMinimized(true);
      of(SkinWindow.main).report();
      expect(minimized, [true]);
      of(SkinWindow.main).setMinimized(false);
      expect(minimized, [true, false]);
    });
  });
}
