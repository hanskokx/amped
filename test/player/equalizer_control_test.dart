import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/eq_presets.dart";
import "package:amped/src/player/equalizer.dart";
import "package:amped/src/player/equalizer_control.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_media_source/amped_media_source.dart";
import "package:amped_playlist/amped_playlist.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter_test/flutter_test.dart";

import "failing_store.dart";

/// An engine that makes no sound and records the equalizer it is given.
class _QuietEngine extends AudioEngine {
  final List<({bool enabled, int preamp, List<int> bands})> eqs = [];

  @override
  void setEqualizer({
    required bool enabled,
    required int preamp,
    required List<int> bands,
  }) => eqs.add((enabled: enabled, preamp: preamp, bands: [...bands]));
}

void main() {
  final String first = SourceLocation.build("server", "a.mp3");
  final String second = SourceLocation.build("server", "b.mp3");

  late MemoryKeyValueStore store;
  late _QuietEngine engine;
  late Playlist playlist;
  late EqualizerControl equalizer;
  late int notified;

  EqualizerControl over(KeyValueStore store) {
    final EqualizerControl made = EqualizerControl(
      store: store,
      engine: engine,
      presets: EqPresets(store),
      playlist: playlist,
    )..addListener(() => notified++);
    addTearDown(made.dispose);
    return made;
  }

  setUp(() {
    store = MemoryKeyValueStore();
    engine = _QuietEngine();
    playlist = Playlist();
    addTearDown(playlist.dispose);
    notified = 0;
    equalizer = over(store);
  });

  /// Adds [first], which has a preset with every slider at 12, and [second],
  /// which has none. The first is current.
  Future<void> addTracks() async {
    await equalizer.presets.save(
      EqPreset(name: "a.mp3", preamp: 12, bands: List.filled(10, 12)),
      autoLoad: true,
    );
    await playlist.add([first, second]);
    playlist.setCurrent(0);
  }

  group("a change", () {
    test("of the preamp reaches the engine, the store and the "
        "listeners", () async {
      equalizer.setPreamp(10);
      await pumpEventQueue();

      expect(equalizer.preamp, 10);
      expect(engine.eqs.single.preamp, 10);
      expect(store.getInt("amped.eq_preamp"), 10);
      expect(notified, 1);
    });

    test("of a band does too", () async {
      equalizer.setBand(2, 10);
      await pumpEventQueue();

      expect(equalizer.bands[2], 10);
      expect(engine.eqs.single.bands[2], 10);
      expect(store.getStringList("amped.eq_bands")![2], "10");
      expect(notified, 1);
    });

    test("of the switches does too", () async {
      equalizer
        ..setEnabled(true)
        ..setAuto(true);
      await pumpEventQueue();

      expect(engine.eqs, hasLength(2));
      expect(engine.eqs.last.enabled, isTrue);
      expect(store.getBool("amped.eq_enabled"), isTrue);
      expect(store.getBool("amped.eq_auto"), isTrue);
      expect(notified, 2);
    });

    test("to the same value is none", () async {
      equalizer
        ..setPreamp(Equalizer.neutral)
        ..setBand(0, Equalizer.neutral)
        ..setEnabled(false)
        ..setAuto(false);
      await pumpEventQueue();

      expect(engine.eqs, isEmpty);
      expect(store.keys, isEmpty);
      expect(notified, 0);
    });

    test("is clamped, and one of a band that is not there ignored", () {
      equalizer
        ..setBand(-1, 5)
        ..setBand(99, 5);
      expect(engine.eqs, isEmpty);

      equalizer
        ..setBand(0, 500)
        ..setPreamp(-3);
      expect(equalizer.bands[0], 63);
      expect(equalizer.preamp, 0);
      equalizer.setBand(0, 63);
      expect(engine.eqs, hasLength(2));
    });

    test("that can't be saved holds, and is logged", () async {
      final MemoryInterface log = MemoryInterface(now: DateTime.now);
      Arcane.logger.reset();
      await Arcane.logger.registerInterface(log);
      addTearDown(Arcane.logger.reset);
      final EqualizerControl unsaved = over(FailingStore())..setPreamp(10);
      await pumpEventQueue();

      expect(unsaved.preamp, 10);
      expect(log.text, contains("[EqualizerControl]"));
      expect(log.text, contains("The setting holds for this run only"));
    });
  });

  test("the bands can't be changed from outside", () {
    expect(() => equalizer.bands[0] = 1, throwsUnsupportedError);
  });

  test("a preset is one change, clamped, each time it is applied", () {
    equalizer.apply(100, List.filled(10, -4));
    expect(equalizer.preamp, 63);
    expect(equalizer.bands, everyElement(0));
    expect(engine.eqs.single.preamp, 63);
    expect(notified, 1);

    equalizer.apply(100, List.filled(10, -4));
    expect(engine.eqs, hasLength(2));
    expect(notified, 2);
  });

  group("loading", () {
    test("restores what was saved, and tells the listeners once", () async {
      equalizer
        ..apply(20, [for (int i = 0; i < 10; i++) i * 5])
        ..setEnabled(true)
        ..setAuto(true);
      await pumpEventQueue();
      engine.eqs.clear();
      notified = 0;

      final EqualizerControl restored = over(store)..load();

      expect(restored.preamp, 20);
      expect(restored.bands, [for (int i = 0; i < 10; i++) i * 5]);
      expect(restored.enabled, isTrue);
      expect(restored.auto, isTrue);
      expect(engine.eqs.single.enabled, isTrue);
      expect(notified, 1);
    });

    test("nothing saved is a neutral equalizer that is off", () {
      equalizer.load();
      expect(equalizer.preamp, Equalizer.neutral);
      expect(equalizer.bands, List.filled(10, Equalizer.neutral));
      expect((equalizer.enabled, equalizer.auto), (false, false));
    });

    test("saved bands that are no numbers, or missing, are neutral", () async {
      await store.setInt("amped.eq_preamp", 99);
      await store.setStringList("amped.eq_bands", ["10", "loud", "99", "-5"]);
      equalizer.load();
      expect(equalizer.preamp, 63);
      expect(equalizer.bands, [10, 31, 63, 0, 31, 31, 31, 31, 31, 31]);
    });
  });

  group("AUTO", () {
    test("loads the current track's preset when it is switched on", () async {
      await addTracks();

      equalizer.setAuto(true);
      await pumpEventQueue();

      expect(equalizer.preamp, 12);
      expect(equalizer.bands, everyElement(12));
      expect(notified, 2);
    });

    test("applies nothing when it is off, or there is no track", () async {
      await equalizer.applyForCurrent();
      await addTracks();
      await equalizer.applyForCurrent();

      expect(equalizer.preamp, Equalizer.neutral);
      expect(notified, 0);
    });

    test("applies nothing for a track that is no longer current", () async {
      await addTracks();

      equalizer.setAuto(true);
      playlist.setCurrent(1);
      await pumpEventQueue();

      expect(equalizer.preamp, Equalizer.neutral);
    });

    test("applies nothing once it is switched off again", () async {
      await addTracks();

      equalizer
        ..setAuto(true)
        ..setAuto(false);
      await pumpEventQueue();

      expect(equalizer.preamp, Equalizer.neutral);
    });
  });
}
