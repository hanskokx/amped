import "dart:async";
import "dart:io";

import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_vis/amped_vis.dart";
import "package:amped_visualization/amped_visualization.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";

import "vis_test_host.dart";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory temp;
  late TestVisHost host;

  PresetStore store({AssetBundle? bundle}) => PresetStore(
    folder: () async => Directory("${temp.path}/presets"),
    bundle: bundle,
  );

  var settings = MemoryKeyValueStore();

  TestVisHost newHost({AssetBundle? bundle, Map<String, Object>? saved}) {
    final host = TestVisHost(
      PlayerAssembly.create(
        store: MemoryKeyValueStore(),
        engine: AudioEngine(),
      ),
      store: settings = saved == null ? settings : MemoryKeyValueStore(saved),
      presets: store(bundle: bundle),
    );
    addTearDown(host.dispose);
    return host;
  }

  /// Waits for [host] to draw a picture.
  Future<void> drawn(VisHost host) async {
    final done = Completer<void>();
    void listen() {
      if (host.picture.value != null && !done.isCompleted) done.complete();
    }

    host.picture.addListener(listen);
    listen();
    await done.future.timeout(const Duration(seconds: 10));
    host.picture.removeListener(listen);
  }

  setUp(() async {
    settings = MemoryKeyValueStore();
    temp = Directory.systemTemp.createTempSync("amped_vis_host");
    host = newHost();
    await host.load();
  });
  tearDown(() => temp.deleteSync(recursive: true));

  test("Random is off by default and toggles with notification", () {
    var notified = 0;
    host.addListener(() => notified++);
    expect(host.random, isFalse);
    host.setRandom(true);
    expect(host.random, isTrue);
    expect(notified, 1);
    host.setRandom(true);
    expect(notified, 1);
  });

  test("every module keeps drawing through a one-pixel view", () async {
    // The size a skin's placeholder window would report must not reach it.
    for (final plugin in host.plugins) {
      host.select(plugin, 0);
      host.start();
      host.resize(320, 200, fullscreen: false);
      host.resize(1, 1, fullscreen: false);
      final drawn = Completer<void>();
      void listen() {
        if (host.picture.value != null && !drawn.isCompleted) drawn.complete();
      }

      host.picture.addListener(listen);
      await drawn.future.timeout(const Duration(seconds: 10));
      host.picture.removeListener(listen);
      expect(host.picture.value!.width, 320);
      expect(host.picture.value!.height, 200);
      host.stop();
    }
  });

  test("the title's switch is saved for each preset", () async {
    PresetVisPlugin named(VisHost host, String name) =>
        host.plugins.firstWhere((p) => p.id == "preset.bundled.$name");
    host.select(named(host, "sediment"), 0);
    expect(host.showTitle, isTrue);
    await host.setShowTitle(false);
    host.select(named(host, "waveform"), 0);
    expect(host.showTitle, isFalse);
    await host.setShowTitle(true);

    final again = newHost();
    await again.load();
    for (final (name, shown) in [
      ("sediment", false),
      ("waveform", true),
      ("harbor_lights", true),
      ("pulse_ring", false),
    ]) {
      again.select(named(again, name), 0);
      expect(again.showTitle, shown, reason: name);
    }
  });

  test("switching the title shows and hides it as it runs", () async {
    final plugin = host.plugin!;
    await host.player.playlist.add(["${temp.path}/Song.mp3"]);
    host.player.playing = true;
    expect(host.title, "Song");
    host
      ..resize(160, 90, fullscreen: false)
      ..start();
    Future<void> next(bool shown) async {
      final until = DateTime.now().add(const Duration(seconds: 10));
      while (host.picture.value == null ||
          (host.overlayTitle != null) != shown) {
        expect(DateTime.now().isBefore(until), isTrue, reason: "$shown");
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    }

    await next(true);
    await host.setShowTitle(false);
    await next(false);
    await host.setShowTitle(true);
    await next(true);
    expect(host.plugin, same(plugin));
    host.stop();
    expect(host.overlayTitle, isNull);
  });

  test("changes to a preset are saved when another is selected", () async {
    final first = host.plugin!;
    (first.modules.single as VisTitledModule).showTitle = false;
    host.select(host.plugins[1], 0);
    await Future<void>.delayed(Duration.zero);
    expect(
      settings.getString("amped.vis_config.${first.id}"),
      contains('"@title":false'),
    );
  });

  test("before the presets load there is no plug-in", () {
    final empty = newHost();
    expect(empty.plugins, isEmpty);
    expect(empty.plugin, isNull);
    expect(empty.module, isNull);
    expect(empty.moduleIndex, 0);
    empty
      ..next()
      ..previous();
    expect(empty.plugin, isNull);
  });

  test("a visualization started while the presets load then draws", () async {
    final slow = newHost()..start();
    expect(slow.isRunning, isTrue);
    expect(slow.running, isNull);
    slow.resize(160, 90, fullscreen: false);
    await slow.load();
    expect(slow.running, isNotNull);
    await drawn(slow);
    expect(slow.picture.value!.width, 160);
    slow.stop();
    expect(slow.isRunning, isFalse);
  });

  test("one stopped while the presets load stays off", () async {
    final slow = newHost()
      ..start()
      ..stop();
    await slow.load();
    expect(slow.isRunning, isFalse);
    expect(slow.running, isNull);
  });

  test("with no preset that loads, the visualization stays off", () async {
    final none = newHost(bundle: _NoAssets())..start();
    var notified = 0;
    none.addListener(() => notified++);
    await none.load();
    expect(none.plugins, isEmpty);
    expect(none.plugin, isNull);
    expect(none.isRunning, isFalse);
    expect(notified, greaterThan(0));
    none
      ..start()
      ..toggle()
      ..next()
      ..previous();
    expect(none.isRunning, isFalse);
  });

  test("with nothing saved, the first bundled preset is selected", () {
    expect(host.plugin!.id, "preset.bundled.${PresetStore.bundled.first}");
  });

  group("a saved selection", () {
    Future<VisHost> loadedWith(String saved) async {
      final loaded = newHost(saved: {"amped.vis_plugin": saved});
      await loaded.load();
      return loaded;
    }

    test("of a preset is restored", () async {
      final loaded = await loadedWith("preset.bundled.sediment:0");
      expect(loaded.plugin!.id, "preset.bundled.sediment");
    });

    test("of the user's own preset is restored", () async {
      Directory("${temp.path}/presets").createSync();
      File("${temp.path}/presets/mine.ampvis").writeAsStringSync(
        "amped-preset 1\nname: Mine\n[shape s]\npoints: 2\nx = i\n",
      );
      final loaded = await loadedWith("preset.user.mine:0");
      expect(loaded.plugin!.description, "Mine");
    });

    test("of the old Waveform plug-in picks the Waveform preset", () async {
      final loaded = await loadedWith("waveform:0");
      expect(loaded.plugin!.id, "preset.bundled.waveform");
      expect(loaded.plugin!.description, "Waveform");
    });

    for (final gone in ["vis_nsfs:3", "preset.bundled.gone:0", "nonsense"]) {
      test("that is gone ($gone) gives the first preset", () async {
        final loaded = await loadedWith(gone);
        expect(
          loaded.plugin!.id,
          "preset.bundled.${PresetStore.bundled.first}",
        );
        expect(loaded.moduleIndex, 0);
      });
    }
  });

  test("a preset added while the others load is there once", () async {
    final file = File("${temp.path}/early.ampvis")
      ..writeAsStringSync(
        "amped-preset 1\nname: Early\n[shape s]\npoints: 2\nx = i\n",
      );
    final slow = newHost();
    final loading = slow.load();
    expect(await slow.addPreset(file.path), isTrue);
    await loading;
    expect(
      slow.plugins.where((p) => p.id == "preset.user.early"),
      hasLength(1),
    );
    expect(slow.plugins, hasLength(PresetStore.bundled.length + 1));
    expect(slow.plugin!.id, "preset.user.early");
  });

  test("with Random on, next and previous always change the module", () {
    host.setRandom(true);
    for (var i = 0; i < 50; i++) {
      final before = (host.plugin, host.moduleIndex);
      i.isEven ? host.next() : host.previous();
      expect((host.plugin, host.moduleIndex), isNot(before));
    }
  });

  test("next and previous follow the listed order", () {
    // One of the user's whose name would put it first among them all.
    host.plugins.add(
      PresetVisPlugin.parse(
        "preset.user.aardvark",
        host.plugins.first.preset.source.replaceFirst(
          RegExp(r"^name:.*$", multiLine: true),
          "name: Aardvark",
        ),
      ),
    );
    final listed = host.listedPlugins;
    final builtIn = [
      for (final plugin in listed.take(listed.length - 1))
        plugin.description.toLowerCase(),
    ];
    expect(builtIn, [...builtIn]..sort());
    expect(listed.last.description, "Aardvark");

    host.select(listed.first, 0);
    for (final plugin in [...listed.skip(1), listed.first]) {
      host.next();
      expect(host.plugin, same(plugin));
    }
    for (final plugin in listed.reversed) {
      host.previous();
      expect(host.plugin, same(plugin));
    }
  });

  test("with Random on, each new track changes the module", () async {
    (Object?, int) selected() => (host.plugin, host.moduleIndex);
    await host.player.playlist.add([
      for (final name in ["one", "two", "three"])
        "https://example.com/$name.mp3",
    ]);
    host.player.playlist.setCurrent(0);
    host
      ..start()
      ..setFullscreen(true);
    var before = selected();
    host.player.playlist.setCurrent(1);
    expect(selected(), before, reason: "Random is off");

    host.setRandom(true);
    for (var i = 0; i < 20; i++) {
      before = selected();
      host.player.playlist.setCurrent(i.isEven ? 2 : 0);
      expect(selected(), isNot(before));
      expect(host.isRunning, isTrue);
      expect(host.fullscreen, isTrue);
    }

    // The same track still playing, and a change while it is off.
    before = selected();
    host.player.playlist.setCurrent(host.player.playlist.current);
    expect(selected(), before);
    host.stop();
    host.player.playlist.setCurrent(1);
    expect(selected(), before);
  });
}

/// An app without its assets, so that no bundled preset loads.
class _NoAssets extends CachingAssetBundle {
  @override
  Future<ByteData> load(String key) async => throw StateError("No $key");
}
