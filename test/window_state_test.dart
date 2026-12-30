import "package:amped/src/app/window_state.dart";
import "package:amped_classic_skin/amped_classic_skin.dart" hide VideoWindow;
import "package:amped_skin/amped_skin.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";
import "package:window_dock/window_dock.dart";

/// A store that can't write how large the Playlist Editor is.
class _NoPlaylistSize extends MemoryKeyValueStore {
  @override
  Future<void> setDouble(String key, double value) async {
    if (key == "amped.window_pl_base_w") throw const FormatException("full");
    await super.setDouble(key, value);
  }
}

void main() {
  const screen = Rect.fromLTWH(0, 0, 1600, 1000);
  late MemoryKeyValueStore store;
  late DockManager<SkinWindow> dock;
  late WindowState state;
  late int changes;
  var shaded = <SkinWindow>{};
  var ownNotifier = false;

  final skin = ClassicSkin(
    const SkinInfo(name: "Amped Classic"),
    ClassicSkinData(name: "Amped Classic", images: const {}),
  );

  setUp(() {
    store = MemoryKeyValueStore();
    dock = DockManager(primary: SkinWindow.main, workAreas: () => [screen]);
    changes = 0;
    shaded = {};
    ownNotifier = false;
    state = WindowState(
      dock: dock,
      store: store,
      skin: () => skin,
      isShaded: shaded.contains,
      ownNotifier: () => ownNotifier,
      ownNotifierOrigin: (size) => Offset(1500 - size.width, 20),
      changed: () => changes++,
      savedPositions: {},
      sizes: {},
      scale: 1,
      mainScale: 1,
      workAreas: () => [screen],
    );
  });

  void place(SkinWindow window, Rect rect) => dock.register(window, rect: rect);

  group("sizes", () {
    test("a window has its default size, shaded or not", () {
      final full = state.baseSize(SkinWindow.main);
      expect(full, state.fullSize(SkinWindow.main));
      shaded.add(SkinWindow.main);
      expect(
        state.baseSize(SkinWindow.main),
        Size(full.width, SkinWindow.shadeHeight),
      );
    });

    test("a resizable window keeps the size it was given", () {
      state.sizes[SkinWindow.pl] = const Size(350, 290);
      expect(state.fullSize(SkinWindow.pl), const Size(350, 290));
    });

    test("scale applies to every window, the main one has its own", () {
      state
        ..scale = 2
        ..mainScale = 1.5;
      expect(state.scaleOf(SkinWindow.main), 1.5);
      expect(state.scaleOf(SkinWindow.pl), 2);
      expect(state.scaleOf(SkinWindow.notifier), 1);
      ownNotifier = true;
      expect(state.scaleOf(SkinWindow.notifier), 2);
      expect(
        state.scaled(SkinWindow.pl).width,
        state.baseSize(SkinWindow.pl).width * 2,
      );
      expect(
        state.scaled(SkinWindow.main).width,
        closeTo(state.baseSize(SkinWindow.main).width * 1.5, 1),
      );
    });

    test("a size snaps to the grid and stays within the limits", () {
      final snapped = WindowState.snapResizable(
        const Size(300, 200),
        SkinWindow.pl,
      );
      expect(snapped.width % 25, 0);
      expect(snapped.height % 29, 0);
      expect(
        WindowState.snapResizable(const Size(1, 1), SkinWindow.pl),
        SkinWindow.minResizableSize,
      );
      expect(
        WindowState.snapResizable(const Size(1, 1), SkinWindow.vis).width,
        325,
      );
    });
  });

  group("where a window first appears", () {
    test("the main window is centered on the screen", () {
      const size = Size(275, 116);
      expect(
        state.initialPosition(SkinWindow.main, size),
        screen.center - size.center(Offset.zero),
      );
    });

    test("with no screens it is centered in a default one", () {
      state = WindowState(
        dock: dock,
        store: store,
        skin: () => skin,
        isShaded: (_) => false,
        ownNotifier: () => false,
        ownNotifierOrigin: (_) => Offset.zero,
        changed: () {},
        savedPositions: {},
        sizes: {},
        scale: 1,
        mainScale: 1,
        workAreas: () => const [],
      );
      expect(
        state.initialPosition(SkinWindow.main, const Size(100, 100)),
        const Offset(590, 350),
      );
    });

    test("the others stack below the main window", () {
      place(SkinWindow.main, const Rect.fromLTWH(100, 100, 275, 116));
      expect(
        state.initialPosition(SkinWindow.eq, const Size(275, 116)),
        const Offset(100, 216),
      );
      place(SkinWindow.eq, const Rect.fromLTWH(100, 216, 275, 116));
      expect(
        state.initialPosition(SkinWindow.pl, const Size(275, 116)),
        const Offset(100, 332),
      );
    });

    test("a stacked window stays on the main window's screen", () {
      place(SkinWindow.main, const Rect.fromLTWH(1500, 900, 275, 116));
      final at = state.initialPosition(SkinWindow.eq, const Size(275, 116));
      expect(at.dx, 1325);
      expect(at.dy, 884);
    });

    test("a saved position is kept, pulled back onto a screen", () {
      state.savedPositions[SkinWindow.pl] = const Offset(300, 400);
      expect(
        state.initialPosition(SkinWindow.pl, const Size(275, 116)),
        const Offset(300, 400),
      );
      state.savedPositions[SkinWindow.pl] = const Offset(1590, 990);
      final pulled = state.initialPosition(SkinWindow.pl, const Size(275, 116));
      expect(pulled.dx, 1325);
    });

    test("the app's own notifier goes where the shell says", () {
      ownNotifier = true;
      expect(
        state.initialPosition(SkinWindow.notifier, const Size(300, 80)),
        const Offset(1200, 20),
      );
    });

    test("a skin's notifier with no layout goes to the origin", () {
      expect(
        state.initialPosition(SkinWindow.notifier, const Size(300, 80)),
        Offset.zero,
      );
    });
  });

  group("rescaling", () {
    test("every window scales about the main window, docked ones with it", () {
      place(SkinWindow.main, const Rect.fromLTWH(100, 100, 275, 116));
      place(SkinWindow.eq, const Rect.fromLTWH(100, 216, 275, 116));
      state.rescale(2);
      expect(state.scale, 2);
      expect(state.mainScale, 2);
      final main = dock.rectOf(SkinWindow.main)!;
      final eq = dock.rectOf(SkinWindow.eq)!;
      expect(main.topLeft, const Offset(100, 100));
      expect(eq.top, closeTo(100 + 116 * 2, 1));
      expect(eq.width, 550);
      expect(changes, 1);
    });

    test("a dragged main scale is reset first", () {
      place(SkinWindow.main, const Rect.fromLTWH(100, 100, 275, 116));
      state.mainScale = 1.5;
      state.rescale(2);
      expect(state.mainScale, 2);
    });

    test("the new main scale is saved at once", () async {
      place(SkinWindow.main, const Rect.fromLTWH(100, 100, 275, 116));
      state.rescale(2);
      await pumpEventQueue();
      expect(store.getDouble(WindowState.mainScaleKey), 2);
    });

    test("a window docked near the bottom of the screen stays on it", () {
      place(SkinWindow.main, const Rect.fromLTWH(100, 600, 275, 116));
      place(SkinWindow.eq, const Rect.fromLTWH(100, 716, 275, 116));
      state.rescale(2);
      final eq = dock.rectOf(SkinWindow.eq)!;
      expect(eq.width, 550);
      expect(eq.bottom, lessThanOrEqualTo(screen.bottom));
    });

    test("a window grown past the bottom of the screen is pulled back", () {
      place(SkinWindow.main, const Rect.fromLTWH(100, 100, 275, 116));
      place(SkinWindow.pl, const Rect.fromLTWH(700, 800, 275, 116));
      state.rescale(2);
      final pl = dock.rectOf(SkinWindow.pl)!;
      expect(pl.width, 550);
      expect(pl.bottom, lessThanOrEqualTo(screen.bottom));
    });
  });

  group("saving and loading", () {
    test("positions, sizes and the main scale round-trip", () async {
      place(SkinWindow.main, const Rect.fromLTWH(10, 20, 275, 116));
      place(SkinWindow.pl, const Rect.fromLTWH(10, 136, 275, 232));
      place(SkinWindow.notifier, const Rect.fromLTWH(5, 5, 300, 80));
      state
        ..mainScale = 1.5
        ..sizes[SkinWindow.pl] = const Size(350, 290);
      await state.save();

      final saved = await WindowState.loadSaved(store);
      expect(saved.positions[SkinWindow.main], const Offset(10, 20));
      expect(saved.positions[SkinWindow.pl], const Offset(10, 136));
      // The notifier is placed by its script each time.
      expect(saved.positions.containsKey(SkinWindow.notifier), isFalse);
      expect(saved.sizes[SkinWindow.pl], const Size(350, 290));
      expect(saved.mainScale, 1.5);
    });

    test("a size that can't be saved does not keep the others from "
        "it", () async {
      final sizes = _NoPlaylistSize();
      state = WindowState(
        dock: dock,
        store: sizes,
        skin: () => skin,
        isShaded: shaded.contains,
        ownNotifier: () => ownNotifier,
        ownNotifierOrigin: (size) => Offset.zero,
        changed: () => changes++,
        savedPositions: {},
        sizes: {
          SkinWindow.pl: const Size(350, 290),
          SkinWindow.library: const Size(600, 406),
        },
        scale: 1,
        mainScale: 1,
        workAreas: () => [screen],
      );

      await state.save();

      final saved = await WindowState.loadSaved(sizes);
      expect(saved.sizes.keys, [SkinWindow.library]);
    });

    test("nothing saved gives nothing", () async {
      final saved = await WindowState.loadSaved(store);
      expect(saved.positions, isEmpty);
      expect(saved.sizes, isEmpty);
      expect(saved.mainScale, isNull);
    });

    test("an Album Art window keeps the size of its cover", () async {
      await store.setDouble(
        "amped.window_${SkinWindow.albumArt.key}_base_w",
        301,
      );
      await store.setDouble(
        "amped.window_${SkinWindow.albumArt.key}_base_h",
        333,
      );
      final saved = await WindowState.loadSaved(store);
      expect(saved.sizes[SkinWindow.albumArt], const Size(301, 333));
    });

    test("an absurd saved scale is held to the limits", () async {
      await store.setDouble(WindowState.mainScaleKey, 99);
      final saved = await WindowState.loadSaved(store);
      expect(saved.mainScale, lessThan(99));
    });
  });
}
