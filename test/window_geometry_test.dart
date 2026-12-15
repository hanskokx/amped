import "package:amped/src/app/window_geometry.dart";
import "package:amped/src/app/window_state.dart";
import "package:amped_classic_skin/amped_classic_skin.dart" hide VideoWindow;
import "package:amped_notifications/amped_notifications.dart";
import "package:amped_skin/amped_skin.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/painting.dart";
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart";

class _Controller implements AppWindowController {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  const screen = Rect.fromLTWH(0, 0, 1600, 1000);
  late DockManager<SkinWindow> dock;
  late WindowState state;
  late WindowGeometry geometry;
  var position = NotificationPosition.bottomRight;
  var ownNotifier = true;
  var areas = [screen];
  late int changes;

  final skin = ClassicSkin(
    const SkinInfo(name: "Amped Classic"),
    ClassicSkinData(name: "Amped Classic", images: const {}),
  );

  setUp(() {
    position = NotificationPosition.bottomRight;
    ownNotifier = true;
    areas = [screen];
    changes = 0;
    dock = DockManager(primary: SkinWindow.main, workAreas: () => areas);
    state = WindowState(
      dock: dock,
      store: MemoryKeyValueStore(),
      skin: () => skin,
      isShaded: (_) => false,
      ownNotifier: () => ownNotifier,
      ownNotifierOrigin: (_) => Offset.zero,
      changed: () {},
      savedPositions: {},
      sizes: {},
      scale: 1,
      mainScale: 1,
      workAreas: () => areas,
    );
    geometry = WindowGeometry(
      dock: dock,
      windowState: state,
      skin: () => skin,
      scripts: () => null,
      position: () => position,
      ownNotifier: () => ownNotifier,
      changed: () => changes++,
      workAreas: () => areas,
    );
  });

  group("the own notification's place", () {
    test("is a corner of the main window's screen", () {
      dock.register(
        SkinWindow.main,
        rect: const Rect.fromLTWH(10, 10, 275, 116),
      );
      const size = Size(300, 80);
      expect(
        geometry.ownNotifierOrigin(size),
        const Offset(1600 - 300 - 16, 1000 - 80 - 16),
      );
      position = NotificationPosition.topLeft;
      expect(geometry.ownNotifierOrigin(size), const Offset(16, 16));
    });

    test("follows the screen the main window is on", () {
      areas = [screen, const Rect.fromLTWH(1600, 0, 1000, 800)];
      dock.register(
        SkinWindow.main,
        rect: const Rect.fromLTWH(1700, 10, 275, 116),
      );
      expect(
        geometry.ownNotifierOrigin(const Size(300, 80)).dx,
        2600 - 300 - 16,
      );
    });

    test("falls back to a default screen when there are none", () {
      areas = [];
      expect(
        geometry.ownNotifierOrigin(const Size(300, 80)),
        const Offset(1280 - 300 - 16, 800 - 80 - 16),
      );
    });

    test(
      "is placed with its window, once, while the app's own popup shows",
      () {
        state.controllers[SkinWindow.notifier] = _Controller();
        dock.register(
          SkinWindow.notifier,
          rect: const Rect.fromLTWH(0, 0, 10, 10),
        );
        geometry.placeNotifier();
        final placed = dock.rectOf(SkinWindow.notifier)!;
        expect(placed.right, 1600 - 16);
        geometry.placeNotifier();
        expect(dock.rectOf(SkinWindow.notifier), placed);
      },
    );

    test("is left alone with no window, or a skin that has no layout", () {
      geometry.placeNotifier();
      state.controllers[SkinWindow.notifier] = _Controller();
      ownNotifier = false;
      dock.register(
        SkinWindow.notifier,
        rect: const Rect.fromLTWH(3, 3, 10, 10),
      );
      geometry.placeNotifier();
      expect(dock.rectOf(SkinWindow.notifier)!.topLeft, const Offset(3, 3));
      expect(geometry.notifierFade, 1);
      expect(changes, 0);
    });
  });

  group("transparent edges", () {
    const size = Size(200, 100);

    test("a window with no shape has no transparent margins", () {
      expect(
        WindowGeometry.transparentEdges(
          const [
            [Offset(0, 0), Offset(200, 0), Offset(200, 100), Offset(0, 100)],
          ],
          size,
          1,
        ),
        EdgeInsets.zero,
      );
    });

    test("a shape that leaves a margin empty gives it, in screen pixels", () {
      const region = [
        [Offset(10, 4), Offset(180, 4), Offset(180, 90), Offset(10, 90)],
      ];
      expect(
        WindowGeometry.transparentEdges(region, size, 1),
        const EdgeInsets.fromLTRB(10, 4, 20, 10),
      );
      expect(
        WindowGeometry.transparentEdges(region, size, 2),
        const EdgeInsets.fromLTRB(20, 8, 40, 20),
      );
    });

    test("a shape that reaches past the window has no negative margin", () {
      const region = [
        [Offset(-5, -5), Offset(210, -5), Offset(210, 110), Offset(-5, 110)],
      ];
      expect(
        WindowGeometry.transparentEdges(region, size, 1),
        EdgeInsets.zero,
      );
    });

    test("none without a region", () {
      expect(
        WindowGeometry.transparentEdges(null, const Size(100, 100), 1),
        EdgeInsets.zero,
      );
      expect(
        WindowGeometry.transparentEdges(const [], const Size(100, 100), 1),
        EdgeInsets.zero,
      );
      expect(
        WindowGeometry.transparentEdges(
          const [
            [Offset(5, 5)],
          ],
          Size.zero,
          1,
        ),
        EdgeInsets.zero,
      );
    });

    test("a degenerate region has none", () {
      expect(
        WindowGeometry.transparentEdges(
          const [
            [Offset(5, 5), Offset(5, 5)],
          ],
          const Size(100, 100),
          1,
        ),
        EdgeInsets.zero,
      );
    });

    test("are what the shape leaves empty, scaled", () {
      final edges = WindowGeometry.transparentEdges(
        const [
          [Offset(10, 20), Offset(90, 20), Offset(90, 70), Offset(10, 70)],
        ],
        const Size(100, 100),
        2,
      );
      expect(edges, const EdgeInsets.fromLTRB(20, 40, 20, 60));
    });
  });

  test("a classic skin's shapes are applied to every window", () {
    state.controllers[SkinWindow.main] = _Controller();
    dock.register(SkinWindow.main, rect: const Rect.fromLTWH(0, 0, 275, 116));
    geometry.applyShapes();
    expect(dock.rectOf(SkinWindow.main), isNotNull);
  });
}
