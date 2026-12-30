import "package:amped/src/app/dialog_manager.dart";
import "package:amped/src/app/dialog_registry.dart";
import "package:amped/src/app/file_actions.dart";
import "package:amped/src/app/video_window.dart";
import "package:amped/src/app/window_state.dart";
import "package:amped/src/common/amped_dialog.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_classic_skin/amped_classic_skin.dart"
    show ClassicSkin, ClassicSkinData, videoWindowInsets;
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart";

import "fake_windows.dart";
import "shell_fakes.dart";

void main() {
  const frame = videoWindowInsets;
  const picture = Size(320, 240);

  test("the Video window takes the picture's shape at the dragged width", () {
    final width = 320 + frame.horizontal;

    final size = VideoWindow.fitToPicture(
      SkinWindow.video,
      Size(width, 10),
      picture,
    );

    expect(size, Size(width, 240 + frame.vertical));
  });

  test("a wider window grows taller in step with the picture", () {
    final size = VideoWindow.fitToPicture(
      SkinWindow.video,
      Size(640 + frame.horizontal, 10),
      picture,
    )!;

    expect(size.height, 480 + frame.vertical);
  });

  test("other windows, no picture and an empty picture keep their size", () {
    const size = Size(400, 300);

    expect(VideoWindow.fitToPicture(SkinWindow.main, size, picture), isNull);
    expect(VideoWindow.fitToPicture(SkinWindow.video, size, null), isNull);
    expect(
      VideoWindow.fitToPicture(SkinWindow.video, size, Size.zero),
      isNull,
    );
  });

  group("the window", () {
    late FakeWindowHost host;
    late FakeVideoEngine engine;
    late PlayerState player;
    late DockManager<SkinWindow> dock;
    late DialogManager dialogs;
    late WindowState state;
    late VideoWindow video;
    late List<String> calls;
    var open = true;
    var hidden = false;
    final skin = ClassicSkin(
      const SkinInfo(name: "Amped Classic"),
      ClassicSkinData(name: "Amped Classic", images: const {}),
    );

    setUp(() {
      host = FakeWindowHost();
      final store = MemoryKeyValueStore();
      engine = FakeVideoEngine();
      player = PlayerAssembly.create(
        store: store,
        engine: QuietEngine(),
        video: engine,
      );
      dock = DockManager(primary: SkinWindow.main, workAreas: host.areas);
      calls = [];
      open = true;
      hidden = false;
      final localizations = lookupAppLocalizations(const Locale("en"));
      dialogs = DialogManager(
        player: player,
        localizations: localizations,
        registry: DialogRegistry()
          ..register(
            AmpedDialog.video,
            DialogSpec(
              size: const Size(640, 480),
              title: (text) => "Video",
              body: (shell, dialog) => const SizedBox(),
            ),
          ),
        store: store,
        files: FileActions(
          player: player,
          store: store,
          localizations: localizations,
          channel: const MethodChannel("test/video_window"),
          owner: () => null,
          installSkin: (path) async {},
          addPreset: (path) async {},
        ),
        dock: dock,
        changed: () {},
        closedByUser: (dialog, {required current}) {},
        removed: (dialog) {},
        mayClose: (dialog) => true,
        skinDropped: (_) {},
        studioDropped: (path) {},
        nativeOf: host.nativeOf,
        createWindow: host.create,
        workAreas: host.areas,
        cursor: host.pointer,
      );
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
      video = VideoWindow(
        player: player,
        dialogs: dialogs,
        windowState: state,
        dock: dock,
        skin: () => skin,
        scripts: () => null,
        hiddenToTray: () => hidden,
        isOpen: (window) => open,
        create: (window) => calls.add("create ${window.name}"),
        resize: (window, size) =>
            calls.add("resize ${window.name} ${size.width}x${size.height}"),
        resizeModern: (id, layout, size) => calls.add("modern $id"),
        nativeOf: host.nativeOf,
      );
    });

    test("the 1x and 2x buttons size it to the picture", () {
      video.zoom(1);
      video.zoom(2);
      expect(calls, [
        "resize video ${1920 + frame.horizontal}x${1080 + frame.vertical}",
        "resize video ${3840 + frame.horizontal}x${2160 + frame.vertical}",
      ]);
    });

    test("a classic skin has no modern zoom", () {
      video.zoomModern(1);
      expect(calls, isEmpty);
    });

    test("fullscreen needs a playing video", () {
      video.toggleFullscreen();
      expect(host.windows, isEmpty);
    });

    test("fullscreen opens over everything and leaves again", () {
      engine.active = true;
      video.toggleFullscreen();
      final window = host.windows.single;
      expect(window.native.fullscreen, isTrue);
      expect(window.native.calls, contains("focus"));
      expect(video.shows, isFalse);
      video.toggleFullscreen();
      expect(window.native.fullscreen, isFalse);
      expect(window.destroyed, isTrue);
      expect(video.shows, isTrue);
    });

    test("the window is made when it should show, and hidden after", () {
      video.sync();
      expect(calls, ["create video"]);
      state.controllers[SkinWindow.video] = FakeWindow(size: Size.zero);
      dock.register(
        SkinWindow.video,
        rect: const Rect.fromLTWH(0, 0, 275, 116),
      );
      hidden = true;
      video.sync();
      expect(dock.isVisible(SkinWindow.video), isFalse);
      hidden = false;
      video.sync();
      expect(dock.isVisible(SkinWindow.video), isTrue);
    });

    test("a window that should not show is not made", () {
      open = false;
      video.sync();
      expect(calls, isEmpty);
    });

    test("fitting waits for the window, then follows the picture", () {
      video.fit();
      expect(calls, isEmpty);
      state.controllers[SkinWindow.video] = FakeWindow(size: Size.zero);
      video.fit();
      expect(calls.single, startsWith("resize video"));
    });
  });
}
