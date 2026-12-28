import "dart:convert";
import "dart:io";

import "package:amped_home_widget/amped_home_widget.dart";
import "package:flutter/services.dart";
import "package:flutter_test/flutter_test.dart";

import "pictures.dart";

const _channel = MethodChannel("amped/home_widget");

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  late Directory folder;
  late Uint8List fallback;
  final calls = <String>[];
  String? pending;

  final colors = HomeWidgetColors.readable(
    background: const Color(0xFF000000),
    text: const Color(0xFFFFFFFF),
    accent: const Color(0xFF00FF00),
  );

  HomeWidgetPublisher publisher({Future<Directory> Function()? at}) =>
      HomeWidgetPublisher(
        folder: at ?? () async => folder,
        fallback: () async => fallback,
        style: HomeWidgetStyle.amped,
        colors: colors,
      );

  Map<String, Object?> saved() =>
      jsonDecode(File("${folder.path}/snapshot.json").readAsStringSync())
          as Map<String, Object?>;

  List<String> files(String prefix) => [
    for (final file in folder.listSync())
      if (file.uri.pathSegments.last.startsWith(prefix)) file.path,
  ];

  setUp(() async {
    folder = Directory.systemTemp.createTempSync("home_widget");
    fallback = await picture(color: 0xFF2040FF);
    calls.clear();
    pending = null;
    binding.defaultBinaryMessenger.setMockMethodCallHandler(_channel, (
      call,
    ) async {
      calls.add(call.method);
      return call.method == "ready" ? pending : null;
    });
  });

  tearDown(() {
    binding.defaultBinaryMessenger.setMockMethodCallHandler(_channel, null);
    folder.deleteSync(recursive: true);
  });

  Future<void> play(HomeWidgetPublisher to) => to.setTrack(
    state: HomeWidgetPlayState.playing,
    title: "Song",
    artist: "Band",
  );

  test("a track is written and announced once", () async {
    final it = publisher();
    await play(it);
    expect(saved()["state"], "playing");
    expect(saved()["title"], "Song");
    expect(saved()["artist"], "Band");
    expect(calls, ["update"]);
    await play(it);
    expect(calls, ["update"]);
  });

  test("setLook on a fresh start keeps the saved track", () async {
    await play(publisher());
    await publisher().setLook(style: HomeWidgetStyle.system, colors: colors);
    expect(saved()["title"], "Song");
    expect(saved()["state"], "paused");
    expect(saved()["style"], "system");
  });

  test("a corrupt snapshot is replaced", () async {
    File("${folder.path}/snapshot.json").writeAsStringSync("{");
    await play(publisher());
    expect(saved()["title"], "Song");
  });

  test("a snapshot that is not text is replaced", () async {
    File("${folder.path}/snapshot.json").writeAsBytesSync([0x7B, 0xFF, 0xFE]);
    await play(publisher());
    expect(saved()["title"], "Song");
  });

  test("the skin's pieces are written only in the skin style", () async {
    var drawn = 0;
    final to = HomeWidgetPublisher(
      folder: () async => folder,
      fallback: () async => fallback,
      skin: (title, artist) async {
        drawn++;
        return {"track": Uint8List.fromList(utf8.encode(title))};
      },
      style: HomeWidgetStyle.amped,
      colors: colors,
    );
    await play(to);
    expect(drawn, 0);
    expect(saved()["skin"], isEmpty);

    await to.setLook(style: HomeWidgetStyle.skin, colors: colors);
    final track = (saved()["skin"]! as Map)["track"] as String;
    expect(File(track).readAsStringSync(), "Song");

    // Only a new track or a new look draws again.
    await play(to);
    expect(drawn, 1);
    await to.setLook(style: HomeWidgetStyle.skin, colors: colors);
    expect(drawn, 2);

    await to.setLook(style: HomeWidgetStyle.system, colors: colors);
    expect(saved()["skin"], <String, Object?>{});
  });

  test("only the two newest covers are kept", () async {
    final it = publisher();
    await play(it);
    for (final color in [0xFF110000, 0xFF001100, 0xFF000011]) {
      await it.setCover(await picture(color: color));
    }
    expect(files("cover-"), hasLength(2));
    expect(files("backdrop-"), hasLength(2));
    expect(File(saved()["cover"]! as String).existsSync(), isTrue);
    expect(File(saved()["backdrop"]! as String).existsSync(), isTrue);
  });

  test("a track change keeps the last picture until the next", () async {
    final it = publisher();
    await play(it);
    await it.setCover(await picture(color: 0xFF110000));
    final cover = saved()["cover"];
    await it.setTrack(
      state: HomeWidgetPlayState.playing,
      title: "Another",
      artist: "Band",
    );
    expect(saved()["cover"], cover);
  });

  test("nothing playing shows the fallback's picture", () async {
    final it = publisher();
    await play(it);
    await it.setCover(await picture(color: 0xFF110000));
    final cover = saved()["cover"];
    await it.setTrack(
      state: HomeWidgetPlayState.stopped,
      title: "",
      artist: "",
    );
    expect(saved()["cover"], isNot(cover));
    expect(saved()["cover"], isNotNull);
  });

  test("a folder that fails stops nothing", () async {
    final it = publisher(at: () async => throw const FileSystemException("no"));
    await play(it);
    await it.setCover(null);
    await it.setLook(style: HomeWidgetStyle.system, colors: colors);
    await it.connect((_) {});
    expect(calls, isNot(contains("update")));
  });

  test("commands arrive once connected, the waiting one first", () async {
    final it = publisher();
    await play(it);
    expect(calls, isNot(contains("ready")));
    pending = "play";
    final commands = <String>[];
    await it.connect(commands.add);
    await binding.defaultBinaryMessenger.handlePlatformMessage(
      _channel.name,
      _channel.codec.encodeMethodCall(const MethodCall("command", "next")),
      (_) {},
    );
    expect(commands, ["play", "next"]);
  });
}
