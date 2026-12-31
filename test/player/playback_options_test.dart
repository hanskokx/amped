import "package:amped/src/player/playback_options.dart";
import "package:amped_logging/amped_logging.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_vis/amped_vis.dart";
import "package:flutter_test/flutter_test.dart";

import "failing_store.dart";

void main() {
  late MemoryKeyValueStore store;
  late PlaybackOptions options;
  late int notified;

  PlaybackOptions over(KeyValueStore store) {
    final PlaybackOptions made = PlaybackOptions(store: store)
      ..addListener(() => notified++);
    addTearDown(made.dispose);
    return made;
  }

  setUp(() {
    store = MemoryKeyValueStore();
    notified = 0;
    options = over(store);
  });

  /// Each switch: its key, what it is at first, and how to set and read it.
  final List<
    ({
      String key,
      bool initial,
      void Function(PlaybackOptions options, bool value) set,
      bool Function(PlaybackOptions options) read,
    })
  >
  switches = [
    (
      key: "amped.video_auto_resume",
      initial: true,
      set: (options, value) => options.setVideoAutoResume(value),
      read: (options) => options.videoAutoResume,
    ),
    (
      key: "amped.video_autoopen",
      initial: true,
      set: (options, value) => options.setVideoAutoOpen(value),
      read: (options) => options.videoAutoOpen,
    ),
    (
      key: "amped.video_autoclose",
      initial: true,
      set: (options, value) => options.setVideoAutoClose(value),
      read: (options) => options.videoAutoClose,
    ),
    (
      key: "amped.video_stopclose",
      initial: true,
      set: (options, value) => options.setVideoStopOnClose(value),
      read: (options) => options.videoStopOnClose,
    ),
    (
      key: "amped.auto_resume",
      initial: true,
      set: (options, value) => options.setAutoResume(value),
      read: (options) => options.autoResume,
    ),
    (
      key: "amped.crossfade",
      initial: false,
      set: (options, value) => options.setCrossfade(value),
      read: (options) => options.crossfade,
    ),
    (
      key: "amped.keep_pitch",
      initial: true,
      set: (options, value) => options.setKeepPitch(value),
      read: (options) => options.keepPitch,
    ),
    (
      key: "amped.actual_time",
      initial: false,
      set: (options, value) => options.setActualTime(value),
      read: (options) => options.actualTime,
    ),
  ];

  for (final option in switches) {
    test("${option.key} is saved, told once and restored", () async {
      expect(option.read(options), option.initial);
      option.set(options, option.initial);
      await pumpEventQueue();
      expect(store.keys, isEmpty);
      expect(notified, 0);

      option.set(options, !option.initial);
      await pumpEventQueue();
      expect(option.read(options), !option.initial);
      expect(store.keys, {option.key});
      expect(store.getBool(option.key), !option.initial);
      expect(notified, 1);

      final PlaybackOptions restored = over(store)..load();
      for (final other in switches) {
        expect(
          other.read(restored),
          other.key == option.key ? !other.initial : other.initial,
          reason: other.key,
        );
      }
      expect(notified, 2);
    });
  }

  group("the classic visualization", () {
    test("is saved and told each time it is set", () async {
      options
        ..setClassicVis(const ClassicVisOptions())
        ..setClassicVis(const ClassicVisOptions());
      await pumpEventQueue();

      expect(notified, 2);
      expect(store.getStringList("amped.classic_vis"), [
        "${ClassicVisMode.spectrum.index}",
        "${AnalyzerStyle.normal.index}",
        "0",
        "${ScopeStyle.lines.index}",
        "1",
        "2",
        "1",
        "2",
      ]);
    });

    test("goes on to the next mode, and around", () async {
      final ClassicVisMode first = options.classicVis.mode;
      options.cycleClassicVis();
      expect(options.classicVis.mode, isNot(first));
      await pumpEventQueue();
      expect(
        (over(store)..load()).classicVis.mode,
        options.classicVis.mode,
      );

      for (int i = 1; i < ClassicVisMode.values.length; i++) {
        options.cycleClassicVis();
      }
      expect(options.classicVis.mode, first);
    });

    test("comes back clamped to what exists", () async {
      await store.setStringList("amped.classic_vis", [
        "99", "99", "1", "99", "1", "99", "99", "0", //
      ]);
      options.load();
      expect(options.classicVis.thinBands, isTrue);
      expect(options.classicVis.peaks, isTrue);
      expect(options.classicVis.falloff, 4);
      expect(options.classicVis.refresh, 1);
    });

    test("is the default when the saved list is too short", () async {
      await store.setStringList("amped.classic_vis", ["1"]);
      options.load();
      expect(options.classicVis, const ClassicVisOptions());
    });
  });

  test("an option that can't be saved holds, and is logged", () async {
    final MemoryInterface log = MemoryInterface(now: DateTime.now);
    Arcane.logger.reset();
    await Arcane.logger.registerInterface(log);
    addTearDown(Arcane.logger.reset);
    final PlaybackOptions unsaved = over(FailingStore())..setCrossfade(true);
    await pumpEventQueue();

    expect(unsaved.crossfade, isTrue);
    expect(log.text, contains("[PlaybackOptions][setCrossfade]"));
    expect(log.text, contains("The setting holds for this run only"));
  });
}
