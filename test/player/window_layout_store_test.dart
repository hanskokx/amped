import "package:amped/src/player/window_layout_state.dart";
import "package:amped/src/player/window_layout_store.dart";
import "package:amped_core/amped_core.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

import "failing_store.dart";

void main() {
  const List<String> keys = [
    "amped.eq_open",
    "amped.eq_shade",
    "amped.main_open",
    "amped.pl_open",
    "amped.pl_shade",
    "amped.window_shade",
    "amped.always_on_top",
    "amped.video_always_on_top",
    "amped.video_open",
    "amped.library_open",
    "amped.albumart_open",
    "amped.time_remaining",
  ];

  /// The flags of [state], in the order of [keys].
  List<bool> flagsOf(WindowLayoutState state) => [
    state.eqOpen,
    state.eqShade,
    state.mainOpen,
    state.plOpen,
    state.plShade,
    state.windowShade,
    state.alwaysOnTop,
    state.videoAlwaysOnTop,
    state.videoOpen,
    state.libraryOpen,
    state.albumArtOpen,
    state.timeRemaining,
  ];

  WindowLayoutStore over(Map<String, Object> saved) =>
      WindowLayoutStore(store: MemoryKeyValueStore(saved));

  group("reading", () {
    test("nothing saved gives the defaults", () {
      final WindowLayoutState state = over({}).read();
      expect(flagsOf(state), [for (final key in keys) key == keys[2]]);
      expect(state.uiScale, 1);
    });

    for (final (int index, String key) in keys.indexed) {
      test("$key is read into its own flag", () {
        final List<bool> defaults = flagsOf(const WindowLayoutState());
        final List<bool> read = flagsOf(over({key: !defaults[index]}).read());
        expect(read, [
          for (final (int i, bool value) in defaults.indexed)
            i == index ? !value : value,
        ]);
      });
    }

    test("the scale is kept from 1 to 3", () {
      expect(over({"amped.ui_scale": 9.0}).read().uiScale, 3);
      expect(over({"amped.ui_scale": 0.2}).read().uiScale, 1);
      expect(over({"amped.ui_scale": 2.0}).read().uiScale, 2);
    });

    test("values of the wrong kind give the defaults", () {
      final WindowLayoutState state = over({
        for (final String key in keys) key: "junk",
        "amped.ui_scale": "large",
      }).read();
      expect(flagsOf(state), flagsOf(const WindowLayoutState()));
      expect(state.uiScale, 1);
    });
  });

  group("reading on a phone", () {
    test("the equalizer and the playlist are open unless closed", () {
      final WindowLayoutState fresh = over({}).readHandheld();
      expect((fresh.eqOpen, fresh.plOpen), (true, true));

      final WindowLayoutState closed = over({
        "amped.eq_open": false,
        "amped.pl_open": false,
      }).readHandheld();
      expect((closed.eqOpen, closed.plOpen), (false, false));
    });

    test("what a desktop alone has is left out", () {
      final WindowLayoutState state = over({
        for (final String key in keys) key: key != "amped.main_open",
        "amped.ui_scale": 2.0,
      }).readHandheld();

      expect(state.mainOpen, isTrue);
      expect(state.alwaysOnTop, isFalse);
      expect(state.videoOpen, isFalse);
      expect(state.libraryOpen, isFalse);
      expect(state.uiScale, 1);
      // The rest is read.
      expect(state.albumArtOpen, isTrue);
      expect(state.timeRemaining, isTrue);
      expect(state.videoAlwaysOnTop, isTrue);
      expect(
        (state.windowShade, state.eqShade, state.plShade),
        (true, true, true),
      );
    });
  });

  group("a window's place", () {
    test("is read when both halves are saved", () {
      final WindowLayoutStore layouts = over({
        "amped.window_eq_x": 12.0,
        "amped.window_eq_y": 34.0,
        "amped.window_pl_x": 12.0,
      });
      expect(layouts.position("eq"), (12, 34));
      expect(layouts.position("pl"), isNull);
      expect(layouts.position("main"), isNull);
    });

    test("and size round-trips", () async {
      final MemoryKeyValueStore store = MemoryKeyValueStore();
      final WindowLayoutStore layouts = WindowLayoutStore(store: store);
      expect(layouts.size("pl_base"), isNull);

      final Result<void, AppError> saved = await layouts.saveSize(
        "pl_base",
        275,
        116,
      );

      expect(saved.isSuccess, isTrue);
      expect(layouts.size("pl_base"), (275, 116));
      expect(store.keys, {"amped.window_pl_base_w", "amped.window_pl_base_h"});
    });

    test("that can't be saved is a failure", () async {
      final Result<void, AppError> saved = await WindowLayoutStore(
        store: FailingStore(),
      ).saveSize("pl_base", 275, 116);
      expect(saved.isFailure, isTrue);
    });
  });
}
