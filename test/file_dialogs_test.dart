import "package:amped/src/platform/file_dialogs.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel("test/dialogs");
  late FileDialogs dialogs;
  late List<MethodCall> calls;
  Object? Function(MethodCall call) reply = (_) => null;

  setUp(() {
    calls = [];
    reply = (_) => null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async {
          calls.add(call);
          return reply(call);
        });
    dialogs = const FileDialogs(channel, viaChannel: true);
  });

  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null),
  );

  Future<List<String>> open({bool folders = false}) => dialogs.open(
    title: "Open",
    allFilesLabel: "All files",
    allSupportedTypesLabel: "All supported",
    types: const [
      ("Songs", ["mp3", "flac"]),
    ],
    folders: folders,
  );

  Future<(String, int)?> save() => dialogs.save(
    title: "Save",
    formatLabel: "Format",
    name: "list",
    types: const [
      ("Playlist", ["m3u8"]),
      ("Other", ["pls"]),
    ],
  );

  group("open", () {
    test(
      "asks the panel for files of the types, and returns the picks",
      () async {
        reply = (_) => ["/a.mp3", "/b.flac"];
        expect(await open(), ["/a.mp3", "/b.flac"]);
        expect(calls.single.arguments, {
          "title": "Open",
          "extensions": ["mp3", "flac"],
          "files": true,
          "directories": false,
          "multiple": true,
        });
      },
    );

    test("asks for folders when it should", () async {
      reply = (_) => ["/music"];
      expect(await open(folders: true), ["/music"]);
      expect((calls.single.arguments as Map)["directories"], isTrue);
    });

    test("a cancelled panel picks nothing", () async {
      expect(await open(), isEmpty);
    });

    test("a panel that fails picks nothing", () async {
      reply = (_) => throw PlatformException(code: "broken");
      expect(await open(), isEmpty);
    });
  });

  group("save", () {
    test("returns the path with the extension of the chosen type", () async {
      reply = (_) => {"path": "/out/list", "format": 1};
      expect(await save(), ("/out/list.pls", 1));
      final arguments = calls.single.arguments as Map;
      expect(arguments["name"], "list");
      expect(arguments["formats"], [
        ["Playlist", "m3u8"],
        ["Other", "pls"],
      ]);
    });

    test("keeps a path that names a type already", () async {
      reply = (_) => {"path": "/out/list.m3u8", "format": 1};
      expect(await save(), ("/out/list.m3u8", 1));
    });

    test("a cancelled panel saves nothing", () async {
      expect(await save(), isNull);
    });

    test("a panel that fails saves nothing", () async {
      reply = (_) => throw PlatformException(code: "broken");
      expect(await save(), isNull);
    });
  });
}
