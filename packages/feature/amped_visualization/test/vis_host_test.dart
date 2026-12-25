import "dart:async";
import "dart:io";

import "package:amped_storage/amped_storage.dart";
import "package:amped_vis/amped_vis.dart";
import "package:amped_visualization/amped_visualization.dart";
import "package:flutter/foundation.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";

const String _preset =
    "amped-preset 1\nname: Mine\n[shape s]\npoints: 2\nx = i\n";

class _Source extends ChangeNotifier implements VisSource {
  Object? _song = "song-1";
  int captures = 0;
  int releases = 0;

  @override
  Object? get song => _song;

  void play(Object next) {
    _song = next;
    notifyListeners();
  }

  @override
  String get title => "Artist - Song";

  @override
  int get lengthSeconds => 200;

  @override
  int elapsedSec = 10;

  @override
  bool playing = true;

  @override
  bool paused = false;

  @override
  (Float32List, Float32List)? get samples =>
      (Float32List(1024), Float32List(1024));

  @override
  void startCapture() => captures++;

  @override
  void stopCapture() => releases++;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory temp;
  late _Source source;
  late MemoryKeyValueStore store;
  late VisHost host;

  PresetStore presets() =>
      PresetStore(folder: () async => Directory("${temp.path}/presets"));

  VisHost make({Map<String, Object>? saved}) {
    store = MemoryKeyValueStore(saved ?? {});
    return host = VisHost(source, store: store, presets: presets());
  }

  File write(String name, String text) =>
      File("${temp.path}/$name")..writeAsStringSync(text);

  setUp(() {
    temp = Directory.systemTemp.createTempSync("amped_vis_host");
    source = _Source();
    make();
  });

  tearDown(() {
    host.dispose();
    source.dispose();
    temp.deleteSync(recursive: true);
  });

  test("loads the bundled presets and restores the saved choice", () async {
    expect(host.plugins, isEmpty);
    expect(host.plugin, isNull);
    expect(host.module, isNull);
    expect(host.moduleIndex, 0);
    expect(host.showTitle, isFalse);
    await host.load();
    expect(host.plugins, hasLength(PresetStore.bundled.length));
    expect(host.plugin, host.plugins.first);

    host.dispose();
    final second = make(
      saved: {
        "amped.vis_plugin": "preset.bundled.${PresetStore.bundled.last}:0",
        "amped.vis_config.preset.bundled.${PresetStore.bundled.first}":
            "not json",
      },
    );
    await second.load();
    expect(second.plugin!.id, "preset.bundled.${PresetStore.bundled.last}");
  });

  test("an old plug-in id gives way to the preset that replaced it", () async {
    host.dispose();
    final other = make(saved: {"amped.vis_plugin": "waveform:0"});
    await other.load();
    expect(other.plugin!.id, "preset.bundled.waveform");
  });

  test("steps through the modules in the listed order, or at random", () async {
    await host.load();
    final first = host.plugin;
    final modules = host.listedPlugins.fold<int>(
      0,
      (count, p) => count + p.modules.length,
    );
    expect(modules, greaterThan(2));
    host
      ..next()
      ..next();
    expect(host.plugin == first && host.moduleIndex == 0, isFalse);
    host
      ..previous()
      ..previous();
    expect(host.plugin, first);
    expect(host.moduleIndex, 0);
    host.setRandom(true);
    host.setRandom(true);
    expect(host.random, isTrue);
    var changed = false;
    for (var i = 0; i < 10 && !changed; i++) {
      final before = (host.plugin, host.moduleIndex);
      host.next();
      changed = before != (host.plugin, host.moduleIndex);
    }
    expect(changed, isTrue);
    host.setRandom(false);
    expect(
      store.getString("amped.vis_plugin"),
      "${host.plugin!.id}:${host.moduleIndex}",
    );
  });

  test("start waits for the presets, stop gives the capture back", () async {
    host.start();
    expect(host.isRunning, isTrue);
    expect(source.captures, 1);
    host.start();
    expect(source.captures, 1);
    await host.load();
    host.toggleFullscreen();
    expect(host.fullscreen, isTrue);
    host.setFullscreen(true);
    host.resize(1, 1, fullscreen: true);
    host.resize(800, 600, fullscreen: true);
    host.resize(400, 300, fullscreen: false);
    host.toggle();
    expect(host.isRunning, isFalse);
    expect(host.fullscreen, isFalse);
    expect(source.releases, 1);
    host.stop();
    host.toggle();
    expect(host.isRunning, isTrue);
    expect(host.running, isNotNull);
    host.stop();
  });

  testWidgets("says for a moment what playback did, while it runs", (
    tester,
  ) async {
    make().start();
    source
      ..playing = false
      ..paused = true
      ..play("song-1");
    expect(host.status.value, VisStatus.paused);
    await tester.pump(VisHost.statusTime);
    expect(host.status.value, isNull);
    source
      ..paused = false
      ..play("song-1");
    expect(host.status.value, VisStatus.stopped);
    source
      ..playing = true
      ..play("song-1");
    expect(host.status.value, VisStatus.playing);
    host.stop();
    expect(host.status.value, isNull);
    source
      ..playing = false
      ..play("song-1");
    expect(host.status.value, isNull);
  });

