import "package:amped/src/player/window_layout.dart";
import "package:amped/src/player/window_layout_state.dart";
import "package:amped/src/player/window_layout_store.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

import "failing_store.dart";

void main() {
  late MemoryKeyValueStore store;
  late WindowLayout layout;
  late int notified;

  WindowLayout over(
    KeyValueStore store, [
    WindowLayoutState initial = const WindowLayoutState(),
  ]) {
    final WindowLayout made = WindowLayout(
      store: WindowLayoutStore(store: store),
      initial: initial,
    )..addListener(() => notified++);
    addTearDown(made.dispose);
    return made;
  }

  setUp(() {
    store = MemoryKeyValueStore();
    notified = 0;
    layout = over(store);
  });

  /// Each flag with a setter: its key, how to set it and how to read it.
  final List<
    ({
      String key,
      void Function(WindowLayout layout, bool value) set,
      bool Function(WindowLayout layout) read,
    })
  >
  flags = [
    (
      key: "amped.eq_open",
      set: (layout, value) => layout.setEqOpen(value),
      read: (layout) => layout.eqOpen,
    ),
    (
      key: "amped.main_open",
      set: (layout, value) => layout.setMainOpen(value),
      read: (layout) => layout.mainOpen,
    ),
    (
      key: "amped.pl_open",
      set: (layout, value) => layout.setPlOpen(value),
      read: (layout) => layout.plOpen,
    ),
    (
      key: "amped.video_open",
      set: (layout, value) => layout.setVideoOpen(value),
      read: (layout) => layout.videoOpen,
    ),
    (
      key: "amped.library_open",
      set: (layout, value) => layout.setLibraryOpen(value),
      read: (layout) => layout.libraryOpen,
    ),
    (
      key: "amped.albumart_open",
      set: (layout, value) => layout.setAlbumArtOpen(value),
      read: (layout) => layout.albumArtOpen,
    ),
    (
      key: "amped.time_remaining",
      set: (layout, value) => layout.setTimeRemaining(value),
      read: (layout) => layout.timeRemaining,
    ),
    (
      key: "amped.always_on_top",
      set: (layout, value) => layout.setAlwaysOnTop(value),
      read: (layout) => layout.alwaysOnTop,
    ),
  ];

  for (final flag in flags) {
    test("${flag.key} is saved and told once, when it changes", () async {
      final bool initial = flag.read(layout);
      flag.set(layout, initial);
      await pumpEventQueue();
      expect(store.keys, isEmpty);
      expect(notified, 0);

      flag.set(layout, !initial);
      await pumpEventQueue();
      expect(flag.read(layout), !initial);
      expect(store.keys, {flag.key});
      expect(store.getBool(flag.key), !initial);
      expect(notified, 1);
    });
  }

  test("only the main window is open at first", () {
    expect(layout.mainOpen, isTrue);
    expect(
      [for (final flag in flags) flag.read(layout)].where((on) => on),
      hasLength(1),
    );
  });

  test("each toggle flips its flag, saves it and tells once", () async {
    layout
      ..toggleWindowShade()
      ..toggleEqShade()
      ..togglePlShade()
      ..toggleTimeRemaining();
    await pumpEventQueue();

    expect(layout.windowShade, isTrue);
    expect(layout.eqShade, isTrue);
    expect(layout.plShade, isTrue);
    expect(layout.timeRemaining, isTrue);
    expect(notified, 4);
    expect(store.getBool("amped.window_shade"), isTrue);
    expect(store.getBool("amped.eq_shade"), isTrue);
    expect(store.getBool("amped.pl_shade"), isTrue);
    expect(store.getBool("amped.time_remaining"), isTrue);
  });

  group("shading every window", () {
    test("shades those that are not, then unshades them, telling once "
        "each time", () async {
      layout.togglePlShade();
      expect(layout.allShadesShaded, isFalse);
      notified = 0;

      layout.toggleAllShades();
      expect(layout.allShadesShaded, isTrue);
      expect(notified, 1);

      layout.toggleAllShades();
      await pumpEventQueue();
      expect(
        (layout.windowShade, layout.eqShade, layout.plShade),
        (false, false, false),
      );
      expect(notified, 2);
      expect(store.getBool("amped.window_shade"), isFalse);
      expect(store.getBool("amped.eq_shade"), isFalse);
      expect(store.getBool("amped.pl_shade"), isFalse);
    });

    test("leaves a window that is shaded already as it is", () async {
      final WindowLayout shaded = over(
        store,
        const WindowLayoutState(windowShade: true),
      )..toggleAllShades();
      await pumpEventQueue();

      expect(shaded.allShadesShaded, isTrue);
      expect(store.keys, {"amped.eq_shade", "amped.pl_shade"});
    });
  });

  group("always on top", () {
    test("goes from every window to the Video window alone or none", () async {
      layout.toggleAlwaysOnTop();
      await pumpEventQueue();
      expect((layout.alwaysOnTop, layout.videoAlwaysOnTop), (true, false));
      expect(store.getBool("amped.always_on_top"), isTrue);
      expect(store.getBool("amped.video_always_on_top"), isFalse);

      layout.toggleVideoAlwaysOnTop();
      expect((layout.alwaysOnTop, layout.videoAlwaysOnTop), (false, false));

      layout.toggleVideoAlwaysOnTop();
      await pumpEventQueue();
      expect((layout.alwaysOnTop, layout.videoAlwaysOnTop), (false, true));
      expect(store.getBool("amped.video_always_on_top"), isTrue);

      layout.toggleAlwaysOnTop();
      expect((layout.alwaysOnTop, layout.videoAlwaysOnTop), (true, false));
      expect(notified, 4);
    });
  });

  group("the scale", () {
    test("is clamped, saved, and toggles between 1x and 2x", () async {
      layout.setUiScale(5);
      expect(layout.uiScale, 2);
      expect(notified, 1);
      layout.setUiScale(2);
      expect(notified, 1);

      layout.toggleUiScale();
      expect(layout.uiScale, 1);
      layout.toggleUiScale();
      await pumpEventQueue();
      expect(layout.uiScale, 2);
      expect(store.getDouble("amped.ui_scale"), 2);
      expect(notified, 3);
    });

    test("of 3 that was read is used as 2", () {
      expect(over(store, const WindowLayoutState(uiScale: 3)).uiScale, 2);
    });
  });

  test("starts as it is told", () {
    final WindowLayout started = over(
      store,
      const WindowLayoutState(
        eqOpen: true,
        eqShade: true,
        mainOpen: false,
        plOpen: true,
        plShade: true,
        windowShade: true,
        alwaysOnTop: true,
        videoAlwaysOnTop: true,
        videoOpen: true,
        libraryOpen: true,
        albumArtOpen: true,
        timeRemaining: true,
        uiScale: 1.5,
      ),
    );
    for (final flag in flags) {
      expect(
        flag.read(started),
        flag.key != "amped.main_open",
        reason: flag.key,
      );
    }
    expect(started.allShadesShaded, isTrue);
    expect(started.videoAlwaysOnTop, isTrue);
    expect(started.uiScale, 1.5);
    expect(notified, 0);
  });

  test("a change that can't be saved holds, and is logged", () async {
    final MemoryInterface log = MemoryInterface(now: DateTime.now);
    Arcane.logger.reset();
    await Arcane.logger.registerInterface(log);
    addTearDown(Arcane.logger.reset);
    final WindowLayout unsaved = over(FailingStore())..setEqOpen(true);
    await pumpEventQueue();

    expect(unsaved.eqOpen, isTrue);
    expect(log.text, contains("[WindowLayoutStore][saveEqOpen]"));
    expect(log.text, contains("The setting holds for this run only"));
  });
}
