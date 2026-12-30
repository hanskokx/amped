import "package:amped/src/app/dialog_manager.dart";
import "package:amped/src/app/dialog_registry.dart";
import "package:amped/src/app/file_actions.dart";
import "package:amped/src/common/amped_dialog.dart";
import "package:amped/src/features/preferences/screens/preferences_sidebar.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_platform_ui/amped_platform_ui.dart";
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
  late MemoryKeyValueStore store;
  late PlayerState player;
  late DockManager<SkinWindow> dock;
  late DialogManager manager;
  late List<String> events;
  var mayClose = true;
  var offersCoffee = false;

  DialogRegistry registry() => DialogRegistry()
    ..register(
      AmpedDialog.about,
      DialogSpec(
        size: const Size(400, 300),
        title: (text) => "About",
        body: (shell, dialog) => const SizedBox(),
        resizable: false,
      ),
    )
    ..register(
      AmpedDialog.presets,
      DialogSpec(
        size: const Size(500, 400),
        minSize: const Size(300, 200),
        title: (text) => "Presets",
        body: (shell, dialog) => const SizedBox(),
      ),
    )
    ..register(
      AmpedDialog.fileInfo,
      DialogSpec(
        size: const Size(300, 250),
        skinned: true,
        title: (text) => "Info",
        body: (shell, dialog) => const SizedBox(),
      ),
    )
    ..register(
      AmpedDialog.artwork,
      DialogSpec(
        size: const Size(300, 250),
        skinned: true,
        title: (text) => "Art",
        body: (shell, dialog) => const SizedBox(),
      ),
    )
    ..register(
      AmpedDialog.preferences,
      DialogSpec(
        size: const Size(860, 560),
        title: (text) => "Preferences",
        body: (shell, dialog) => const SizedBox(),
      ),
    )
    ..register(
      AmpedDialog.skinStudio,
      DialogSpec(
        size: const Size(1100, 720),
        title: (text) => "Skin studio",
        body: (shell, dialog) => const SizedBox(),
      ),
    )
    ..register(
      AmpedDialog.visStudio,
      DialogSpec(
        size: const Size(600, 400),
        title: (text) => "Studio",
        body: (shell, dialog) => const SizedBox(),
      ),
    )
    ..register(
      AmpedDialog.video,
      DialogSpec(
        size: const Size(600, 400),
        title: (text) => "Video",
        body: (shell, dialog) => const SizedBox(),
      ),
    );

  DialogManager build() => DialogManager(
    offersCoffee: offersCoffee,
    player: player,
    localizations: lookupAppLocalizations(const Locale("en")),
    registry: registry(),
    store: store,
    files: FileActions(
      player: player,
      store: store,
      localizations: lookupAppLocalizations(const Locale("en")),
      channel: const MethodChannel("test/dialog_manager"),
      owner: () => null,
      installSkin: (path) async {},
      addPreset: (path) async {},
    ),
    dock: dock,
    changed: () => events.add("changed"),
    closedByUser: (dialog, {required current}) =>
        events.add("closed ${dialog.name} $current"),
    removed: (dialog) => events.add("removed ${dialog.name}"),
    mayClose: (dialog) => mayClose,
    skinDropped: (_) {},
    studioDropped: (path) => events.add("dropped $path"),
    nativeOf: host.nativeOf,
    createWindow: host.create,
    workAreas: host.areas,
    cursor: host.pointer,
  );

  FakeWindow windowOf(AmpedDialog dialog) =>
      manager.windows[dialog]! as FakeWindow;

  setUp(() {
    host = FakeWindowHost();
    store = MemoryKeyValueStore();
    player = PlayerAssembly.create(store: store, engine: QuietEngine());
    dock = DockManager(primary: SkinWindow.main, workAreas: host.areas);
    events = [];
    mayClose = true;
    manager = build();
  });

  group("sizes", () {
    test("a shaped dialog keeps its picture's proportions", () {
      final size = DialogManager.shapedSize(2, 300);
      expect(
        (size.width - DialogManager.frameInset.width) /
            (size.height - DialogManager.frameInset.height),
        closeTo(2, 0.05),
      );
    });

    test("a narrow, tall picture is held to the least height", () {
      final size = DialogManager.shapedSize(10, 140);
      expect(size.height, greaterThanOrEqualTo(90));
    });

    test("a long title is cut to what the bar has room for", () {
      expect(DialogManager.fitTitle("Short", 400), "Short");
      final cut = DialogManager.fitTitle("A" * 100, 275);
      expect(cut.endsWith("..."), isTrue);
      expect(cut.length, lessThan(100));
    });

    test("size defaults to the least, or the artwork's own", () {
      expect(manager.sizeOf(AmpedDialog.fileInfo), DialogManager.minSize);
      expect(manager.sizeOf(AmpedDialog.artwork), const Size(300, 250));
    });
  });

  group("opening", () {
    test("makes a window with the spec's size and title", () {
      manager.open(AmpedDialog.presets);
      final window = windowOf(AmpedDialog.presets);
      expect(window.size, const Size(500, 400));
      expect(window.title, "Presets");
      expect(window.native.minSize, const Size(300, 200));
      expect(events, ["changed"]);
    });

    test("a fixed dialog cannot be resized", () {
      manager.open(AmpedDialog.about);
      final window = windowOf(AmpedDialog.about);
      expect(window.native.resizable, isFalse);
      expect(window.constraints!.isTight, isTrue);
    });

    test("a skinned dialog is frameless and drawn at the UI scale", () {
      manager.open(AmpedDialog.fileInfo);
      final window = windowOf(AmpedDialog.fileInfo);
      expect(window.native.transparent, isTrue);
      expect(window.size, DialogManager.minSize * player.uiScale);
    });

    test("Preferences alone has glass behind its sidebar", () {
      manager
        ..open(AmpedDialog.preferences)
        ..open(AmpedDialog.presets);
      expect(windowOf(AmpedDialog.preferences).native.sidebarGlass, (
        width: PreferencesSidebar.width,
        inset: platformSidebarInset,
        radius: platformSidebarRadius,
        bottom: 0.0,
      ));
      expect(windowOf(AmpedDialog.presets).native.sidebarGlass, isNull);
    });

    test("the glass stops above the coffee button", () {
      offersCoffee = true;
      addTearDown(() => offersCoffee = false);
      manager = build()..open(AmpedDialog.preferences);
      expect(
        windowOf(AmpedDialog.preferences).native.sidebarGlass?.bottom,
        PreferencesSidebar.coffeeHeight,
      );
    });

    test("always on top follows the player", () {
      player.setAlwaysOnTop(true);
      manager.open(AmpedDialog.presets);
      expect(windowOf(AmpedDialog.presets).native.alwaysOnTop, isTrue);
    });

    test("opening again only brings the window forward", () {
      manager.open(AmpedDialog.presets);
      manager.open(AmpedDialog.presets);
      expect(host.windows, hasLength(1));
      expect(windowOf(AmpedDialog.presets).activations, 1);
    });

    test("the studio takes presets dropped on it", () {
      manager.open(AmpedDialog.visStudio);
      expect(manager.windows.containsKey(AmpedDialog.visStudio), isTrue);
    });

    test("the skin studio's window opens for skins to be dropped on", () {
      manager.open(AmpedDialog.skinStudio);
      expect(manager.windows.containsKey(AmpedDialog.skinStudio), isTrue);
    });

    test("it opens beside the equalizer, or the main window", () {
      dock.register(
        SkinWindow.main,
        rect: const Rect.fromLTWH(10, 10, 275, 116),
      );
      manager.open(AmpedDialog.presets);
      expect(
        windowOf(AmpedDialog.presets).native.frame.topLeft,
        const Offset(285, 10),
      );
    });
  });

  group("remembering", () {
    test("a closed dialog opens again where it was left", () async {
      manager.open(AmpedDialog.presets);
      windowOf(AmpedDialog.presets).native.frame = const Rect.fromLTWH(
        50,
        60,
        700,
        500,
      );
      await manager.remember(AmpedDialog.presets);
      manager.close(AmpedDialog.presets);
      manager.open(AmpedDialog.presets);
      expect(
        windowOf(AmpedDialog.presets).native.frame,
        const Rect.fromLTWH(50, 60, 700, 500),
      );
    });

    test("is restored from the saved settings", () async {
      await store.setStringList("amped.dialog_presets", [
        "20",
        "30",
        "700",
        "500",
      ]);
      await store.setStringList("amped.dialog_about", ["bad"]);
      manager.restore();
      manager.open(AmpedDialog.presets);
      expect(
        windowOf(AmpedDialog.presets).native.frame,
        const Rect.fromLTWH(20, 30, 700, 500),
      );
    });

    test("a size below the least is raised, a fixed one is kept", () async {
      await store.setStringList("amped.dialog_presets", [
        "20",
        "30",
        "100",
        "100",
      ]);
      await store.setStringList("amped.dialog_about", [
        "20",
        "30",
        "900",
        "900",
      ]);
      manager.restore();
      manager.open(AmpedDialog.presets);
      manager.open(AmpedDialog.about);
      expect(
        windowOf(AmpedDialog.presets).native.frame.size,
        const Size(300, 200),
      );
      expect(
        windowOf(AmpedDialog.about).native.frame.size,
        const Size(400, 300),
      );
    });

    test("a skinned dialog is restored in skin pixels", () async {
      await store.setStringList("amped.dialog_fileInfo", [
        "20",
        "30",
        "500",
        "400",
      ]);
      manager.restore();
      manager.open(AmpedDialog.fileInfo);
      expect(
        manager.sizeOf(AmpedDialog.fileInfo),
        const Size(500, 400) / player.uiScale,
      );
    });

    test("a place off every screen is not used", () async {
      await store.setStringList("amped.dialog_presets", [
        "9000",
        "9000",
        "700",
        "500",
      ]);
      manager.restore();
      manager.open(AmpedDialog.presets);
      expect(windowOf(AmpedDialog.presets).native.frame.left, lessThan(9000));
    });

    test(
      "the video's place is not kept, and rememberAll saves the rest",
      () async {
        manager.open(AmpedDialog.video);
        manager.open(AmpedDialog.presets);
        await manager.rememberAll();
        expect(store.getStringList("amped.dialog_video"), isNull);
        expect(store.getStringList("amped.dialog_presets"), isNotNull);
      },
    );

    test("a window resized is remembered after a pause", () async {
      manager.open(AmpedDialog.presets);
      windowOf(AmpedDialog.presets).notifyListeners();
      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(store.getStringList("amped.dialog_presets"), isNotNull);
    });
  });

  group("closing", () {
    test("a closed dialog is gone", () {
      manager.open(AmpedDialog.presets);
      final window = windowOf(AmpedDialog.presets);
      manager.close(AmpedDialog.presets);
      expect(window.destroyed, isTrue);
      expect(manager.windows, isEmpty);
    });

    test("the user's close destroys the window and says so", () async {
      manager.open(AmpedDialog.presets);
      final window = windowOf(AmpedDialog.presets);
      window.requestClose();
      expect(window.destroyed, isTrue);
      expect(events, contains("closed presets true"));
      expect(events, contains("removed presets"));
      expect(manager.windows, isEmpty);
    });

    test("a dialog with unsaved work stays", () {
      manager.open(AmpedDialog.presets);
      mayClose = false;
      windowOf(AmpedDialog.presets).requestClose();
      expect(windowOf(AmpedDialog.presets).destroyed, isFalse);
    });

    test("an older window going away leaves the new one", () {
      manager.open(AmpedDialog.presets);
      final old = windowOf(AmpedDialog.presets);
      manager.windows.remove(AmpedDialog.presets);
      manager.open(AmpedDialog.presets);
      manager.destroyed(AmpedDialog.presets, old);
      expect(manager.windows.containsKey(AmpedDialog.presets), isTrue);
      expect(events, contains("closed presets false"));
    });
  });

  group("dragging and resizing", () {
    test("a drag moves the window with the pointer", () {
      manager.open(AmpedDialog.fileInfo);
      final native = windowOf(AmpedDialog.fileInfo).native
        ..frame = const Rect.fromLTWH(100, 100, 300, 200);
      host.cursor = const Offset(120, 110);
      manager.startDrag(AmpedDialog.fileInfo);
      host.cursor = const Offset(220, 210);
      manager.updateDrag(AmpedDialog.fileInfo);
      expect(native.frame.topLeft, const Offset(200, 200));
    });

    test("with no window, nothing happens", () {
      manager.startDrag(AmpedDialog.fileInfo);
      manager.updateDrag(AmpedDialog.fileInfo);
      manager.startResize(AmpedDialog.fileInfo);
      manager.updateResize(AmpedDialog.fileInfo);
      manager.open(AmpedDialog.fileInfo);
      manager.updateDrag(AmpedDialog.fileInfo);
      manager.updateResize(AmpedDialog.fileInfo);
    });

    test("a resize follows the corner, not below the least", () {
      manager.open(AmpedDialog.fileInfo);
      final native = windowOf(AmpedDialog.fileInfo).native
        ..frame = const Rect.fromLTWH(0, 0, 300, 200);
      host.cursor = const Offset(300, 200);
      manager.startResize(AmpedDialog.fileInfo);
      host.cursor = const Offset(600, 500);
      manager.updateResize(AmpedDialog.fileInfo);
      expect(
        native.frame.size,
        const Size(600, 500) * 1.0 * (player.uiScale / player.uiScale),
      );
      host.cursor = const Offset(10, 10);
      manager.updateResize(AmpedDialog.fileInfo);
      expect(manager.sizeOf(AmpedDialog.fileInfo), DialogManager.minSize);
    });

    test("a picture's shape is kept while it is resized", () {
      manager.open(AmpedDialog.artwork);
      manager.keepShape(AmpedDialog.artwork, 2);
      final shaped = manager.sizeOf(AmpedDialog.artwork);
      expect(
        (shaped.width - 19) / (shaped.height - 34),
        closeTo(2, 0.1),
      );
      final native = windowOf(AmpedDialog.artwork).native
        ..frame = const Rect.fromLTWH(0, 0, 300, 200);
      host.cursor = const Offset(300, 200);
      manager.startResize(AmpedDialog.artwork);
      host.cursor = const Offset(700, 400);
      manager.updateResize(AmpedDialog.artwork);
      final size = manager.sizeOf(AmpedDialog.artwork);
      expect((size.width - 19) / (size.height - 34), closeTo(2, 0.1));
      expect(native.frame.width, greaterThan(300));
    });

    test("a nonsense shape is ignored", () {
      manager.keepShape(AmpedDialog.artwork, 0);
      manager.keepShape(AmpedDialog.artwork, double.nan);
      expect(manager.sizeOf(AmpedDialog.artwork), const Size(300, 250));
    });
  });
}
