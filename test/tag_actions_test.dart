import "dart:io";

import "package:amped/src/app/file_actions.dart";
import "package:amped/src/app/tag_actions.dart";
import "package:amped/src/player/audio_engine.dart";
import "package:amped/src/player/player_assembly.dart";
import "package:amped_l10n/amped_l10n.dart";
import "package:amped_library/amped_library.dart";
import "package:amped_storage/amped_storage.dart";
import "package:amped_tags/amped_tags.dart";
import "package:flutter/services.dart";
import "package:flutter/widgets.dart";
import "package:flutter_test/flutter_test.dart";

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel("test/tags");
  late Directory dir;
  late TagActions tags;
  Object? Function(MethodCall call) reply = (_) => null;

  setUp(() {
    dir = Directory.systemTemp.createTempSync("tag_actions_test");
    reply = (_) => null;
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async => reply(call));
    final store = MemoryKeyValueStore();
    final player = PlayerAssembly.create(store: store, engine: AudioEngine());
    final localizations = lookupAppLocalizations(const Locale("en"));
    tags = TagActions(
      player: player,
      localizations: localizations,
      files: FileActions(
        player: player,
        store: store,
        localizations: localizations,
        channel: channel,
        owner: () => null,
        installSkin: (_) async {},
        addPreset: (_) async {},
        appLink: (_) async {},
        viaChannel: true,
      ),
      library: MediaLibrary(),
      fileInfoWindow: () => null,
    );
  });

  tearDown(() => dir.deleteSync(recursive: true));

  EmbeddedPicture picture(String mime) => EmbeddedPicture(
    type: ArtworkType.frontCover,
    mimeType: mime,
    data: Uint8List.fromList([1, 2, 3]),
  );

  group("the artwork's image", () {
    test("is the bytes of the file picked", () async {
      final image = File("${dir.path}/cover.png")..writeAsBytesSync([9, 8, 7]);
      reply = (_) => [image.path];
      expect(await tags.openArtworkImage(), [9, 8, 7]);
    });

    test("is nothing when none is picked", () async {
      expect(await tags.openArtworkImage(), isNull);
    });

    test("is nothing when it cannot be read", () async {
      reply = (_) => ["${dir.path}/missing.png"];
      expect(await tags.openArtworkImage(), isNull);
    });
  });

  group("saving the artwork", () {
    test("keeps the picture's own bytes under the name picked", () async {
      final target = "${dir.path}/out.png";
      reply = (call) => {"path": target, "format": 0};
      await tags.saveArtworkAs(picture("image/png"));
      expect(File(target).readAsBytesSync(), [1, 2, 3]);
    });

    test(
      "of a kind it does not know asks for nothing and writes nothing",
      () async {
        var asked = false;
        reply = (call) {
          asked = true;
          return null;
        };
        await tags.saveArtworkAs(picture("image/tiff"));
        expect(asked, isFalse);
        expect(dir.listSync(), isEmpty);
      },
    );

    test("cancelled writes nothing", () async {
      await tags.saveArtworkAs(picture("image/jpeg"));
      expect(dir.listSync(), isEmpty);
    });

    test("to a place that cannot be written is only logged", () async {
      reply = (_) => {"path": "${dir.path}/no/such/dir/out.png", "format": 0};
      await tags.saveArtworkAs(picture("image/png"));
    });
  });

  test("a file's tags are written and read again", () async {
    final song = File("${dir.path}/song.mp3")
      ..writeAsBytesSync(List.filled(2048, 0));
    await tags.saveFileTags(song.path, {TagField.title: "Titled"});
    final read = await readFileTagsInBackground(song.path);
    expect(read.fields[TagField.title], "Titled");
  });
}
