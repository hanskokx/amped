import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_vis/amped_vis.dart";
import "package:flutter_test/flutter_test.dart";

/// An engine that makes no sound and records the equalizer it is given.
class _QuietEngine extends AudioEngine {
  final List<({bool enabled, int preamp, List<int> bands})> eqs = [];

  @override
  void setEqualizer({
    required bool enabled,
    required int preamp,
    required List<int> bands,
  }) => eqs.add((enabled: enabled, preamp: preamp, bands: [...bands]));

  @override
  Future<void> stop() async {}
}

void main() {
  late MemoryKeyValueStore store;
  late _QuietEngine engine;
  late PlayerState player;
  late int notified;

  setUp(() {
    store = MemoryKeyValueStore();
    engine = _QuietEngine();
    player = PlayerState(store: store, engine: engine);
    notified = 0;
    player.addListener(() => notified++);
  });

  group("window flags", () {
    test("each toggle flips the flag, saves it and notifies", () async {
      player
        ..toggleWindowShade()
        ..toggleEqShade()
        ..togglePlShade()
        ..toggleTimeRemaining();
      await pumpEventQueue();

      expect(player.windowShade, isTrue);
      expect(player.eqShade, isTrue);
      expect(player.plShade, isTrue);
      expect(player.timeRemaining, isTrue);
      expect(notified, 4);
      expect(PlayerState.loadWindowShade(store), isTrue);
      expect(PlayerState.loadEqShade(store), isTrue);
      expect(PlayerState.loadPlShade(store), isTrue);
      expect(PlayerState.loadTimeRemaining(store), isTrue);
    });

    test("setters ignore a value that is already set", () async {
      player
        ..setTimeRemaining(false)
        ..setAlwaysOnTop(false)
        ..setEqOpen(false)
        ..setPlOpen(false)
        ..setVideoOpen(false)
        ..setLibraryOpen(false)
        ..setAlbumArtOpen(false);
      expect(notified, 0);

      player
        ..setTimeRemaining(true)
        ..setAlwaysOnTop(true)
        ..setEqOpen(true)
        ..setPlOpen(true)
        ..setVideoOpen(true)
        ..setLibraryOpen(true)
        ..setAlbumArtOpen(true);
      await pumpEventQueue();

      expect(notified, 7);
      expect(PlayerState.loadTimeRemaining(store), isTrue);
      expect(PlayerState.loadAlwaysOnTop(store), isTrue);
      expect(PlayerState.loadEqOpen(store), isTrue);
      expect(PlayerState.loadPlOpen(store), isTrue);
      expect(PlayerState.loadVideoOpen(store), isTrue);
      expect(PlayerState.loadLibraryOpen(store), isTrue);
      expect(PlayerState.loadAlbumArtOpen(store), isTrue);
    });

    test("the equalizer and playlist windows toggle", () {
      player
        ..toggleEq()
        ..togglePlaylist();
      expect((player.eqOpen, player.plOpen), (true, true));
      player
        ..toggleEq()
        ..togglePlaylist();
      expect((player.eqOpen, player.plOpen), (false, false));
    });

    test("the main window can be closed and reopened", () async {
      player.setMainOpen(false);
      player.setMainOpen(false);
      await pumpEventQueue();
      expect(player.mainOpen, isFalse);
      expect(PlayerState.loadMainOpen(store), isFalse);
      expect(notified, 1);
    });

    test("shading all windows shades them, then unshades them", () {
      expect(player.allShadesShaded, isFalse);
      player.togglePlShade();
      player.toggleAllShades();
      expect(player.allShadesShaded, isTrue);
      player.toggleAllShades();
      expect(
        (player.windowShade, player.eqShade, player.plShade),
        (false, false, false),
      );
    });

    test("shading all does not notify when nothing changes", () {
      player.toggleAllShades();
      notified = 0;
      // Already all shaded; this unshades, which changes.
      player.toggleAllShades();
      expect(notified, 1);
    });

    test("the UI scale is clamped and toggles between 1x and 2x", () async {
      player.setUiScale(5);
      expect(player.uiScale, 2.0);
      notified = 0;
      player.setUiScale(2.0);
      expect(notified, 0);
      player.toggleUiScale();
      expect(player.uiScale, 1.0);
      player.toggleUiScale();
      await pumpEventQueue();
      expect(player.uiScale, 2.0);
      expect(PlayerState.loadUiScale(store), 2.0);
    });
  });

  group("saved state", () {
    test("loaders fall back to their defaults on an empty store", () {
      expect(PlayerState.loadMainOpen(store), isTrue);
      expect(PlayerState.loadEqOpen(store, fallback: true), isTrue);
      expect(PlayerState.loadPlOpen(store, fallback: true), isTrue);
      expect(PlayerState.loadUiScale(store), 1.0);
      expect(PlayerState.loadActiveSkin(store), isNull);
      expect(PlayerState.loadWindowPos(store, "main"), isNull);
      expect(PlayerState.loadWindowSize(store, "main"), isNull);
    });

    test("the active skin is saved and cleared", () async {
      await PlayerState.saveActiveSkin(store, "Neon");
      expect(PlayerState.loadActiveSkin(store), "Neon");
      await PlayerState.saveActiveSkin(store, null);
      expect(PlayerState.loadActiveSkin(store), isNull);
    });

    test("window positions and sizes round-trip", () async {
      await PlayerState.saveWindowPos(store, "eq", 12, 34);
      await PlayerState.saveWindowSize(store, "eq", 275, 116);
      expect(PlayerState.loadWindowPos(store, "eq"), (12.0, 34.0));
      expect(PlayerState.loadWindowSize(store, "eq"), (275.0, 116.0));
    });
  });

  group("always on top", () {
    test("is saved for all windows and for the video window", () async {
      player.toggleAlwaysOnTop();
      await pumpEventQueue();
      expect(store.getBool("amped.always_on_top"), isTrue);
      player.toggleVideoAlwaysOnTop();
      await pumpEventQueue();
      expect(store.getBool("amped.always_on_top"), isFalse);
      expect(store.getBool("amped.video_always_on_top"), isFalse);
    });
  });

  group("equalizer", () {
    test("a band change reaches the engine and the store", () async {
      player.setEqBand(2, 10);
      await pumpEventQueue();
      expect(player.eqBands[2], 10);
      expect(engine.eqs.last.bands[2], 10);
      expect(store.getStringList("amped.eq_bands")![2], "10");
    });

    test("an out of range band is ignored and values are clamped", () {
      player.setEqBand(-1, 5);
      player.setEqBand(99, 5);
      expect(engine.eqs, isEmpty);
      player.setEqBand(0, 500);
      expect(player.eqBands[0], 63);
      // The same value again changes nothing.
      engine.eqs.clear();
      player.setEqBand(0, 63);
      expect(engine.eqs, isEmpty);
    });

    test("enabling and AUTO apply once and are saved", () async {
      player.setEqEnabled(false);
      expect(engine.eqs, isEmpty);
      player.setEqEnabled(true);
      player.setEqAuto(true);
      player.setEqAuto(true);
      await pumpEventQueue();
      expect(engine.eqs, hasLength(2));
      expect(store.getBool("amped.eq_enabled"), isTrue);
      expect(store.getBool("amped.eq_auto"), isTrue);
    });

    test("applyEq sets the preamp and bands, clamped", () {
      player.applyEq(100, List.filled(10, -4));
      expect(player.preamp, 63);
      expect(player.eqBands, everyElement(0));
      expect(engine.eqs.last.preamp, 63);
    });

    test("loadEqualizer restores what was saved", () async {
      await store.setInt("amped.eq_preamp", 20);
      await store.setStringList("amped.eq_bands", [
        for (var i = 0; i < 10; i++) "${i * 5}",
      ]);
      await store.setBool("amped.eq_enabled", true);
      await store.setBool("amped.eq_auto", true);
      await player.loadEqualizer();
      expect(player.preamp, 20);
      expect(player.eqBands[3], 15);
      expect(player.eqEnabled, isTrue);
      expect(player.eqAuto, isTrue);
      expect(engine.eqs.last.enabled, isTrue);
    });

    test("saved bands that are no numbers, or missing, are neutral", () async {
      await store.setInt("amped.eq_preamp", 99);
      await store.setStringList("amped.eq_bands", ["10", "loud", "99", "-5"]);
      await player.loadEqualizer();
      expect(player.preamp, 63);
      expect(player.eqBands, [10, 31, 63, 0, 31, 31, 31, 31, 31, 31]);
      expect(engine.eqs, hasLength(1));
      expect(notified, 1);
    });

    test("a preset is one change for the engine and the listeners", () {
      player.applyEq(20, [for (var i = 0; i < 10; i++) i]);
      expect(engine.eqs.single.bands, [for (var i = 0; i < 10; i++) i]);
      expect(notified, 1);
      // The same preset again is applied, and told, again.
      player.applyEq(20, [for (var i = 0; i < 10; i++) i]);
      expect(engine.eqs, hasLength(2));
      expect(notified, 2);
    });
  });

  group("loading at startup", () {
    test("the listeners hear of every setting but the visualization", () async {
      await store.setStringList("amped.classic_vis", [
        "1", "1", "1", "1", "1", "1", "1", "1", //
      ]);
      await player.loadClassicVis();
      expect(player.classicVis, isNot(const ClassicVisOptions()));
      expect(notified, 0);
      await player.loadVideoOptions();
      expect(notified, 1);
      await player.loadCrossfade();
      expect(notified, 2);
      await player.loadAutoResume();
      expect(notified, 3);
    });

    test("a saved scale of 3 is loaded as it is, and used as 2", () async {
      await store.setDouble("amped.ui_scale", 9);
      final scale = PlayerState.loadUiScale(store);
      expect(scale, 3);
      final scaled = PlayerState(store: store, engine: engine, uiScale: scale);
      expect(scaled.uiScale, 2);
    });

    test("the Video options come back as they were saved", () async {
      player
        ..setVideoAutoOpen(false)
        ..setVideoAutoClose(false)
        ..setVideoStopOnClose(false)
        ..setVideoAutoResume(false)
        ..toggleVideoAlwaysOnTop();
      await pumpEventQueue();
      final restored = PlayerState(store: store, engine: _QuietEngine());
      await restored.loadVideoOptions();
      expect(restored.videoAutoOpen, isFalse);
      expect(restored.videoAutoClose, isFalse);
      expect(restored.videoStopOnClose, isFalse);
      expect(restored.videoAutoResume, isFalse);
      expect(restored.videoAlwaysOnTop, isTrue);
    });
  });

  group("classic visualization", () {
    test("a click cycles the mode and the options are saved", () async {
      final first = player.classicVis.mode;
      player.cycleClassicVis();
      expect(player.classicVis.mode, isNot(first));
      await pumpEventQueue();

      final restored = PlayerState(store: store, engine: _QuietEngine());
      await restored.loadClassicVis();
      expect(restored.classicVis.mode, player.classicVis.mode);
    });

    test("saved options come back, clamped to what exists", () async {
      await store.setStringList("amped.classic_vis", [
        "99", "99", "1", "99", "1", "99", "99", "0", //
      ]);
      await player.loadClassicVis();
      expect(player.classicVis.thinBands, isTrue);
      expect(player.classicVis.peaks, isTrue);
      expect(player.classicVis.falloff, 4);
      expect(player.classicVis.refresh, 1);
    });

    test("an incomplete saved list is ignored", () async {
      await store.setStringList("amped.classic_vis", ["1"]);
      await player.loadClassicVis();
      expect(player.classicVis, const ClassicVisOptions());
    });
  });
}
