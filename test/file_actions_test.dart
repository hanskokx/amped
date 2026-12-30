import "dart:io";

import "package:amped/src/app/file_actions.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/eqf.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

class _Engine extends AudioEngine {
  final List<String> played = [];

  @override
  Future<Duration?> play(
    String location, {
    required double volume,
    required double speed,
    required VoidCallback onFinished,
    Duration? crossfade,
  }) async {
    played.add(location);
    return const Duration(minutes: 3);
  }

  final List<Duration> seeks = [];
  @override
  void seek(Duration position) => seeks.add(position);

  @override
  Future<void> stop() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel("test/files");
  late Directory dir;
  late _Engine engine;
  late PlayerState player;
  late MemoryKeyValueStore store;
  late FileActions files;
  late List<String> skins;
  late List<String> projects;
  late List<String> presets;
  late List<String> restored;
  late List<Uri> links;
  late List<MethodCall> calls;
  late Map<String, List<String>> discs;
  Object? Function(MethodCall call) reply = (_) => null;

  setUp(() {
    dir = Directory.systemTemp.createTempSync("file_actions_test");
    engine = _Engine();
    store = MemoryKeyValueStore();
    player = PlayerAssembly.create(store: store, engine: engine);
    skins = [];
    projects = [];
    presets = [];
    restored = [];
    links = [];
    calls = [];
    discs = {};
    reply = (_) => null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (
          call,
        ) async {
          calls.add(call);
          return reply(call);
        });
    files = FileActions(
      player: player,
      store: store,
      localizations: lookupAppLocalizations(const Locale("en")),
      channel: channel,
      owner: () => null,
      installSkin: (path) async => skins.add(path),
      addPreset: (path) async => presets.add(path),
      restoreBackup: (path) async => restored.add(path),
      appLink: (link) async => links.add(link),
      discTracks: (path) async => discs[path],
      openProject: (path) async => projects.add(path),
      viaChannel: true,
    );
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          channel,
          null,
        );
    dir.deleteSync(recursive: true);
  });

  String touch(String name, [List<int> bytes = const []]) =>
      (File("${dir.path}/$name")..writeAsBytesSync(bytes)).path;

  group("file types", () {
    test("each kind is labeled and lists its extensions", () {
      expect(files.audioFiles.$2, contains("mp3"));
      expect(files.videoFiles.$2, contains("mp4"));
      expect(files.playlistFiles.$2, contains("m3u"));
      expect(files.skinFiles.$2, containsAll(["wsz", "zip"]));
      expect(files.eqFiles.$2, ["eqf", "q1"]);
      expect(files.saveFormats.map((f) => f.$2.first), ["m3u", "pls", "m3u8"]);
      expect(FileActions.openableExtensions, contains("m3u8"));
      expect(
        FileActions.openableExtensions,
        containsAll(["m4a", "m4b", "aac"]),
      );
    });
  });

  test("a skin studio project is opened, not played", () async {
    await files.openPaths(["/skins/mine.ampskin"], play: true);
    expect(projects, ["/skins/mine.ampskin"]);
    expect(skins, isEmpty);
  });

  test("a backup is restored, not played or installed", () async {
    await files.openPaths(["/b/one.ampcfg", "/b/two.AMPCFG"], play: true);

    expect(restored, ["/b/one.ampcfg", "/b/two.AMPCFG"]);
    expect(presets, isEmpty);
    expect(skins, isEmpty);
    expect(player.playlist.entries, isEmpty);
  });

  test("a backup is picked and saved where the user says", () async {
    reply = (_) => ["/b/one.ampcfg"];
    expect(await files.pickBackupFile(), "/b/one.ampcfg");
    reply = (_) => <String>[];
    expect(await files.pickBackupFile(), isNull);

    reply = (_) => {"path": "/b/new.ampcfg", "format": 0};
    expect(await files.saveBackupPath("new.ampcfg"), "/b/new.ampcfg");
    reply = (_) => null;
    expect(await files.saveBackupPath("new.ampcfg"), isNull);
  });

  group("openPaths", () {
    test(
      "installs skins, adds presets, follows links, plays the rest",
      () async {
        final track = touch("a.mp3");
        await files.openPaths([
          "/skins/Cool.wsz",
          "/presets/wave.ampvis",
          "amped://play?x=1",
          track,
        ], play: true);
        await pumpEventQueue();

        expect(skins, ["/skins/Cool.wsz"]);
        expect(presets, ["/presets/wave.ampvis"]);
        expect(links.single.scheme, "amped");
        expect(player.playlist.entries.map((e) => e.location), [track]);
        expect(engine.played, [track]);
      },
    );

    test("adds tracks to the playlist without playing them", () async {
      final track = touch("b.mp3");
      await files.openPaths([track], play: false);
      expect(player.playlist.entries.map((e) => e.location), [track]);
      expect(engine.played, isEmpty);
    });

    test("a disc the system hands over is played as its tracks", () async {
      final track = touch("e.mp3");
      discs[r"E:\"] = [
        "amped-source://disc-abc/1",
        "amped-source://disc-abc/2",
      ];
      await files.openPaths([r"E:\", track], play: false);

      expect(player.playlist.entries.map((e) => e.location), [
        "amped-source://disc-abc/1",
        "amped-source://disc-abc/2",
        track,
      ]);
    });

    test("a path that is no disc is opened as it is", () async {
      final track = touch("f.mp3");
      await files.openPaths([track], play: true);
      expect(player.playlist.entries.map((e) => e.location), [track]);
    });

    test("does nothing when only skins were opened", () async {
      await files.openPaths(["/skins/Cool.wsz"], play: true);
      expect(player.playlist.isEmpty, isTrue);
    });
  });

  group("playAt", () {
    test("starts a track that is not playing, then seeks", () async {
      final track = touch("c.mp3");
      await files.playAt(track, const Duration(seconds: 5));
      expect(engine.played, [track]);
    });

    test("only seeks a track that is playing already", () async {
      final track = touch("d.mp3");
      await files.openPaths([track], play: true);
      engine.played.clear();
      await files.playAt(track, const Duration(seconds: 5));
      expect(engine.played, isEmpty);
      expect(engine.seeks, isNotEmpty);
    });
  });

  group("prompts", () {
    test("a URL is returned trimmed", () async {
      reply = (_) => "  http://example.com/radio  ";
      expect(await files.promptUrl("Open"), "http://example.com/radio");
      expect(calls.single.method, "promptText");
      expect((calls.single.arguments as Map)["value"], "http://");
    });

    test("something that is not a URL is rejected", () async {
      reply = (_) => "not a url";
      expect(await files.promptUrl("Open"), isNull);
    });

    test("a cancelled URL prompt gives nothing", () async {
      reply = (_) => null;
      expect(await files.promptUrl("Open"), isNull);
    });

    test("a failing URL prompt gives nothing", () async {
      reply = (_) => throw PlatformException(code: "x");
      expect(await files.promptUrl("Open"), isNull);
    });

    test("opening a URL plays it", () async {
      reply = (_) => "http://example.com/a.mp3";
      await files.openUrl();
      expect(
        player.playlist.entries.single.location,
        "http://example.com/a.mp3",
      );
    });

    test("adding a URL leaves playback alone", () async {
      reply = (_) => "http://example.com/a.mp3";
      await files.addUrl();
      expect(player.playlist.length, 1);
      expect(engine.played, isEmpty);
    });

    test("text is trimmed, and blank text counts as cancelled", () async {
      reply = (_) => "  Mix  ";
      expect(
        await files.promptText(
          title: "t",
          message: "m",
          value: "v",
          confirmLabel: "ok",
        ),
        "Mix",
      );
      reply = (_) => "   ";
      expect(
        await files.promptText(
          title: "t",
          message: "m",
          value: "v",
          confirmLabel: "ok",
        ),
        isNull,
      );
      // Where nothing is an answer, only cancelling gives null.
      reply = (_) => "   ";
      expect(
        await files.promptText(
          title: "t",
          message: "m",
          value: "v",
          confirmLabel: "ok",
          allowEmpty: true,
        ),
        "",
      );
      reply = (_) => null;
      expect(
        await files.promptText(
          title: "t",
          message: "m",
          value: "v",
          confirmLabel: "ok",
          allowEmpty: true,
        ),
        isNull,
      );
      reply = (_) => throw PlatformException(code: "x");
      expect(
        await files.promptText(
          title: "t",
          message: "m",
          value: "v",
          confirmLabel: "ok",
        ),
        isNull,
      );
    });
  });

  // The native panels are the runner's on macOS; elsewhere they are the
  // system's own dialogs, which a test cannot answer.

  group("the open and save panels", () {
    test("Play > File replaces the playlist with the picked files", () async {
      final a = touch("e.mp3");
      reply = (call) => [a];
      await files.openFiles();
      expect(calls.single.method, "openPanel");
      expect(player.playlist.entries.single.location, a);
      expect(engine.played, [a]);
    });

    test("Play > Folder asks for directories", () async {
      reply = (call) => <String>[];
      await files.openFolder();
      expect((calls.single.arguments as Map)["directories"], isTrue);
      expect(player.playlist.isEmpty, isTrue);
    });

    test("Add file(s) and Add folder add to the playlist", () async {
      final a = touch("f.mp3");
      reply = (call) => [a];
      await files.addFiles();
      await files.addFolder();
      expect(player.playlist.entries.map((e) => e.location), contains(a));
    });

    test("Load list makes the first entry current", () async {
      final a = touch("g.mp3");
      final list = touch("l.m3u", "$a\n".codeUnits);
      reply = (call) => [list];
      await files.loadList();
      expect(player.playlist.entries.single.location, a);
      expect(player.playlist.current, 0);
    });

    test("Load list keeps the playlist when the list is gone", () async {
      final a = touch("kept.mp3");
      final b = touch("current.mp3");
      await player.playlist.add([a, b]);
      player.playlist.setCurrent(1);
      reply = (call) => ["${dir.path}/missing.m3u"];
      await files.loadList();
      expect(player.playlist.entries.map((e) => e.location), [a, b]);
      expect(player.playlist.current, 1);
    });

    test("Load list with an empty list empties the playlist", () async {
      await player.playlist.add([touch("old.mp3")]);
      final list = touch("empty.m3u", "#EXTM3U\n".codeUnits);
      reply = (call) => [list];
      await files.loadList();
      expect(player.playlist.isEmpty, isTrue);
    });

    test("Load list does nothing when cancelled", () async {
      reply = (call) => <String>[];
      await files.loadList();
      expect(player.playlist.isEmpty, isTrue);
    });

    test("Save list writes the playlist and remembers the type", () async {
      await player.playlist.add([touch("h.mp3")]);
      final target = "${dir.path}/out.m3u";
      reply = (call) => {"path": target, "format": 0};
      await files.saveList();
      expect(File(target).existsSync(), isTrue);
      expect(store.getInt("amped.pl_save_format"), 0);
    });

    test("Save list that fails keeps the playlist", () async {
      await player.playlist.add([touch("j.mp3")]);
      reply = (call) => {"path": "${dir.path}/missing/out.m3u", "format": 0};
      await files.saveList();
      expect(player.playlist.length, 1);
    });

    test("Save list does nothing when cancelled", () async {
      reply = (call) => null;
      await files.saveList();
      expect(store.getInt("amped.pl_save_format"), isNull);
    });

    test("EQF files round-trip through Save and Load", () async {
      player.applyEq(40, List.filled(10, 20));
      final target = "${dir.path}/Preset.eqf";
      reply = (call) => {"path": target, "format": 0};
      await files.saveEqf();
      expect(File(target).existsSync(), isTrue);

      player.applyEq(31, List.filled(10, 31));
      reply = (call) => [target];
      await files.loadEqf();
      expect(player.preamp, 40);
      expect(player.eqBands, everyElement(20));
      expect(Eqf.read(File(target).readAsBytesSync()), isNotNull);
    });

    test("a broken EQF is logged, not applied", () async {
      final bad = touch("bad.eqf", [1, 2, 3]);
      reply = (call) => [bad];
      await files.loadEqf();
      expect(player.preamp, 31);
    });

    test("a missing EQF is logged, not applied", () async {
      reply = (call) => ["${dir.path}/missing.eqf"];
      await files.loadEqf();
      expect(player.preamp, 31);
    });
  });

  group("revealing files", () {
    test("reveals nothing for no paths", () {
      files.revealPaths(const []);
      expect(calls, isEmpty);
    });

    test("asks Finder to reveal the selected files, not URLs", () async {
      final a = touch("i.mp3");
      await player.playlist.add([a, "http://example.com/s"]);
      player.playlist.select({0, 1});
      files.exploreSelection();
      await pumpEventQueue();
      expect(calls.single.method, "revealInFinder");
      expect(calls.single.arguments, [a]);
    });

    test("a failure to reveal is logged", () async {
      reply = (_) => throw PlatformException(code: "x");
      files.revealPaths(["/a"]);
      await pumpEventQueue();
    });
  });
}
