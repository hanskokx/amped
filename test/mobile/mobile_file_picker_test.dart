import "dart:async";
import "dart:io";

import "package:amped/src/mobile/device_bridge.dart";
import "package:amped/src/mobile/device_music.dart";
import "package:amped/src/mobile/mobile_file_picker.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped/src/player/player_state.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_storage/amped_storage.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";
import "package:material_ui/material_ui.dart";

class _Bridge implements DeviceBridge {
  bool access = true;
  ({bool audio, bool video})? accessAsked;
  ({List<String> paths, int failed})? folder;

  @override
  Future<bool> mediaAccess({bool audio = true, bool video = false}) async {
    accessAsked = (audio: audio, video: video);
    return access;
  }

  @override
  Future<({List<String> paths, int failed})?> pickFolder(
    String destination,
    Iterable<String> extensions,
  ) async => folder;

  ({List<String> videos, List<String> files, int skipped, int failed}) media = (
    videos: const [],
    files: const [],
    skipped: 0,
    failed: 0,
  );
  Exception? fails;

  @override
  Future<({List<String> videos, List<String> files, int skipped, int failed})>
  pickMedia(
    Iterable<String> videoExtensions,
    Iterable<String> audioExtensions,
  ) async {
    if (fails case final Exception error) throw error;
    return media;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The folders of Android, as [MobileFilePicker.addMediaFolder] sees them:
/// only what it adds is recorded.
class _Folders implements FolderMusic {
  final added = <(String, FolderKind)>[];

  @override
  Future<void> add(String folder, {FolderKind kind = FolderKind.mixed}) async =>
      added.add((folder, kind));

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// The first page of an Ogg stream that opens with [packet].
List<int> _ogg(List<int> packet) => [
  ..."OggS".codeUnits,
  ...List.filled(22, 0),
  1, // One segment,
  packet.length,
  ...packet,
];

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

  MobileFilePicker make({bool ios = false}) => MobileFilePicker(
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
  );

  setUp(() {
    dir = Directory.systemTemp.createTempSync("file_picker_test");
    player = PlayerAssembly.create(
      store: MemoryKeyValueStore(),
      engine: AudioEngine(),
    );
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
      await picker.addMediaFolder();

      expect(messages, isEmpty);
    },
  );

  group("adding a folder to the library", () {
    late _Folders folders;
    late MobileFilePicker adding;

    setUp(() {
      folders = _Folders();
      adding = MobileFilePicker(
        player: player,
        bridge: bridge,
        localizations: lookupAppLocalizations(const Locale("en")),
        music: () => folders,
        supportFolder: () async => dir.path,
        showMessage: messages.add,
        accessNeeded: () => messages.add("access"),
        context: () => context,
        play: (locations) async => played.add(locations),
      );
    });

    /// Adds a folder of [kind], answering the kind dialog with its tile.
    Future<bool> addOf(WidgetTester tester, String kind) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (screen) {
              context = screen;
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      final done = adding.addMediaFolder();
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(ValueKey("folder-kind-$kind")));
      await tester.pumpAndSettle();
      return done;
    }

    testWidgets("a folder of music asks to read audio, then is added", (
      tester,
    ) async {
      picked = [dir.path];

      expect(await addOf(tester, "music"), isTrue);
      expect(bridge.accessAsked, (audio: true, video: false));
      expect(folders.added, [(dir.path, FolderKind.music)]);
      expect(messages, isEmpty);
    });

    testWidgets("a folder of videos asks to read videos, then is added", (
      tester,
    ) async {
      picked = [dir.path];

      expect(await addOf(tester, "videos"), isTrue);
      expect(bridge.accessAsked, (audio: false, video: true));
      expect(folders.added, [(dir.path, FolderKind.videos)]);
    });

    testWidgets("a folder that is refused is not added", (tester) async {
      bridge.access = false;
      picked = [dir.path];

      expect(await addOf(tester, "mixed"), isFalse);
      expect(bridge.accessAsked, (audio: true, video: true));
      expect(folders.added, isEmpty);
      expect(messages, ["access"]);
    });

    testWidgets("a folder that is no path is said to be unreadable", (
      tester,
    ) async {
      picked = [PlatformException(code: "x")];

      expect(await addOf(tester, "music"), isFalse);
      expect(folders.added, isEmpty);
      expect(messages, [
        lookupAppLocalizations(const Locale("en")).mobileFolderUnreadable,
      ]);
    });
  });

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

  group("files", () {
    void pick({
      List<String> videos = const [],
      List<String> files = const [],
      int skipped = 0,
      int failed = 0,
    }) => bridge.media = (
      videos: videos,
      files: files,
      skipped: skipped,
      failed: failed,
    );
    final text = lookupAppLocalizations(const Locale("en"));
    List<String> playlist() => [
      for (final entry in player.playlist.entries) entry.location,
    ];

    test("sounds are copied in and their staged copies removed", () async {
      final one = file("staged/one.mp3");
      final notes = file("staged/readme.txt");
      pick(files: [one.path, notes.path]);

      await picker.addFiles();

      expect(playlist().single, endsWith("Music/one.mp3"));
      expect(one.existsSync(), isFalse);
      expect(notes.existsSync(), isFalse);
      expect(messages, [text.mobileUnsupportedFiles(1)]);
    });

    test("sounds the video engine decodes are kept too", () async {
      final flac = file("staged/flac.oga")
        ..writeAsBytesSync(_ogg([0x7F, ..."FLAC".codeUnits]));
      pick(files: [file("staged/one.ape").path, flac.path]);

      await picker.addFiles();

      expect(playlist(), [
        endsWith("Music/one.ape"),
        endsWith("Music/flac.oga"),
      ]);
      expect(messages, isEmpty);
    });

    test("Speex in an Ogg file is said to be unsupported", () async {
      final speex = file("staged/speex.ogg")
        ..writeAsBytesSync(_ogg("Speex   ".codeUnits));
      pick(files: [speex.path]);

      await picker.addFiles();

      expect(playlist(), isEmpty);
      expect(messages, [text.mobileUnsupportedFiles(1)]);
      expect(File("${dir.path}/amped/Music/speex.ogg").existsSync(), isFalse);
    });

    test(
      "videos and sounds are picked together, videos left where they are",
      () async {
        pick(
          videos: ["content://media/document/video%3A42#clip.mp4", "/v/b.mkv"],
          files: [file("staged/one.mp3").path],
          skipped: 2,
        );

        await picker.addFiles();

        expect(playlist().take(2), [
          "content://media/document/video%3A42#clip.mp4",
          "/v/b.mkv",
        ]);
        expect(playlist().last, endsWith("one.mp3"));
        expect(messages, [text.mobileUnsupportedFiles(2)]);
      },
    );

    test("one that can't be copied in does not lose the others", () async {
      pick(
        videos: ["/v/a.mp4"],
        files: ["${dir.path}/gone/two.mp3", file("staged/one.mp3").path],
        failed: 1,
      );

      await picker.addFiles();

      expect(playlist().first, "/v/a.mp4");
      expect(playlist().last, endsWith("one.mp3"));
      expect(messages, [text.mobileFilesFailed(2)]);
    });

    test("eject replaces the playlist with what is picked", () async {
      await player.playlist.add(["/old.mp3"]);
      pick(videos: ["/v/a.mp4"]);

      await picker.openFiles();

      expect(playlist(), ["/v/a.mp4"]);
    });

    test("none picked changes nothing", () async {
      await player.playlist.add(["/old.mp3"]);
      await picker.openFiles();
      await picker.addFiles();
      expect(playlist(), ["/old.mp3"]);
      expect(messages, isEmpty);
    });

    test("the chooser failing is said", () async {
      bridge.fails = PlatformException(code: "x");
      await picker.addFiles();
      expect(messages, [text.mobileImportFailed]);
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
