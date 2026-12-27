import "dart:async";
import "dart:io";

import "package:amped/src/mobile/device_bridge.dart";
import "package:amped/src/mobile/mobile_file_picker.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

class _Bridge implements DeviceBridge {
  bool access = true;
  ({List<String> paths, int failed})? folder;

  @override
  Future<bool> audioAccess() async => access;

  @override
  Future<({List<String> paths, int failed})?> pickFolder(
    String destination,
    Iterable<String> extensions,
  ) async => folder;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late PlayerState player;
  late List<String> messages;
  late List<List<String>> played;
  late MobileFilePicker picker;
  late _Bridge bridge;
  late Directory dir;
  late List<Object?> picked;
  late BuildContext? context;

  MobileFilePicker make({bool ios = false, bool webOS = false}) =>
      MobileFilePicker(
        player: player,
        bridge: bridge,
        localizations: lookupAppLocalizations(const Locale("en")),
        music: () => null,
        supportFolder: () async => dir.path,
        showMessage: messages.add,
        accessNeeded: () => messages.add("access"),
        context: () => context,
        play: (locations) async => played.add(locations),
        ios: ios,
        webOS: webOS,
      );

  setUp(() {
    dir = Directory.systemTemp.createTempSync("file_picker_test");
    player = PlayerState(store: MemoryKeyValueStore(), engine: AudioEngine());
    bridge = _Bridge();
    messages = [];
    played = [];
    picked = [];
    context = null;
    picker = make();
    // The system's file chooser, answered with what a test sets.
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel("plugins.flutter.io/file_selector"),
          (call) async {
            if (picked.isNotEmpty && picked.first is Exception) {
              throw picked.first! as Exception;
            }
            return switch (call.method) {
              "getDirectoryPath" => picked.firstOrNull,
              _ => picked,
            };
          },
        );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel("plugins.flutter.io/path_provider"),
          (call) async => dir.path,
        );
  });

  tearDown(() => dir.deleteSync(recursive: true));

  File file(String name, [String text = "x"]) => File("${dir.path}/$name")
    ..createSync(recursive: true)
    ..writeAsStringSync(text);

  test(
    "without the music folders of Android, adding a folder does nothing",
    () async {
      await picker.addMusicFolder();

      expect(messages, isEmpty);
    },
  );

  test("with no screen to ask on, a typed URL adds nothing", () async {
    await picker.addUrl();
    await picker.openUrl();

    expect(player.playlist.isEmpty, isTrue);
    expect(played, isEmpty);
  });

  group("a folder", () {
    test("Android asks to read audio first", () async {
      bridge.access = false;
      expect(await picker.pickFolderTracks(), isEmpty);
      expect(messages, ["access"]);
    });

    test("Android plays what is in it where it is", () async {
      file("music/one.mp3");
      file("music/deep/two.flac");
      file("music/notes.txt");
      picked = ["${dir.path}/music"];
      final tracks = await picker.pickFolderTracks();
      expect(
        tracks.map((p) => p.split("/").last),
        unorderedEquals(["one.mp3", "two.flac"]),
      );
    });

    test("a folder with no music says so", () async {
      file("empty/notes.txt");
      picked = ["${dir.path}/empty"];
      expect(await picker.pickFolderTracks(), isEmpty);
      expect(messages, [
        lookupAppLocalizations(const Locale("en")).mobileNoMusicInFolder,
      ]);
    });

    test("none picked adds nothing", () async {
      expect(await picker.pickFolderTracks(), isEmpty);
      expect(messages, isEmpty);
    });

    test("a folder that is no path is said to be unreadable", () async {
      picked = [PlatformException(code: "x")];
      expect(await picker.pickFolderTracks(), isEmpty);
      expect(messages, [
        lookupAppLocalizations(const Locale("en")).mobileFolderUnreadable,
      ]);
    });

    test("iOS copies it into the app, saying how many failed", () async {
      final ios = make(ios: true);
      expect(await ios.pickFolderTracks(), isEmpty);
      bridge.folder = (paths: ["/a/one.mp3", "/a/skip.txt"], failed: 2);
      expect(await ios.pickFolderTracks(), ["/a/one.mp3"]);
      expect(
        messages.first,
        lookupAppLocalizations(const Locale("en")).mobileFilesFailed(2),
      );
    });

    test("open plays it and add queues it", () async {
      file("music/one.mp3");
      picked = ["${dir.path}/music"];
      await picker.openFolder();
      expect(played.single.single, endsWith("one.mp3"));
      await picker.addFolder();
      await pumpEventQueue();
      expect(player.playlist.length, 1);
    });
  });

  group("on webOS", () {
    test("picked files are used where they are", () async {
      final one = file("src/one.mp3");
      picked = [one.path];
      expect(await make(webOS: true).pickTracks(), [one.path]);
      expect(Directory("${dir.path}/amped").existsSync(), isFalse);
    });

    test("a folder is picked without asking to read audio", () async {
      bridge.access = false;
      file("music/one.mp3");
      picked = ["${dir.path}/music"];
      final tracks = await make(webOS: true).pickFolderTracks();
      expect(tracks.single, endsWith("one.mp3"));
      expect(messages, isEmpty);
    });
  });

  group("files", () {
    test("only the sounds are kept, the rest counted", () async {
      final one = file("src/one.mp3");
      final text = file("src/readme.txt");
      picked = [one.path, text.path];
      final kept = await picker.pickTracks();
      expect(kept.single, endsWith("one.mp3"));
      expect(kept.single, isNot(one.path));
      expect(messages, [
        lookupAppLocalizations(const Locale("en")).mobileUnsupportedFiles(1),
      ]);
    });

    test("none picked is nothing", () async {
      expect(await picker.pickTracks(), isEmpty);
      await picker.openFiles();
      await picker.addFiles();
      expect(player.playlist.isEmpty, isTrue);
    });

    test("the chooser failing is said", () async {
      picked = [PlatformException(code: "x")];
      expect(await picker.pickTracks(), isEmpty);
      expect(messages, [
        lookupAppLocalizations(const Locale("en")).mobileImportFailed,
      ]);
    });

    test("add puts them on the playlist, open replaces it", () async {
      picked = [file("src/one.mp3").path];
      await picker.addFiles();
      expect(player.playlist.length, 1);
      picked = [file("src/two.mp3").path];
      await picker.openFiles();
      await pumpEventQueue();
      expect(player.playlist.length, 1);
      expect(player.playlist.entryAt(0).location, endsWith("two.mp3"));
    });
  });

  group("a typed address", () {
    Future<void> show(WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (c) {
              context = c;
              return const SizedBox();
            },
          ),
        ),
      );
    }

    testWidgets("is added when it has a scheme", (tester) async {
      await show(tester);
      unawaited(picker.addUrl());
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField),
        "  https://example.com/a.mp3 ",
      );
      await tester.tap(find.text("OK"));
      await tester.pumpAndSettle();
      await tester.runAsync(pumpEventQueue);
      expect(player.playlist.length, 1);
      expect(player.playlist.entryAt(0).location, "https://example.com/a.mp3");
    });

    testWidgets("is left out when cancelled or no address", (tester) async {
      await show(tester);
      unawaited(picker.addUrl());
      await tester.pumpAndSettle();
      await tester.tap(find.text("Cancel"));
      await tester.pumpAndSettle();
      unawaited(picker.addUrl());
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), "not an address");
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(player.playlist.isEmpty, isTrue);
    });

    testWidgets("opened replaces the playlist", (tester) async {
      await show(tester);
      unawaited(picker.openUrl());
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField),
        "https://example.com/b.mp3",
      );
      await tester.tap(find.text("OK"));
      await tester.pumpAndSettle();
      await tester.runAsync(pumpEventQueue);
      expect(player.playlist.length, 1);
    });
  });
}