  test("draws frames of the module in the isolate", () async {
    await host.load();
    host.resize(160, 120, fullscreen: false);
    host.start();
    final frame = Completer();
    host.picture.addListener(() {
      if (host.picture.value != null && !frame.isCompleted) frame.complete();
    });
    await frame.future.timeout(const Duration(seconds: 30));
    expect(host.picture.value!.width, greaterThan(0));
    expect(host.running, isNotNull);
    expect(host.title, "Artist - Song");
    expect(host.positionSeconds, 10);
    expect(host.lengthSeconds, 200);
    source.playing = false;
    expect(host.positionSeconds, 0);
    source.playing = true;
    await host.saveConfig(host.plugin!);
    await pumpEventQueue();
    host.stop();
    expect(host.picture.value, isNull);
  });

  test("a new track takes another module while Random is on", () async {
    await host.load();
    host.start();
    host.setRandom(true);
    final before = (host.plugin, host.moduleIndex);
    var changed = false;
    for (var i = 0; i < 12 && !changed; i++) {
      source.play("song-${i + 2}");
      changed = before != (host.plugin, host.moduleIndex);
    }
    expect(changed, isTrue);
    source.play("song-1");
    host.stop();
  });

  test("the title switch belongs to a preset that shows a title", () async {
    await host.load();
    final titled = host.plugins.firstWhere(
      (p) => p.modules.first is VisTitledModule,
      orElse: () => host.plugins.first,
    );
    host.select(titled, 0);
    if (titled.modules.first is VisTitledModule) {
      await host.setShowTitle(true);
      expect(host.showTitle, isTrue);
      await host.setShowTitle(false);
      expect(host.showTitle, isFalse);
    } else {
      await host.setShowTitle(true);
    }
  });

  group("the user's presets", () {
    test(
      "one is added from a file, copied, renamed, saved and removed",
      () async {
        await host.load();
        expect(await host.addPreset("${temp.path}/missing.ampvis"), isFalse);
        expect(host.presetProblem, startsWith("missing.ampvis"));

        final file = write("mine.ampvis", _preset);
        expect(await host.addPreset(file.path), isTrue);
        expect(host.presetProblem, isNull);
        final added = host.plugin!;
        expect(PresetStore.isUserPreset(added), isTrue);
        // Adding it again selects the one already there.
        final count = host.plugins.length;
        expect(await host.addPreset(file.path), isTrue);
        expect(host.plugins, hasLength(count));

        final copy = (await host.copyPreset(added, "Mine"))!;
        expect(copy.description, "Mine 2");
        expect(host.plugins, contains(copy));
        expect(
          VisHost.renamedPreset("name: Old // x\nrest", "A//B"),
          "name: A/ /B\nrest",
        );

        final made = await host.createPreset(
          _preset.replaceFirst("Mine", "Made"),
          null,
          fileName: "made",
        );
        expect(made.id, "preset.user.made");

        final updated = await host.updatePreset(
          added,
          _preset.replaceFirst("points: 2", "points: 3"),
          null,
        );
        expect(host.plugins, contains(updated));

        final renamed = await host.renamePreset(
          updated,
          "renamed",
          _preset.replaceFirst("Mine", "Renamed"),
          null,
        );
        expect(renamed.id, isNot(updated.id));
        expect(host.plugin!.id, renamed.id);

        await host.removePreset(renamed);
        expect(host.plugins, isNot(contains(renamed)));
        expect(host.plugin, isNotNull);
        // Built-in presets stay.
        await host.removePreset(host.plugins.first);
        expect(host.plugins.first.id, startsWith("preset.bundled."));
      },
    );

    test("a file that is no preset says why", () async {
      await host.load();
      host.reportPresetProblem("/x/bad.ampvis", "broken");
      expect(host.presetProblem, "bad.ampvis: broken");
    });

    test("a preset added before the others loaded is kept first", () async {
      final file = write("early.ampvis", _preset);
      final adding = host.addPreset(file.path);
      await host.load();
      await adding;
      expect(host.plugins.any((p) => p.id == "preset.user.early"), isTrue);
    });
  });

  test("Escape and Alt+Enter work the fullscreen while it runs", () async {
    await host.load();
    host.start();
    await simulateKeyDownEvent(LogicalKeyboardKey.altLeft);
    await simulateKeyDownEvent(LogicalKeyboardKey.enter);
    await simulateKeyUpEvent(LogicalKeyboardKey.enter);
    await simulateKeyUpEvent(LogicalKeyboardKey.altLeft);
    expect(host.fullscreen, isTrue);
    await simulateKeyDownEvent(LogicalKeyboardKey.escape);
    await simulateKeyUpEvent(LogicalKeyboardKey.escape);
    expect(host.fullscreen, isFalse);
    await simulateKeyDownEvent(LogicalKeyboardKey.keyA);
    await simulateKeyUpEvent(LogicalKeyboardKey.keyA);
    host.stop();
  });
}
